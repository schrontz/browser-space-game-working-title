#!/usr/bin/env bash
# Prüft den Zwischenspeicher der Bilanz (Tabelle bilanz_basis): Rechnet das Spiel nach jeder Änderung neu, und nur dann?
# Läuft in pruefen.sh nach dem festen Ablauf, in derselben Test-Datenbank.
set -euo pipefail
cd "$(dirname "$0")/../.."
DB=${1:-pruefstand}
echo "Zwischenspeicher der Bilanz:"
psql -d "$DB" -qAt -v ON_ERROR_STOP=1 -f tests/pruefstand/basis.sql
rot=$(psql -d "$DB" -qAt -c "select count(*) from pruefstand.basis_protokoll where not ok")
if [[ "$rot" != 0 ]]; then echo "Zwischenspeicher ROT"; exit 1; fi
echo "Zwischenspeicher GRÜN"
