# Prüfstand

Der Prüfstand beweist, dass ein Umbau der Spiellogik nichts am Spiel verändert.

Er baut eine frische Datenbank aus `supabase/migrations`, spielt einen festen Ablauf durch (`ablauf.sql`: bauen,
ausbauen, Engpässe, Forschung, Umwelt, Strom und Wege, Kontinent, zweite Siedlung, Transporte) und vergleicht
jeden Schritt mit den Sollwerten in `soll.json`. Zufall und Zeit sind dabei festgelegt, gleicher Ablauf ergibt
also immer dieselben Zahlen.

- **Automatisch:** GitHub führt ihn bei jedem Pull Request aus (`.github/workflows/pruefstand.yml`).
  Grüner Haken = alle Zahlen gleich. Rotes Kreuz = die Spiellogik rechnet anders.
- **Von Hand:** `tests/pruefstand/pruefen.sh` (braucht einen Postgres-Server, Verbindung über `PGHOST`,
  `PGPORT`, `PGUSER`).

Danach prüft `basis.sh` den Zwischenspeicher der Bilanz: Rechnet das Spiel nach jeder Änderung neu, und kennt der
Fingerabdruck alle Tabellen, aus denen gerechnet wird? Schon während des festen Ablaufs wird jeder gespeicherte Wert mit
einer frischen Rechnung verglichen („Zwischenspeicher veraltet“ heißt: In `_basis_abdruck` fehlt etwas).

Zuletzt prüft `nachholen.sh`, was der feste Ablauf nicht sieht: lange Abwesenheit mit Routen, Lieferungen zwischen
Siedlungen (offline = beim Zuschauen) und viele gleichzeitige Anfragen.

## Wenn er rot ist

- Bei einem reinen Umbau: Es ist ein Fehler passiert. Nicht mergen, die Abweichung ansehen
  (die Ausgabe nennt Schritt und Wert).
- Bei einer gewollten Änderung (neues Feature, anderes Balancing): Sollwerte mit
  `tests/pruefstand/pruefen.sh --soll-neu` neu schreiben und im Pull Request kurz sagen, welche Zahlen sich
  warum ändern. Der andere schaut sich das beim Review an.

## Neue Themen

Bringt ein Feature neue Spielzüge mit, gehört ein passender Schritt in `ablauf.sql`. Wo der normale Spielweg zu
lang wäre, helfen `pruefstand.geben(...)` (Rohstoffe) und `pruefstand.forschung(...)` aus `hilfen.sql`.
