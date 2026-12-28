-- Prüfungen für basis.sh. Nur in der Test-Datenbank.
-- Schlägt eine fehl, gehört die genannte Tabelle oder Änderung in public._basis_abdruck (supabase/module/kern/funktionen.sql).

-- Überwachung aus hilfen.sql abschalten, nachholen.sh misst danach echte Zeiten
drop function public._basis(uuid);
alter function public._basis_echt(uuid) rename to _basis;

create table pruefstand.basis_protokoll (nr serial, ok boolean not null, text text not null);

-- 1. Alle Tabellen, die _basis_rechnen über irgendeine Funktion liest, müssen auch im Fingerabdruck vorkommen
with recursive f(wurzel, name) as (
  select w collate "C", w collate "C" from unnest(array['_basis_rechnen', '_basis_abdruck']) w
  union
  select f.wurzel, m[1] collate "C" from f
    join pg_proc p on p.proname = f.name and p.pronamespace = 'public'::regnamespace,
    regexp_matches(p.prosrc, 'public\.(\w+)\s*\(', 'g') m
), t as (
  select distinct f.wurzel, m[1] as tabelle from f
    join pg_proc p on p.proname = f.name and p.pronamespace = 'public'::regnamespace,
    regexp_matches(p.prosrc, 'public\.(\w+)', 'g') m
  where exists (select 1 from pg_class c where c.relname = m[1] and c.relnamespace = 'public'::regnamespace and c.relkind = 'r')
), fehlt as (
  select string_agg(tabelle, ', ' order by tabelle) as liste from (
    select tabelle from t where wurzel = '_basis_rechnen' except select tabelle from t where wurzel = '_basis_abdruck') x
)
insert into pruefstand.basis_protokoll (ok, text)
  select liste is null and (select count(*) from t where wurzel = '_basis_rechnen') >= 10,
         'Fingerabdruck kennt alle gelesenen Tabellen' || coalesce(', es fehlt: ' || liste, '') from fehlt;

-- 2. Einzelne Änderungen: Der gespeicherte Wert muss danach ungültig sein (p_neu) oder gültig bleiben
create function pruefstand.basis_nach(p_text text, p_neu boolean, p_sql text) returns void language plpgsql as $$
declare o uuid := public._ort(); vor text; nach text; n bigint; gleich boolean;
begin
  perform public._basis_merken(o);
  vor := public._basis_abdruck(o);
  begin
    execute replace(p_sql, ':ort', quote_literal(o));
    get diagnostics n = row_count;
    nach := public._basis_abdruck(o);
    gleich := public._basis(o) = public._basis_rechnen(o);
    raise exception using errcode = 'P0099';  -- Änderung zurücknehmen
  exception when sqlstate 'P0099' then null;
  end;
  insert into pruefstand.basis_protokoll (ok, text) values (
    coalesce((vor <> nach) = p_neu and gleich and (n > 0 or p_sql ilike 'create%'), false),
    p_text || case when p_neu then ': rechnet neu' else ': bleibt gespeichert' end);
end $$;

-- Ein Spieler mit Strom, Wegen, Forschung und einer zweiten Siedlung auf einem anderen Kontinent
insert into auth.users (id, email) values ('00000000-0000-0000-0000-0000000000b1', 'basis@test');
select set_config('test.uid', '00000000-0000-0000-0000-0000000000b1', false) \g /dev/null
do $$
declare o uuid := '00000000-0000-0000-0000-0000000000b1'; z uuid := '00000000-0000-0000-0000-0000000000b2';
begin
  perform public.spiel_laden();
  insert into public.siedlungen (id, user_id, nr, x, y, name) values (z, o, 1, 1, 0, 'Test');
  insert into public.planet_funde (user_id, nr, zone, groesse, ab) values (o, 1, 'trocken', 'groß', 0);
  insert into public.spielstaende (user_id, vorrat, spieler, spielzeit, echtzeit) select z, vorrat, o, spielzeit, echtzeit from public.spielstaende where user_id = o;
  insert into public.orte (user_id, seed, generator_version) select z, 'zwei', generator_version from public.orte where user_id = o;
  insert into public.gebaeude (user_id, typ, q, r, stufe) values (z, 'arche', 0, 0, 5), (z, 'steinbruch', 1, 0, 3), (z, 'windrad', 0, 1, 4),
    (z, 'wohngebaeude', -1, 0, 4), (z, 'wirtschaftslabor', 0, -1, 2);
  insert into public.netz (user_id, q, r, trasse, weg) values (z, 1, 0, 1, 1), (z, 0, 1, 1, 0);
  insert into public.forschungen (user_id, forschung, stufe) values (o, 'W1', 1);
  insert into public.spieler_wahl (user_id, ort) values (o, z);
end $$;

select pruefstand.basis_nach(t, neu, s) from (values
  ('Gebäude ausgebaut', true, 'update public.gebaeude set stufe = stufe + 1 where user_id = :ort and typ = ''steinbruch'''),
  ('Gebäude gebaut', true, 'insert into public.gebaeude (user_id, typ, q, r, stufe) values (:ort, ''lager'', 1, 1, 1)'),
  ('Gebäude abgerissen', true, 'delete from public.gebaeude where user_id = :ort and typ = ''windrad'''),
  ('Gebäude umgezogen', true, 'update public.gebaeude set q = 2 where user_id = :ort and typ = ''steinbruch'''),
  ('Leistung geändert', true, 'update public.gebaeude set leistung = 50 where user_id = :ort and typ = ''steinbruch'''),
  ('Priorität geändert', true, 'update public.gebaeude set prioritaet = 1 where user_id = :ort and typ = ''steinbruch'''),
  ('Trasse gebaut', true, 'insert into public.netz (user_id, q, r, trasse, weg) values (:ort, -1, 0, 1, 0)'),
  ('Weg abgerissen', true, 'update public.netz set weg = 0 where user_id = :ort and weg > 0'),
  ('Vorkommen geändert', true, 'insert into public.vorkommen (user_id, q, r, rohstoff) values (:ort, 1, 0, ''Gestein'') on conflict (user_id, q, r) do update set rohstoff = ''Gestein-neu'''),
  ('Forschung fertig', true, 'update public.forschungen set stufe = stufe + 1 where user_id = auth.uid()'),
  ('Forschung in der Warteliste', true, 'insert into public.forschungsauftraege (user_id, forschung, ziel_stufe, labor, kosten, punkte) values (:ort, ''W1'', 2, ''wirtschaftslabor'', ''{}'', 0)'),
  ('Zone des Kontinents bekannt', true, 'update public.planet_funde set zone = ''arktisch'' where user_id = auth.uid()'),
  ('Erster lückenhafter Fund', true, 'insert into public.lore_funde (user_id, stufe, nummer, nr, x, y) values (auth.uid(), 4, 1, 0, 1, 1)'),
  ('Gewöhnlicher Fund', false, 'insert into public.lore_funde (user_id, stufe, nummer, nr, x, y) values (auth.uid(), 1, 1, 0, 1, 1)'),
  ('Lage der Siedlung geändert', true, 'update public.siedlungen set x = x + 1 where id = :ort'),
  ('Seed geändert', true, 'update public.orte set seed = ''anders'' where user_id = :ort'),
  ('Schwerpunkt gewählt', true, 'update public.spielstaende set schwerpunkt = ''Bergbau'', schwerpunkt_ab = 0 where user_id = :ort'),
  ('Spielwert geändert', true, 'update public.regeln set wert = ''0.5'' where bereich = ''spiel'' and name = ''forschung_bonus'''),
  ('Gebäudetyp geändert', true, 'update public.gebaeude_typen set arbeiter = arbeiter + 1 where id = ''steinbruch'''),
  ('Funktion durch eine Migration geändert', true, 'create or replace function public._umkreis(p_q integer, p_r integer, p_d integer) returns text[] language sql immutable as ''select array[p_q || $a$,$a$ || p_r]'''),
  ('Vorrat und Zeit vergangen', false, 'update public.spielstaende set vorrat = ''{"Wasser": 7}'', spielzeit = spielzeit + 9999, forschungspunkte = 3 where user_id = :ort')
) v(t, neu, s) \g /dev/null

-- 3. Ein Schwerpunkt wird später wirksam: Allein dass Zeit vergeht, muss dann neu rechnen lassen
update public.spielstaende set schwerpunkt = 'Bergbau', schwerpunkt_ab = spielzeit + 5000 where user_id = public._ort();
select pruefstand.basis_nach('Schwerpunkt wird mit der Zeit wirksam', true,
  'update public.spielstaende set spielzeit = spielzeit + 6000 where user_id = :ort') \g /dev/null

delete from auth.users where id = '00000000-0000-0000-0000-0000000000b1';
insert into pruefstand.basis_protokoll (ok, text)
  select not exists (select 1 from public.bilanz_basis where ort in ('00000000-0000-0000-0000-0000000000b1', '00000000-0000-0000-0000-0000000000b2')),
         'Gelöschter Spieler hinterlässt nichts';

select case when ok then '  ok   ' else '  ROT  ' end || text from pruefstand.basis_protokoll order by nr;
