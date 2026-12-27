"""Schreibt den aktuellen Stand der Datenbank als Modul-Dateien nach supabase/module/.

Einmalig für den Umbau (#48, Schritt 2) gedacht und zum Nachvollziehen im Repo: Die Datenbank wird aus allen
Migrationen gebaut, mit pg_dump ausgelesen und jedes Objekt (Tabelle, Funktion, Regel …) dem Modul zugeordnet,
zu dem es gehört. Aufruf (Datenbank aus allen Migrationen gebaut):
  pg_dump -s -n public --no-owner > schema.sql
  pg_dump --data-only -t public.gebaeude_typen -t public.forschung_typen -t public.regeln --column-inserts \
    --no-owner > daten.sql
  python3 werkzeuge/schnappschuss.py schema.sql daten.sql
"""
import re
import sys
from collections import defaultdict
from pathlib import Path

ZIEL = Path("supabase/module")

# Reihenfolge = Ladereihenfolge (Fremdschlüssel zeigen nur auf frühere Module)
MODULE = ["kern", "gebaeude", "welt", "forschung", "umwelt", "erkundung", "kontinent", "siedlungen", "logistik", "netz", "planeten"]

TABELLEN = {
    "spielstaende": "kern", "regeln": "kern",
    "gebaeude_typen": "gebaeude", "gebaeude": "gebaeude", "bauauftraege": "gebaeude",
    "orte": "welt", "vorkommen": "welt",
    "forschung_typen": "forschung", "forschungen": "forschung", "forschungsauftraege": "forschung",
    "erkundet": "erkundung", "erkundungen": "erkundung",
    "kontinent_erkundet": "kontinent", "trupps": "kontinent", "expeditionen": "kontinent", "hoehlen": "kontinent",
    "siedlungen": "siedlungen", "spieler_wahl": "siedlungen", "kapseln": "siedlungen",
    "transporte": "logistik", "routen": "logistik",
    "netz": "netz",
    "satelliten": "planeten", "planet_funde": "planeten",
}

# Funktionen: erste passende Regel gewinnt
FUNKTIONEN = [
    # Andockstellen: _<art>_<modul> gehört zum Modul im Namen (#48, Schritt 4)
    (r"^_(?:ereignis|abzug|auftrag|pause|mod|info|kontext|stand)_(?P<modul>(?!module$)[a-z]+)$", None),
    (r"^_(aktualisieren|alle_aktualisieren|bilanz|fortschreiben|stand|regel|naechstes_ereignis|ereignisse_abschliessen|abzuege|auftraege|auftraege_pausieren|modifikatoren|bilanz_info|faktor|kontext|stand_module|werte|kosten|bauzeit|bezahlen|gutschreiben"
     r"|ort|spieler|feld_abstand|umkreis)$|^spiel_(laden|neustart|zeitfaktor)$", "kern"),
    (r"^_umwelt$", "umwelt"),
    (r"^_(planet_|planeten_|rampe_|raumfahrt_|faehre_|satellit_)|^spiel_(planet|satellit|faehre)$", "planeten"),
    (r"^_(zufall|seed_ableiten|vorkommen_verteilen|gehalt|kacheln_bei)$", "welt"),
    (r"^_(netz.*)$|^spiel_netz_", "netz"),
    (r"^_(forschung.*|labor_stufe)$|^spiel_forsch", "forschung"),
    (r"^_(erkundung.*|kachel_bekannt)$|^spiel_erkund", "erkundung"),
    (r"^_(logistik.*|transport.*)$|^spiel_(liefern|route.*)$", "logistik"),
    (r"^_(siedlungen|kapsel.*|gruenden_sperre|kacheln_genutzt|ort_lage|ort_nr|ort_reich|schwerpunkt.*|siedlungsplatz)$"
     r"|^spiel_(kapsel_.*|siedlung_waehlen|schwerpunkt)$", "siedlungen"),
    (r"^_(kontinent.*|hoehle.*|k1_ringe|reise.*|expedition.*|zentrum_stufe)$|^spiel_(expedition|hoehle.*|kontinent|trupp_ausbilden)$",
     "kontinent"),
    (r"^_(auftraege_.*|platz_in_bauliste|naechste_stufe|freigeschaltet|ring_pruefen|ringe_geplant)$"
     r"|^spiel_(bauen|ausbauen|abreissen|abbrechen|prioritaet|leistung|umziehen)$", "gebaeude"),
]

KOPF = re.compile(r"^-- (?:Data for )?Name: (?P<name>.*?); Type: (?P<typ>[A-Z ]+); Schema: (?P<schema>[^;]*); Owner: .*$")


def modul_fuer_funktion(name):
    for muster, modul in FUNKTIONEN:
        m = re.search(muster, name)
        if m:
            return modul or m.group("modul")
    raise SystemExit(f"Kein Modul für Funktion {name}")


def bloecke(text):
    """Zerlegt eine pg_dump-Ausgabe in (Name, Typ, SQL)-Blöcke."""
    zeilen = text.splitlines()
    i = 0
    while i < len(zeilen):
        m = KOPF.match(zeilen[i])
        if not m:
            i += 1
            continue
        j = i + 2
        inhalt = []
        while j < len(zeilen) and not (zeilen[j] == "--" and j + 1 < len(zeilen) and KOPF.match(zeilen[j + 1])):
            if not zeilen[j].startswith("\\") and "PostgreSQL database dump complete" not in zeilen[j]:
                inhalt.append(zeilen[j])
            j += 1
        yield m["name"], m["typ"], "\n".join(inhalt).strip().rstrip("-").strip()
        i = j


def zuordnen(name, typ, sql):
    if typ in ("SCHEMA", "COMMENT"):
        return None, None
    if typ == "FUNCTION":
        return modul_fuer_funktion(name.split("(")[0]), "funktionen"
    if typ == "ACL" and name.startswith("FUNCTION "):
        return modul_fuer_funktion(name.split(" ", 1)[1].split("(")[0]), "funktionen"
    if typ == "ACL" and name.startswith("TABLE "):
        return TABELLEN[name.split(" ", 1)[1]], "tabellen"
    if typ == "TABLE DATA":
        return TABELLEN[name], "daten"
    m = re.search(r"(?:\bON|TABLE(?: ONLY)?) public\.(\w+)", sql)
    tabelle = m.group(1) if m else name.split(" ")[0]
    return TABELLEN[tabelle], "tabellen"


def main():
    dateien = defaultdict(list)
    for quelle in sys.argv[1:]:
        for name, typ, sql in bloecke(Path(quelle).read_text(encoding="utf-8")):
            modul, art = zuordnen(name, typ, sql)
            if typ == "TABLE DATA" and name == "regeln":
                # Spielwerte: jede Zeile in das Modul, das in der Spalte modul steht
                regeln = defaultdict(list)
                for zeile in sql.splitlines():
                    m = re.search(r"VALUES \('[^']*', '[^']*', '([^']*)'", zeile)
                    if m:
                        regeln[m.group(1)].append(zeile)
                for regel_modul, z in regeln.items():
                    dateien[(regel_modul, "daten")].append("-- Spielwerte (Tabelle regeln)\n" + "\n".join(z))
            elif modul:
                dateien[(modul, art)].append(sql)

    titel = {"tabellen": "Tabellen, Schlüssel, Indizes und Zugriffsregeln",
             "daten": "Grunddaten", "funktionen": "Funktionen und ihre Rechte"}
    for (modul, art), teile in sorted(dateien.items()):
        pfad = ZIEL / modul / f"{art}.sql"
        pfad.parent.mkdir(parents=True, exist_ok=True)
        kopf = (f"-- Modul {modul}: {titel[art]}.\n"
                "-- Aktueller Stand. Bei Änderungen diese Datei anpassen UND eine Migration anlegen;\n"
                "-- die Prüfung module_pruefen.sh stellt sicher, dass beides dasselbe ergibt.\n\n")
        pfad.write_text(kopf + "\n\n".join(teile) + "\n", encoding="utf-8")
        print(pfad, len(teile))
    (ZIEL / "reihenfolge.txt").write_text("\n".join(MODULE) + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()
