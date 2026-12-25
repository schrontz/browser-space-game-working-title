#!/usr/bin/env bash
# Lädt alle Modul-Dateien aus supabase/module/ in eine Datenbank (Name als erstes Argument).
# Reihenfolge: erst alle Tabellen (Module in der Reihenfolge aus reihenfolge.txt), dann Grunddaten, dann Funktionen.
set -euo pipefail
cd "$(dirname "$0")/.."
DB="$1"
laden() { psql -d "$DB" -q -v ON_ERROR_STOP=1 -c "set check_function_bodies = off" -f "$1" > /dev/null; }
for art in tabellen daten funktionen; do
  while read -r modul; do
    [[ -f "supabase/module/$modul/$art.sql" ]] && laden "supabase/module/$modul/$art.sql"
  done < supabase/module/reihenfolge.txt
done
