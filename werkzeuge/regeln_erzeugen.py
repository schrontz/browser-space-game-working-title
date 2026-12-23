"""Einmalig für #48, Schritt 3: liest die Spielwerte aus _regel, _kontinent_regel und _netz_regel
(Namen und Kommentare aus den Modul-Dateien, Werte aus einer Datenbank) und schreibt INSERT-Zeilen
für die Tabelle regeln, nach Modul getrennt. Aufruf: python3 werkzeuge/regeln_erzeugen.py <psql-Verbindung>"""
import json
import re
import subprocess
import sys
from collections import defaultdict
from pathlib import Path

QUELLEN = [("spiel", "_regel", "kern"), ("kontinent", "_kontinent_regel", "kontinent"), ("netz", "_netz_regel", "netz")]

MODUL = [
    (r"^(rohstoffe|startvorrat|tank_rohstoffe|verbrauch_pro_bewohner)$", "kern"),
    (r"^(vorkommen_.*|gehalt_.*)$", "welt"),
    (r"^(auftraege_.*|abriss_erstattung|umzug_kosten|leistung_stufen)$", "gebaeude"),
    (r"^forschung_", "forschung"),
    (r"^umwelt_", "umwelt"),
    (r"^erkundung_", "erkundung"),
    (r"^(siedlungen_max|kacheln_max|ringe_max|kapsel_.*|schwerpunkt.*|lage_.*|siedlungsplatz_anteil)$", "siedlungen"),
    (r"^transport_", "logistik"),
]


def modul_fuer(bereich, name):
    if bereich == "netz":
        return "netz"
    for muster, modul in MODUL:
        if re.search(muster, name):
            return modul
    if bereich == "kontinent":
        return "kontinent"
    raise SystemExit(f"Kein Modul für Regel {name}")


def eintraege(funktion, modul_datei):
    """Namen in Reihenfolge, mit Kommentar am Zeilenende oder in den Zeilen davor."""
    text = Path(modul_datei).read_text(encoding="utf-8")
    koerper = text[text.index(f"FUNCTION public.{funktion}("):]
    koerper = koerper[:koerper.index("\n$$;")]
    davor = []
    for zeile in koerper.splitlines():
        m = re.match(r"\s*when '(\w+)'\s+then .*?(?:--\s*(.*))?$", zeile)
        if m:
            teile = davor + ([m.group(2).strip()] if m.group(2) else [])
            yield m.group(1), " ".join(teile) or None
            davor = []
        elif re.match(r"\s*--", zeile):
            davor.append(zeile.strip()[2:].strip())
        elif "'::jsonb" in zeile and davor == []:
            k = re.search(r"--\s*(.*)$", zeile)
            if k:
                letzte = k.group(1).strip()
                yield None, letzte  # Kommentar am Ende eines mehrzeiligen Werts


def sql(wert):
    return "'" + wert.replace("'", "''") + "'" if wert is not None else "null"


def main():
    verbindung = sys.argv[1:]
    zeilen = defaultdict(list)
    for bereich, funktion, quelle in QUELLEN:
        liste = []
        for name, kommentar in eintraege(funktion, f"supabase/module/{quelle}/funktionen.sql"):
            if name is None:
                if liste and kommentar:
                    n, k = liste[-1]
                    liste[-1] = (n, (k + " " if k else "") + kommentar)
                continue
            liste.append((name, kommentar))
        for name, kommentar in liste:
            wert = subprocess.run(["psql", *verbindung, "-tA", "-c", f"select public.{funktion}('{name}')::text"],
                                  check=True, capture_output=True, text=True).stdout.strip()
            json.loads(wert)
            modul = modul_fuer(bereich, name)
            zeilen[modul].append(
                f"insert into public.regeln (bereich, name, modul, wert, beschreibung) values\n"
                f"  ({sql(bereich)}, {sql(name)}, {sql(modul)}, {sql(wert)}, {sql(kommentar)});")
    for modul, z in zeilen.items():
        Path(f"/tmp/regeln_{modul}.sql").write_text("\n".join(z) + "\n", encoding="utf-8")
        print(modul, len(z))


if __name__ == "__main__":
    main()
