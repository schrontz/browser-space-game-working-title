#!/usr/bin/env bash
# Prüft, was der feste Ablauf nicht sieht: lange Abwesenheit mit Routen, Lieferungen zwischen Siedlungen und
# gleichzeitige Anfragen (Spiel-Check vom 26.12.2026). Läuft am Ende von pruefen.sh in derselben Test-Datenbank.
set -euo pipefail
cd "$(dirname "$0")/../.."
DB=${1:-pruefstand}
sql() { psql -d "$DB" -qAt -v ON_ERROR_STOP=1 "$@"; }
A=00000000-0000-0000-0000-0000000000
fehler=0
gleich() { if [[ "$2" == "$3" ]]; then echo "  ok   $1"; else echo "  ROT  $1"; echo "       erwartet: $3"; echo "       ist:      $2"; fehler=1; fi; }
stimmt() { if [[ "$2" == t ]]; then echo "  ok   $1"; else echo "  ROT  $1 ($3)"; fehler=1; fi; }
etappe() { sql -c "update public.regeln set wert = '$1' where bereich = 'spiel' and name = 'rechenzeit_max'"; }
laden="select coalesce((public.spiel_laden()->>'aufholen')::float8, 0) > 0"
echo "Nachholen und gleichzeitige Anfragen:"

# 1. Lieferungen Neben- an Hauptsiedlung: 24 Stunden am Stück = 96 mal 15 Minuten
etappe 100000
sql -c "delete from auth.users where id in ('${A}02', '${A}03')"  # Reste eines früheren Laufs
sql -f tests/pruefstand/nachholen.sql
lauf() { sql <<SQL
begin; select setseed(0.1);
do \$\$ begin
  perform pruefstand.nachschub('${A}01', 2, 1);
  for i in 1..$1 loop perform pruefstand.zurueck(24.0 / $1); perform public.spiel_laden(); end loop;
end \$\$;
select pruefstand.kurz('${A}01'); rollback;
SQL
}
gleich "Lieferungen offline wie beim Zuschauen (24 Std.)" "$(lauf 1)" "$(lauf 96)"

# 2. Lange Abwesenheit: in Etappen dasselbe Ergebnis wie am Stück, und jeder Aufruf bleibt kurz
sql -c "begin" -c "select setseed(0.2)" -c "select pruefstand.nachschub('${A}02', 3, 2)" -c "select pruefstand.zurueck(36)" -c "commit" > /dev/null
soll=$(sql -c "begin" -c "set local test.uid = '${A}02'" -c "do 'begin perform public.spiel_laden(); end'" -c "select pruefstand.kurz('${A}02')" -c "rollback")
etappe 0.05  # sehr kurz, damit auch ein schneller Rechner mehrere Etappen braucht
sql -c "update public.spielstaende set echtzeit = now() - interval '36 hours' where spieler = '${A}02'" > /dev/null
n=0; weiter=t; laengste=0; spielzug=""
while [[ $weiter == t && $n -lt 500 ]]; do
  start=$(date +%s%N)
  weiter=$(sql -c "set test.uid = '${A}02'" -c "set statement_timeout = '8s'" -c "$laden")
  ms=$(( ($(date +%s%N) - start) / 1000000 )); (( ms > laengste )) && laengste=$ms; n=$((n + 1))
  # Rechenzeit 0 = genau ein Zeitabschnitt je Aufruf: So ist der Rest sicher noch nicht nachgeholt, egal wie schnell der Rechner ist
  if [[ $n == 1 ]]; then etappe 0; spielzug=$(sql -c "set test.uid = '${A}02'" -c "select public.spiel_bauen('lager', 2, 0)" 2>&1 | grep -c 'holen noch die Zeit' || true); etappe 0.05; fi
done
stimmt "36 Std. Abwesenheit in Etappen geschafft ($n Aufrufe, längster $laengste ms)" "$([[ $weiter == f && $n -gt 1 ]] && echo t || echo f)" "weiter=$weiter, Aufrufe=$n"
gleich "Spielzüge warten, bis alles nachgeholt ist" "$spielzug" 1
ist=$(sql -c "select pruefstand.kurz('${A}02')")
# Zwischen den Etappen vergehen ein paar echte Sekunden, deshalb bis auf 0,5 % gleich
stimmt "Etappen ergeben dasselbe wie am Stück" "$(python3 - "$ist" "$soll" <<'PY'
import re, sys
a, b = ([float(x) for x in re.findall(r"[0-9]+", t)] for t in sys.argv[1:3])
print("t" if len(a) == len(b) and all(abs(x - y) <= 2 + 0.005 * y for x, y in zip(a, b)) else "f")
PY
)" "erwartet $soll, ist $ist"

# 3. Gleichzeitige Anfragen: kein Abbruch, keine geschenkte Spielzeit
etappe 3
sql -c "select setseed(0.3)" -c "select pruefstand.nachschub('${A}03', 3, 1)" > /dev/null
# Expeditionszentrum in der letzten Siedlung: Trupps ausbilden rechnet erst dort, dann in der gewählten (andere Reihenfolge als Laden)
sql -c "insert into public.gebaeude (user_id, typ, q, r, stufe) select (public._siedlungen('${A}03'::uuid))[3], 'expeditionszentrum', 2, 0, 9" \
    -c "update public.spielstaende set vorrat = vorrat || '{\"Ferrit\": 900000, \"Stahl\": 900000}' where spieler = '${A}03'"
uhr="select extract(epoch from max(echtzeit))::numeric || ' ' || max(spielzeit)::numeric from public.spielstaende where spieler = '${A}03'"
read -r e0 s0 <<< "$(sql -c "$uhr")"
aus=$(mktemp)
for runde in 1 2 3; do
  for i in $(seq 1 6); do
    sql -c "set test.uid = '${A}03'" -c "select 1 from public.spiel_laden()" >> "$aus" 2>&1 &
    sql -c "set test.uid = '${A}03'" -c "select 1 from public.spiel_siedlung_waehlen((public._siedlungen('${A}03'::uuid))[1 + $i % 3])" >> "$aus" 2>&1 &
    sql -c "set test.uid = '${A}03'" -c "delete from public.trupps where user_id = auth.uid()" -c "select 1 from public.spiel_trupp_ausbilden()" >> "$aus" 2>&1 &
    sql -c "set test.uid = '${A}03'" -c "select 1 from public.spiel_leistung((select max(id) from public.gebaeude where typ = 'steinbruch' and user_id = public._ort()), 100)" >> "$aus" 2>&1 &
  done; wait || true
done
read -r e1 s1 <<< "$(sql -c "$uhr")"
# Absagen wie „Mehr Trupps gehen erst …“ sind in Ordnung, gegenseitiges Blockieren nicht
gleich "72 gleichzeitige Anfragen blockieren sich nicht" "$(grep -cE 'ERROR: +(deadlock|canceling)' "$aus" || true)" 0
stimmt "Keine geschenkte Spielzeit" "$(sql -c "select abs(($s1 - $s0) - ($e1 - $e0)) < 0.01")" "Spielzeit +$(sql -c "select round($s1 - $s0, 2)") s in $(sql -c "select round($e1 - $e0, 2)") s"

# 4. Notausgang: Kommt die Zeitrechnung nicht voran, steckt der Spielstand trotzdem nicht fest
etappe 1
fest=$(sql <<SQL 2> /dev/null
begin; set local test.uid = '${A}03'; select pruefstand.zurueck(1);
create or replace function public._fortschreiben(p_user uuid, p_bis float8) returns void language sql as 'select null::void';
$laden; rollback;
SQL
)
gleich "Notausgang, wenn die Rechnung auf der Stelle tritt" "$(tail -1 <<< "$fest")" f

if [[ $fehler == 1 ]]; then echo "Nachholen ROT"; exit 1; fi
echo "Nachholen GRÜN"
