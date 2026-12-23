# Modul-Dateien: der aktuelle Stand der Datenbank

Hier steht jede Tabelle und jede Funktion **genau einmal**, in ihrer aktuellen Fassung, sortiert nach Thema.
Die Migrationen in `supabase/migrations/` bleiben das Protokoll, mit dem Änderungen in die echte Datenbank kommen.

| Modul | Worum es geht |
| --- | --- |
| `kern` | Spielstand, Bilanz, Fortschreiben, Stand für den Browser, Spielwerte (`_regel`), Laden und Neustart |
| `gebaeude` | Gebäudetypen, Bauen, Ausbauen, Abreißen, Umziehen, Bauliste, Priorität, Leistung |
| `welt` | Orte mit Seed, Zufall aus dem Seed, Vorkommen, Rohstoffgehalt |
| `forschung` | Forschungstypen, Labore, Forschungsaufträge |
| `erkundung` | Kacheln der Siedlung erkunden |
| `kontinent` | Kontinent aus dem Seed, Expeditionszentrum, Trupps, Reisen, Höhlen |
| `siedlungen` | Weitere Siedlungen, Siedlerkapseln, Lage, Schwerpunkte |
| `logistik` | Logistikzentrum, Lieferungen, Routen |
| `netz` | Stromtrassen, Wege, Umspannwerk |

Jedes Modul hat bis zu drei Dateien: `tabellen.sql`, `daten.sql` (Grunddaten), `funktionen.sql`.
`reihenfolge.txt` legt fest, in welcher Reihenfolge sie geladen werden (`werkzeuge/module_laden.sh`).

## Eine Funktion oder Tabelle ändern

1. Die Änderung in der passenden Modul-Datei machen.
2. Eine neue Migration anlegen, die genau diese Änderung enthält (z. B. die geänderte Funktion als
   `create or replace function …`, aus der Modul-Datei kopiert).
3. `tests/module_pruefen.sh` prüft, dass Modul-Dateien und Migrationen dieselbe Datenbank ergeben.
   GitHub macht das bei jedem Pull Request automatisch. Vergessene oder veraltete Kopien fallen so sofort auf.

Ab Schritt 5 des Umbaus (#48) erzeugt ein Skript die Migration aus den geänderten Modul-Dateien.
Die Dateien wurden einmalig mit `werkzeuge/schnappschuss.py` aus dem Stand aller Migrationen erzeugt.
