#!/usr/bin/env bash
# Prüft, dass die Modul-Dateien (supabase/module/) und die Migrationen (supabase/migrations/) genau dieselbe
# Datenbank ergeben: gleiche Tabellen, Spalten, Schlüssel, Zugriffsregeln, Grunddaten, Funktionen und Rechte.
# Weicht etwas ab, nennt das Skript die betroffenen Objekte.
# (Spaltennummern zählen ohne gelöschte Spalten, Rechte gleich Standardrechte gelten als gleich.)
set -euo pipefail
cd "$(dirname "$0")/.."

neu() {
  dropdb --if-exists "$1"; createdb --template=template0 --locale=C --encoding=UTF8 "$1"
  psql -d "$1" -q -v ON_ERROR_STOP=1 -f tests/pruefstand/supabase_nachbau.sql > /dev/null
}

neu aus_migrationen
for f in supabase/migrations/*.sql; do
  psql -d aus_migrationen -q -v ON_ERROR_STOP=1 -f "$f" > /dev/null
done
neu aus_modulen
werkzeuge/module_laden.sh aus_modulen

FINGERABDRUCK="
select 'Funktion ' || p.oid::regprocedure::text, md5(pg_get_functiondef(p.oid) || coalesce(p.proacl, acldefault('f', p.proowner))::text)
  from pg_proc p where p.pronamespace = 'public'::regnamespace
union all
select 'Spalte ' || table_name || '.' || column_name,
       md5(concat_ws('|', row_number() over (partition by table_name order by ordinal_position),
                     data_type, is_nullable, column_default, is_identity, identity_generation))
  from information_schema.columns where table_schema = 'public'
union all
select 'Schlüssel/Prüfung ' || conrelid::regclass || '.' || conname, md5(pg_get_constraintdef(oid))
  from pg_constraint where connamespace = 'public'::regnamespace
union all
select 'Index ' || indexname, md5(indexdef) from pg_indexes where schemaname = 'public'
union all
select 'Zugriffsregel ' || tablename || '.' || policyname, md5(concat_ws('|', cmd, roles::text, qual, with_check))
  from pg_policies where schemaname = 'public'
union all
select 'Tabelle ' || relname, md5(concat_ws('|', relrowsecurity, coalesce(relacl, acldefault('r', relowner))::text))
  from pg_class where relnamespace = 'public'::regnamespace and relkind = 'r'
union all
select 'Grunddaten gebaeude_typen', md5(coalesce(string_agg(t::text, ',' order by t.id), '')) from public.gebaeude_typen t
union all
select 'Grunddaten forschung_typen', md5(coalesce(string_agg(t::text, ',' order by t.id), '')) from public.forschung_typen t
union all
select 'Grunddaten lore_schnipsel', md5(coalesce(string_agg(t::text, ',' order by t.stufe, t.nummer), '')) from public.lore_schnipsel t
union all
select 'Spielwert ' || bereich || '.' || name, md5(t::text) from public.regeln t
order by 1"

psql -d aus_migrationen -tA -F ' ' -c "$FINGERABDRUCK" > /tmp/fingerabdruck_migrationen.txt
psql -d aus_modulen -tA -F ' ' -c "$FINGERABDRUCK" > /tmp/fingerabdruck_module.txt

if diff /tmp/fingerabdruck_migrationen.txt /tmp/fingerabdruck_module.txt > /tmp/fingerabdruck_diff.txt; then
  echo "Module und Migrationen stimmen überein ($(wc -l < /tmp/fingerabdruck_module.txt) Objekte verglichen)."
else
  echo "Module und Migrationen weichen ab (< nur in Migrationen bzw. andere Fassung, > in den Modulen):"
  grep '^[<>]' /tmp/fingerabdruck_diff.txt | cut -c1-2,3- | awk '{ $NF=""; print }'
  exit 1
fi
