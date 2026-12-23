"""Erzeugt eine Migration aus den geänderten Modul-Dateien (#48, Schritt 5).

Ablauf: Das Skript baut zwei Test-Datenbanken, eine aus allen Migrationen und eine aus supabase/module/, und vergleicht
sie (wie tests/module_pruefen.sh). Für jeden Unterschied schreibt es den passenden Befehl in eine neue Migration:

  Funktion neu oder geändert   create or replace function … (aus den Modul-Dateien) und die Rechte dazu
  Funktion entfernt            drop function …
  Rückgabetyp geändert         erst drop, dann create
  Spielwert (Tabelle regeln)   insert … on conflict do update  bzw.  delete

Alles andere (Tabellen, Spalten, Indizes, Zugriffsregeln, Grunddaten der Typen-Tabellen) schreibt es als Hinweis
„-- VON HAND:“ in die Migration. Diese Stellen muss man selbst ergänzen.

Aufruf (braucht einen laufenden Postgres-Server, Verbindung über PGHOST, PGPORT, PGUSER):
  python3 werkzeuge/migration_erzeugen.py kurzer_name_der_aenderung
Danach: Migration lesen, Kommentar oben ergänzen, tests/module_pruefen.sh und den Prüfstand laufen lassen.
"""
import datetime
import json
import re
import subprocess
import sys
from pathlib import Path

WURZEL = Path(__file__).resolve().parent.parent
MIGRATIONEN = WURZEL / "supabase" / "migrations"
ROLLEN = ["anon", "authenticated"]  # wie in allen bisherigen Migrationen; service_role behält ihre Rechte


def psql(db, sql):
    return subprocess.run(["psql", "-d", db, "-qtA", "-v", "ON_ERROR_STOP=1", "-c", sql],
                          check=True, capture_output=True, text=True).stdout


def json_abfrage(db, sql):
    text = psql(db, f"select coalesce(json_agg(x), '[]') from ({sql}) x").strip()
    return json.loads(text)


def funktionen(db):
    zeilen = json_abfrage(db, """
      select p.oid::regprocedure::text as signatur, pg_get_functiondef(p.oid) as definition,
             pg_get_function_result(p.oid) as rueckgabe,
             md5(pg_get_functiondef(p.oid) || coalesce(p.proacl, acldefault('f', p.proowner))::text) as fingerabdruck,
             array(select r.rolname from pg_roles r
                   where r.rolname = any(array['anon', 'authenticated'])
                     and has_function_privilege(r.rolname, p.oid, 'execute')
                   order by r.rolname) as ausfuehren,
             has_function_privilege('public', p.oid, 'execute') as oeffentlich
      from pg_proc p where p.pronamespace = 'public'::regnamespace""")
    return {z["signatur"]: z for z in zeilen}


def regeln(db):
    zeilen = json_abfrage(db, "select bereich, name, modul, wert, beschreibung from public.regeln")
    return {(z["bereich"], z["name"]): z for z in zeilen}


def sql_text(wert):
    if wert is None:
        return "null"
    return "'" + str(wert).replace("'", "''") + "'"


def main():
    if len(sys.argv) != 2 or not re.fullmatch(r"[a-z0-9_]+", sys.argv[1]):
        sys.exit("Aufruf: python3 werkzeuge/migration_erzeugen.py kurzer_name (nur a-z, 0-9 und _)")
    name = sys.argv[1]

    # Beide Datenbanken bauen (tests/module_pruefen.sh meldet die Unterschiede, sein Ergebnis ist hier egal)
    vergleich = subprocess.run(["bash", str(WURZEL / "tests" / "module_pruefen.sh")], capture_output=True, text=True)
    sonstiges = []
    for zeile in vergleich.stdout.splitlines():
        m = re.match(r"^[<>] (Spalte|Schlüssel/Prüfung|Index|Zugriffsregel|Tabelle|Grunddaten) (.*)$", zeile.strip())
        if m:
            sonstiges.append(f"{m.group(1)} {m.group(2).strip()}")

    alt, neu = funktionen("aus_migrationen"), funktionen("aus_modulen")
    teile = []
    for sig in sorted(set(alt) - set(neu)):
        teile.append(f"drop function public.{sig};")
    for sig in sorted(neu):
        f = neu[sig]
        if sig in alt and alt[sig]["fingerabdruck"] == f["fingerabdruck"]:
            continue
        block = []
        if sig in alt and alt[sig]["rueckgabe"] != f["rueckgabe"]:
            block.append(f"drop function public.{sig};")
        block.append(f["definition"].strip() + ";")
        if not f["oeffentlich"]:
            block.append(f"revoke execute on function public.{sig} from public, {', '.join(ROLLEN)};")
            if f["ausfuehren"]:
                block.append(f"grant execute on function public.{sig} to {', '.join(f['ausfuehren'])};")
        teile.append("\n".join(block))

    r_alt, r_neu = regeln("aus_migrationen"), regeln("aus_modulen")
    for schluessel in sorted(set(r_alt) - set(r_neu)):
        teile.append(f"delete from public.regeln where bereich = {sql_text(schluessel[0])} and name = {sql_text(schluessel[1])};")
    for schluessel in sorted(r_neu):
        r = r_neu[schluessel]
        if r_alt.get(schluessel) == r:
            continue
        wert = json.dumps(r["wert"], ensure_ascii=False)
        teile.append(
            "insert into public.regeln (bereich, name, modul, wert, beschreibung) values\n"
            f"  ({sql_text(r['bereich'])}, {sql_text(r['name'])}, {sql_text(r['modul'])}, {sql_text(wert)}, "
            f"{sql_text(r['beschreibung'])})\n"
            "  on conflict (bereich, name) do update\n"
            "  set modul = excluded.modul, wert = excluded.wert, beschreibung = excluded.beschreibung;")

    for s in sorted(set(sonstiges)):
        teile.append(f"-- VON HAND: {s} (Tabelle, Spalte, Index oder Zugriffsregel bitte selbst ergänzen)")

    if not teile:
        print("Keine Unterschiede: Module und Migrationen stimmen schon überein, es braucht keine neue Migration.")
        return
    # Zeitstempel: jetzt, aber immer nach der jüngsten Migration (sonst stimmt die Reihenfolge nicht)
    letzte = max(int(p.name[:14]) for p in MIGRATIONEN.glob("*.sql"))
    jetzt = int(datetime.datetime.now(datetime.timezone.utc).strftime("%Y%m%d%H%M%S"))
    zeit = str(max(jetzt, letzte + 1))
    datei = MIGRATIONEN / f"{zeit}_{name}.sql"
    kopf = (f"-- {name.replace('_', ' ')}\n"
            "-- TODO: In ein bis zwei Sätzen beschreiben, was sich ändert und warum.\n"
            "-- Erzeugt mit werkzeuge/migration_erzeugen.py aus den Modul-Dateien.\n")
    datei.write_text(kopf + "\n" + "\n\n".join(teile) + "\n", encoding="utf-8")
    print(f"Migration geschrieben: {datei.relative_to(WURZEL)}")
    if sonstiges:
        print(f"Achtung: {len(set(sonstiges))} Stellen mit „-- VON HAND:“ müssen noch selbst ergänzt werden.")
    print("Jetzt prüfen: tests/module_pruefen.sh und tests/pruefstand/pruefen.sh")


if __name__ == "__main__":
    main()
