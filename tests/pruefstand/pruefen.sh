#!/usr/bin/env bash
# Prüfstand: baut eine frische Test-Datenbank, spielt den festen Ablauf durch und vergleicht mit den Sollwerten.
#
#   tests/pruefstand/pruefen.sh            vergleichen mit soll.json
#   tests/pruefstand/pruefen.sh --soll-neu  soll.json neu schreiben (nur wenn sich Zahlen absichtlich ändern!)
#   tests/pruefstand/pruefen.sh --aus-modulen  Datenbank aus supabase/module/ statt aus den Migrationen bauen
#
# Braucht einen laufenden Postgres-Server; Verbindung über die üblichen Variablen PGHOST, PGPORT, PGUSER.
set -euo pipefail
cd "$(dirname "$0")/../.."
DB=pruefstand
ERGEBNIS=tests/pruefstand/ergebnis.json

dropdb --if-exists "$DB"
# Feste Sortierung (Collation C), damit lokale Rechner und GitHub Texte gleich sortieren
createdb --template=template0 --locale=C --encoding=UTF8 "$DB"
psql_db() { psql -d "$DB" -q -v ON_ERROR_STOP=1 "$@" > /dev/null; }

psql_db -f tests/pruefstand/supabase_nachbau.sql
if [[ "${1:-}" == "--aus-modulen" ]]; then
  werkzeuge/module_laden.sh "$DB"
else
  for f in supabase/migrations/*.sql; do
    psql_db -f "$f"
  done
fi
psql_db -f tests/pruefstand/hilfen.sql
psql_db -v ausgabe="$ERGEBNIS" -f tests/pruefstand/ablauf.sql

if [[ "${1:-}" == "--soll-neu" ]]; then
  cp "$ERGEBNIS" tests/pruefstand/soll.json
  echo "Sollwerte neu geschrieben: tests/pruefstand/soll.json"
else
  python3 tests/pruefstand/vergleichen.py tests/pruefstand/soll.json "$ERGEBNIS"
fi

# Zwischenspeicher der Bilanz: Merkt er jede Änderung?
tests/pruefstand/basis.sh "$DB"

# Lange Abwesenheit, Lieferungen zwischen Siedlungen und gleichzeitige Anfragen
tests/pruefstand/nachholen.sh "$DB"
