# Modul-Dateien: der aktuelle Stand der Datenbank

> Überblick über Kern, Module und Browser: `docs/architektur.md`.

Hier steht jede Tabelle und jede Funktion **genau einmal**, in ihrer aktuellen Fassung, sortiert nach Thema.
Die Migrationen in `supabase/migrations/` bleiben das Protokoll, mit dem Änderungen in die echte Datenbank kommen.

| Modul | Worum es geht |
| --- | --- |
| `kern` | Spielstand, Bilanz, Fortschreiben, Stand für den Browser, Tabelle `regeln` mit den Spielwerten, Sammel-Funktionen der Andockstellen, Laden und Neustart |
| `gebaeude` | Gebäudetypen, Bauen, Ausbauen, Abreißen, Umziehen, Bauliste, Priorität, Leistung |
| `welt` | Orte mit Seed, Zufall aus dem Seed, Vorkommen, Rohstoffgehalt |
| `forschung` | Forschungstypen, Labore, Forschungsaufträge |
| `umwelt` | Umweltbelastung, ihre Boni und Einbußen, Nachbarschaft |
| `erkundung` | Kacheln der Siedlung erkunden |
| `kontinent` | Kontinent aus dem Seed, Expeditionszentrum, Trupps, Reisen, Höhlen |
| `siedlungen` | Weitere Siedlungen, Siedlerkapseln, Lage, Schwerpunkte |
| `logistik` | Logistikzentrum, Lieferungen, Routen |
| `netz` | Stromtrassen, Wege, Umspannwerk |
| `planeten` | Steckbrief des Planeten, Lage und Zone der Kontinente aus dem Seed, Startrampe, Satellit, Landefähre |
| `sonnensystem` | Sonne, Umlaufbahnen und Planeten eines Systems aus dem Seed, Zuordnung der Spieler |
| `lore` | Schnipsel der Geschichte aus den Höhlen (nur Platzhalter, siehe `docs/funde.md`), Funde der Spieler |

Jedes Modul hat bis zu drei Dateien: `tabellen.sql`, `daten.sql` (Grunddaten), `funktionen.sql`.
`reihenfolge.txt` legt fest, in welcher Reihenfolge sie geladen werden (`werkzeuge/module_laden.sh`).

## Spielwerte

Alle Spielwerte stehen in der Tabelle `regeln` (angelegt in `kern/tabellen.sql`). Die Zeilen liegen in der
`daten.sql` des Moduls, zu dem sie gehören, z. B. die Umweltwerte in `umwelt/daten.sql`.

## Andockstellen: wie ein Modul mit dem Kern spricht

Der Kern (`_bilanz`, `_fortschreiben`, `_stand`) kennt die Module nicht im Einzelnen. Jedes Modul meldet ihm
seine Beiträge über Funktionen mit festem Namen `_<art>_<modul>`, und im Kern gibt es je Art eine kurze
Sammel-Funktion, in der jedes Modul eine Zeile hat. Ein neues Modul schreibt seine Funktionen und ergänzt
diese eine Zeile; der Kern selbst bleibt unverändert.

| Art | Funktion im Modul | Sammel-Funktion im Kern | Wofür |
| --- | --- | --- | --- |
| Ereignisse | `_ereignis_<modul>(ort, zeit, bilanz)` gibt den Zeitpunkt des nächsten Ereignisses zurück (oder null) | `_naechstes_ereignis` | Die Zeitrechnung hält dort an, damit z. B. ein fertiges Gebäude ab genau diesem Moment produziert. |
| Abschluss | Funktion, die fällige Ereignisse erledigt (z. B. `_auftraege_abschliessen`) | `_ereignisse_abschliessen` | Wird nach jedem Zeitabschnitt aufgerufen. Die Reihenfolge der Zeilen zählt. |
| Abzüge | `_abzug_<modul>(ort)` gibt `{modul, arbeiter, energie}` zurück | `_abzuege` | Fest gebundene Arbeiter und Energie (z. B. Trupps oder Transporter unterwegs). Gehen vor allen Gebäuden ab. |
| Aufträge | `_auftrag_<modul>(ort)` gibt die laufenden Aufträge mit `id`, `start` und `bedarf` zurück | `_auftraege` | Aufträge wie Forschung oder Erkundung bekommen Arbeiter und Energie, die die Gebäude übrig lassen, in Startreihenfolge. Reicht es nicht, pausieren sie. |
| Pause | `_pause_<modul>(ids, dauer)` verschiebt pausierte Aufträge | `_auftraege_pausieren` | Die Zeit pausierter Aufträge läuft nicht weiter. |
| Kontext | `_kontext_<modul>(ort, kontext)` rechnet ein Zwischenergebnis aus, das andere Module brauchen (z. B. das Stromnetz) | `_kontext` | Wird zwischengespeichert und an `_mod_` und `_info_` weitergegeben (neue Tabellen in `_basis_abdruck` eintragen, siehe `docs/architektur.md`). Die Reihenfolge zählt: Ein Modul sieht die Ergebnisse der Zeilen davor. |
| Modifikatoren | `_mod_<modul>(ort, kontext)` gibt Zeilen `gebaeude_id, wert, rohstoff, faktor` zurück (Erklärung im Kopf von `supabase/migrations/20261223130000_andockstelle_modifikatoren.sql`) | `_modifikatoren` | Boni und Einbußen auf einzelne Gebäude oder alle: Produktion, Verbrauch, Energie, Arbeiter, Bewohner, Lager, Forschung. Faktor 0 auf `alle` heißt: Das Gebäude steht still. |
| Info | `_info_<modul>(ort, kontext)` gibt zusätzliche Felder für die Bilanz zurück (z. B. `{"umwelt": …}`) | `_bilanz_info` | Damit der Browser sieht, warum ein Faktor gilt. |
| Anzeige | `_stand_<modul>(ort)` gibt den eigenen Abschnitt für den Browser zurück, z. B. `{"netz": …}` | `_stand_module` | Alles, was der Browser zu diesem Modul anzeigt. |


## Eine Funktion, einen Spielwert oder eine Tabelle ändern

1. Die Änderung in der passenden Modul-Datei machen (Funktion in `funktionen.sql`, Spielwert in `daten.sql`,
   Tabelle in `tabellen.sql`).
2. Die Migration erzeugen lassen:
   `python3 werkzeuge/migration_erzeugen.py kurzer_name` (braucht einen lokalen Postgres-Server).
   Das Skript vergleicht Module und Migrationen und schreibt jede geänderte Funktion und jeden geänderten
   Spielwert in eine neue Migration. Änderungen an Tabellen, Spalten, Indizes und Zugriffsregeln markiert es mit
   `-- VON HAND:`; die muss man selbst als `alter table …` o. Ä. ergänzen.
3. Oben in der Migration in ein bis zwei Sätzen beschreiben, was sich ändert und warum.
4. `tests/module_pruefen.sh` und `tests/pruefstand/pruefen.sh` laufen lassen. GitHub macht beides bei jedem
   Pull Request automatisch. Vergessene oder veraltete Kopien fallen so sofort auf.

Ohne lokalen Postgres-Server geht es auch von Hand: die geänderte Funktion aus der Modul-Datei als
`create or replace function …` in eine neue Migration kopieren; GitHub prüft dann im Pull Request.
Die Modul-Dateien wurden einmalig mit `werkzeuge/schnappschuss.py` aus dem Stand aller Migrationen erzeugt.
