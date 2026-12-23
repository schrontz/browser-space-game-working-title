"""Vergleicht zwei Prüfstand-Ergebnisse. Zahlen gelten als gleich, wenn sie sich nur in der
neunten Nachkommastelle unterscheiden (Rechenreihenfolge kann winzige Rundungsunterschiede machen)."""
import json
import math
import sys

TOLERANZ = 1e-9
unterschiede = []


def vergleiche(soll, ist, pfad):
    if len(unterschiede) >= 40:
        return
    if isinstance(soll, bool) or isinstance(ist, bool):
        if soll != ist:
            unterschiede.append(f"{pfad}: soll {soll!r}, ist {ist!r}")
    elif isinstance(soll, (int, float)) and isinstance(ist, (int, float)):
        if not math.isclose(soll, ist, rel_tol=TOLERANZ, abs_tol=TOLERANZ):
            unterschiede.append(f"{pfad}: soll {soll!r}, ist {ist!r}")
    elif isinstance(soll, dict) and isinstance(ist, dict):
        for k in sorted(set(soll) | set(ist)):
            if k not in ist:
                unterschiede.append(f"{pfad}.{k}: fehlt")
            elif k not in soll:
                unterschiede.append(f"{pfad}.{k}: neu")
            else:
                vergleiche(soll[k], ist[k], f"{pfad}.{k}")
    elif isinstance(soll, list) and isinstance(ist, list):
        if len(soll) != len(ist):
            unterschiede.append(f"{pfad}: soll {len(soll)} Einträge, ist {len(ist)}")
        for i, (a, b) in enumerate(zip(soll, ist)):
            vergleiche(a, b, f"{pfad}[{i}]")
    elif soll != ist:
        unterschiede.append(f"{pfad}: soll {soll!r}, ist {ist!r}")


with open(sys.argv[1], encoding="utf-8") as f:
    soll = json.load(f)
with open(sys.argv[2], encoding="utf-8") as f:
    ist = json.load(f)

for s, i in zip(soll, ist):
    vergleiche(s["ergebnis"], i["ergebnis"], f"Schritt {s['nr']} ({s['schritt']})")
if len(soll) != len(ist):
    unterschiede.append(f"Anzahl Schritte: soll {len(soll)}, ist {len(ist)}")

if unterschiede:
    print("Prüfstand ROT: Die Zahlen weichen ab.")
    for u in unterschiede:
        print("  " + u)
    sys.exit(1)
print(f"Prüfstand grün: alle {len(soll)} Schritte stimmen mit den Sollwerten überein.")
