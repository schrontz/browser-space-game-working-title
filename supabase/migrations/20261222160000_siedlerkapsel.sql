-- Kontinent Schritt 5: Siedlerkapsel, zweite Siedlung, gemeinsamer Kachelvorrat, Landvermessung mit 2 Stufen
-- (Lutz, 22.12.2026, Konzept docs/kontinent.md). ❓ = Annahme von Claude.
-- - Siedlerkapsel aus dem Expeditionszentrum: 5.000 Ferrit, 3.000 Gestein, 500 Stahl, 4 Stunden; jede weitere das Doppelte.
-- - Reise 1 Stunde pro Feld. Ziel: ein erkundeter Siedlungsplatz. Die neue Siedlung startet wie das Spiel am Anfang.
-- - Höchstens 4 Siedlungen und zusammen 610 Kacheln (alle freigeschalteten Ringe zählen).
-- - Landvermessung (K1) hat nur noch 2 Stufen und wirkt nur in der Siedlung mit dem Kolonielabor.
--   Spielstände über Stufe 2: unbebaute Zusatzringe fallen weg, bebaute bleiben (Lutz).

-- Regeln: kopiert aus der jüngsten Fassung, ergänzt um die Siedlungen
create or replace function public._kontinent_regel(p_name text) returns jsonb
language sql immutable set search_path = '' as $$
  select case p_name
    when 'radius' then '4'::jsonb          -- 4 Ringe um die Hauptsiedlung = 61 Felder
    when 'bekannt_radius' then '1'::jsonb  -- am Anfang bekannt: eigenes Feld und direkte Nachbarn
    -- Gelände nach geglättetem Zufallswert (0 bis 1), von unten nach oben. ❓ Vorschlag von Claude
    when 'gelaende' then '[
      {"name":"See","bis":0.18},
      {"name":"Ebene","bis":0.45},
      {"name":"Wald","bis":0.65},
      {"name":"Hügel","bis":0.82},
      {"name":"Gebirge","bis":1.01}]'::jsonb
    -- Trupps
    when 'trupp_kosten' then '{"Ferrit":300,"Stahl":100}'::jsonb
    when 'trupp_ausbildung' then '1200'::jsonb        -- 20 Minuten Spielzeit; ❓ einer nach dem anderen
    when 'trupps_je_stufe' then '1'::jsonb
    -- Reisen: je Feld Entfernung (hin und zurück zusammen)
    when 'reise_dauer_feld' then '3600'::jsonb        -- 1 Stunde
    when 'reise_versorgung_feld' then '{"Nahrung":100,"Wasser":100}'::jsonb
    when 'reise_arbeiter' then '5'::jsonb             -- fehlen in der Siedlung, solange der Trupp unterwegs ist
    -- Risiko
    when 'risiko_spaet' then '0.15'::jsonb            -- kommt später zurück
    when 'spaet_faktor' then '1.5'::jsonb             -- ❓ dann dauert die Reise 50 % länger
    when 'risiko_verlust_nah' then '0.02'::jsonb      -- Nachbarfeld
    when 'risiko_verlust_weit' then '0.04'::jsonb     -- äußerster Ring
    -- Höhlen
    when 'hoehle_anteil' then '0.25'::jsonb           -- ❓ etwa jedes vierte Feld (nicht auf See)
    when 'hoehle_verlust' then '0.08'::jsonb          -- ersetzt das normale Risiko der Reise
    when 'hoehle_menge_min' then '500'::jsonb
    when 'hoehle_menge_max' then '1500'::jsonb
    when 'hoehle_rohstoffe' then '["Ferrit","Quarzit","Gestein","Kohle"]'::jsonb  -- ❓
    -- Siedlungen
    when 'siedlungen_max' then '4'::jsonb
    when 'kacheln_max' then '610'::jsonb              -- alle freigeschalteten Ringe aller Siedlungen zusammen
    when 'ringe_max' then '10'::jsonb                 -- Arche höchstens 8 Ringe, mit Landvermessung 10
    when 'kapsel_kosten' then '{"Ferrit":5000,"Gestein":3000,"Stahl":500}'::jsonb  -- jede weitere das Doppelte
    when 'kapsel_bauzeit' then '14400'::jsonb         -- 4 Stunden; ❓ eine nach der anderen
    when 'kapsel_reise_feld' then '3600'::jsonb       -- 1 Stunde pro Feld
    when 'siedlungsplatz_anteil' then '0.5'::jsonb    -- ❓ etwa jedes zweite Feld mit Ebene, Wald oder Hügel
  end
$$;

-- Kapseln: in Bau (fertig in der Zukunft), bereit, oder unterwegs (ende gesetzt)
create table public.kapseln (
  id bigint generated always as identity primary key,
  user_id uuid not null references public.spielstaende (user_id) on delete cascade,  -- Spieler
  fertig double precision not null,
  kosten jsonb not null,
  x int, y int, start double precision, ende double precision
);
create index on public.kapseln (user_id);
alter table public.kapseln enable row level security;

-- Landvermessung: 2 Stufen, Voraussetzungen der Siedlerkapsel
update public.forschung_typen set hoechststufe = 2 where id = 'K1';
update public.forschung_typen set voraussetzungen = '{K1,K7}' where id = 'K5';

-- Position einer Siedlung auf dem Kontinent (Hauptsiedlung in der Mitte)
create or replace function public._ort_lage(p_ort uuid) returns int[]
language sql stable set search_path = '' as $$
  select coalesce((select array[s.x, s.y] from public.siedlungen s where s.id = p_ort), array[0, 0])
$$;

-- Ringe aus Landvermessung: nur in der Siedlung mit dem Kolonielabor
create or replace function public._k1_ringe(p_ort uuid) returns int
language sql stable set search_path = '' as $$
  select case when exists (select 1 from public.gebaeude g where g.user_id = p_ort and g.typ = 'kolonielabor')
    then least(public._forschung_stufe(p_ort, 'K1'), 2) else 0 end
$$;

create or replace function public._kacheln_bei(p_ringe int) returns int
language sql immutable set search_path = '' as $$ select 1 + 3 * p_ringe * (p_ringe + 1) $$;

-- Ringe einer Siedlung, wenn alle Arche-Aufträge in der Liste fertig sind
create or replace function public._ringe_geplant(p_ort uuid) returns int
language sql stable set search_path = '' as $$
  select greatest(
    (select ringe from public.spielstaende where user_id = p_ort),
    coalesce((select max(b.ziel_stufe) from public.bauauftraege b join public.gebaeude g on g.id = b.gebaeude_id
              where b.user_id = p_ort and g.typ = 'arche'), 0) + 2 + public._k1_ringe(p_ort))
$$;

-- Genutzte Kacheln aller Siedlungen eines Spielers (inklusive Kapseln unterwegs)
create or replace function public._kacheln_genutzt(p_spieler uuid) returns int
language sql stable set search_path = '' as $$
  select coalesce((select sum(public._kacheln_bei(public._ringe_geplant(o))) from unnest(public._siedlungen(p_spieler)) o
                   where exists (select 1 from public.spielstaende s where s.user_id = o)), 0)::int
       + (select count(*) from public.kapseln k where k.user_id = p_spieler and k.ende is not null)::int
         * public._kacheln_bei(3)
$$;

-- Passt ein weiterer Ring in den Kachelvorrat?
create or replace function public._ring_pruefen(p_ort uuid, p_neue_ringe int) returns void
language plpgsql stable set search_path = '' as $$
declare alt int := public._ringe_geplant(p_ort); frei int;
begin
  if p_neue_ringe <= alt then return; end if;
  frei := (public._kontinent_regel('kacheln_max'))::text::int - public._kacheln_genutzt(public._spieler(p_ort));
  if public._kacheln_bei(p_neue_ringe) - public._kacheln_bei(alt) > frei then
    raise exception 'Der Kachelvorrat des Kontinents reicht nicht (noch % Kacheln frei, % nötig).',
      frei, public._kacheln_bei(p_neue_ringe) - public._kacheln_bei(alt);
  end if;
  if p_neue_ringe > (public._kontinent_regel('ringe_max'))::text::int then
    raise exception 'Eine Siedlung hat höchstens % Ringe.', public._kontinent_regel('ringe_max');
  end if;
end $$;

-- Siedlungsplatz (aus dem Seed): ❓ etwa die Hälfte der Felder mit Ebene, Wald oder Hügel
create or replace function public._siedlungsplatz(p_seed text, p_x int, p_y int) returns boolean
language sql immutable set search_path = '' as $$
  select (p_x <> 0 or p_y <> 0)
     and public._kontinent_gelaende(p_seed, p_x, p_y) in ('Ebene', 'Wald', 'Hügel')
     and public._zufall(p_seed, 'siedlungsplatz', p_x, p_y) < (public._kontinent_regel('siedlungsplatz_anteil'))::text::float8
$$;

-- Kann der Spieler hier jetzt eine Siedlung gründen? null = ja, sonst der Grund
create or replace function public._gruenden_sperre(p_spieler uuid, p_x int, p_y int) returns text
language sql stable set search_path = '' as $$
  select case
    when not public._kontinent_bekannt(p_spieler, p_x, p_y) then 'Das Feld ist noch nicht erkundet.'
    when not public._siedlungsplatz(public._kontinent_seed(p_spieler), p_x, p_y) then 'Hier ist kein Platz für eine Siedlung.'
    when exists (select 1 from unnest(public._siedlungen(p_spieler)) o
                 where public._feld_abstand(p_x - (public._ort_lage(o))[1], p_y - (public._ort_lage(o))[2]) < 2)
      then 'Zu nah an einer Siedlung (mindestens ein Feld Abstand).'
    when exists (select 1 from public.kapseln k where k.user_id = p_spieler and k.x = p_x and k.y = p_y)
      then 'Dorthin ist schon eine Kapsel unterwegs.'
  end
$$;

-- Kosten der nächsten Kapsel: jede weitere das Doppelte
create or replace function public._kapsel_kosten(p_spieler uuid) returns jsonb
language sql stable set search_path = '' as $$
  select jsonb_object_agg(key, value::numeric * power(2, n))
  from jsonb_each_text(public._kontinent_regel('kapsel_kosten')),
       (select (select count(*) from public.siedlungen where user_id = p_spieler)
             + (select count(*) from public.kapseln where user_id = p_spieler) as n) z
$$;

-- Angekommene Kapseln: neue Siedlung anlegen
create or replace function public._kapseln_abschliessen(p_user uuid, p_zeit double precision, p_bis double precision) returns void
language plpgsql set search_path = '' as $$
declare k record; sp uuid := public._spieler(p_user); neu uuid; nr int; st record;
begin
  if p_user <> public._expeditionsort(sp) then return; end if;
  select * into st from public.spielstaende where user_id = p_user;
  for k in select * from public.kapseln where user_id = sp and ende is not null and ende <= p_zeit + 1e-9 order by ende, id loop
    nr := (select count(*) from public.siedlungen where user_id = sp) + 2;
    insert into public.siedlungen (user_id, x, y, name) values (sp, k.x, k.y, 'Siedlung ' || nr) returning id into neu;
    -- Uhr der neuen Siedlung läuft ab jetzt gleich mit den anderen
    insert into public.spielstaende (user_id, vorrat, spieler, spielzeit, echtzeit, zeitfaktor)
      values (neu, public._regel('startvorrat'), sp, p_bis, now(), st.zeitfaktor);
    insert into public.orte (user_id, seed, generator_version)
      select neu, public._seed_ableiten(o.seed, 'siedlung', k.x, k.y), o.generator_version from public.orte o where o.user_id = sp;
    insert into public.gebaeude (user_id, typ, q, r, stufe) values (neu, 'arche', 0, 0, 1);
    perform public._vorkommen_verteilen(neu, 1, 3, (public._regel('vorkommen_start'))::text::int);
    -- Die Umgebung der neuen Siedlung ist bekannt
    insert into public.kontinent_erkundet (user_id, x, y)
      select sp, k.x + d.dx, k.y + d.dy from (values (0,0),(1,0),(-1,0),(0,1),(0,-1),(1,-1),(-1,1)) d(dx, dy)
      where public._feld_abstand(k.x + d.dx, k.y + d.dy) <= (public._kontinent_regel('radius'))::text::int
      on conflict do nothing;
    delete from public.kapseln where id = k.id;
  end loop;
end $$;

-- Alle Siedlungen eines Spielers auf die aktuelle Zeit bringen
create or replace function public._alle_aktualisieren(p_spieler uuid) returns void
language plpgsql set search_path = '' as $$
declare o uuid;
begin
  foreach o in array public._siedlungen(p_spieler) loop
    perform public._aktualisieren(o);
  end loop;
end $$;

-- Siedlerkapsel bauen (im Expeditionszentrum, eine nach der anderen)
create or replace function public.spiel_kapsel_bauen() returns jsonb
language plpgsql security definer set search_path = '' as $$
declare sp uuid := auth.uid(); u uuid; st record; k jsonb; ab float8;
begin
  perform public._alle_aktualisieren(sp);
  u := public._expeditionsort(sp);
  select * into st from public.spielstaende where user_id = u for update;
  if public._forschung_stufe(sp, 'K5') < 1 then raise exception 'Erst die Forschung Siedlerkapsel erforschen.'; end if;
  if public._zentrum_stufe(sp) < 1 then raise exception 'Erst ein Expeditionszentrum bauen.'; end if;
  if (select count(*) from public.siedlungen where user_id = sp) + 1 + (select count(*) from public.kapseln where user_id = sp)
     >= (public._kontinent_regel('siedlungen_max'))::text::int then
    raise exception 'Mehr als % Siedlungen gehen nicht.', public._kontinent_regel('siedlungen_max');
  end if;
  k := public._kapsel_kosten(sp);
  perform public._bezahlen(u, k);
  select greatest(st.spielzeit, coalesce(max(fertig), 0)) into ab from public.kapseln where user_id = sp;
  insert into public.kapseln (user_id, fertig, kosten) values (sp, ab + (public._kontinent_regel('kapsel_bauzeit'))::text::float8, k);
  return public._stand(public._ort());
end $$;

-- Kapsel losschicken
create or replace function public.spiel_kapsel_senden(p_x int, p_y int) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare sp uuid := auth.uid(); u uuid; st record; kid bigint; sperre text; lage int[];
begin
  perform public._alle_aktualisieren(sp);
  u := public._expeditionsort(sp);
  select * into st from public.spielstaende where user_id = u for update;
  sperre := public._gruenden_sperre(sp, p_x, p_y);
  if sperre is not null then raise exception '%', sperre; end if;
  if public._kacheln_genutzt(sp) + public._kacheln_bei(3) > (public._kontinent_regel('kacheln_max'))::text::int then
    raise exception 'Der Kachelvorrat des Kontinents reicht nicht für eine neue Siedlung.';
  end if;
  select id into kid from public.kapseln where user_id = sp and ende is null and fertig <= st.spielzeit + 1e-9 order by id limit 1;
  if kid is null then raise exception 'Keine Siedlerkapsel bereit.'; end if;
  lage := public._ort_lage(u);
  update public.kapseln set x = p_x, y = p_y, start = st.spielzeit,
    ende = st.spielzeit + public._feld_abstand(p_x - lage[1], p_y - lage[2]) * (public._kontinent_regel('kapsel_reise_feld'))::text::float8
    where id = kid;
  return public._stand(public._ort());
end $$;

-- Siedlung wechseln
create or replace function public.spiel_siedlung_waehlen(p_ort uuid) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare sp uuid := auth.uid();
begin
  if not (p_ort = any(public._siedlungen(sp))) then raise exception 'Diese Siedlung gibt es nicht.'; end if;
  insert into public.spieler_wahl (user_id, ort) values (sp, p_ort) on conflict (user_id) do update set ort = excluded.ort;
  perform public._alle_aktualisieren(sp);
  return public._stand(p_ort);
end $$;


create or replace function public._auftraege_abschliessen(p_user uuid, p_zeit double precision) returns void
language plpgsql set search_path = '' as $$
declare a record; alt int; neu int;
begin
  for a in select b.*, g.typ from public.bauauftraege b join public.gebaeude g on g.id = b.gebaeude_id
           where b.user_id = p_user and b.bau_ende is not null and b.bau_ende <= p_zeit + 1e-9
           order by b.bau_ende, b.id loop
    update public.gebaeude set stufe = a.ziel_stufe where id = a.gebaeude_id;
    if a.typ = 'arche' then
      select ringe into alt from public.spielstaende where user_id = p_user;
      neu := a.ziel_stufe + 2 + public._k1_ringe(p_user);
      if neu > alt then
        update public.spielstaende set ringe = neu where user_id = p_user;
        perform public._vorkommen_verteilen(p_user, alt + 1, neu,
          (public._regel('vorkommen_pro_ring'))::text::int * (neu - alt));
      end if;
    end if;
    delete from public.bauauftraege where id = a.id;
  end loop;
  perform public._auftraege_starten(p_user, p_zeit);
end $$;

create or replace function public._forschung_abschliessen(p_user uuid, p_zeit double precision) returns void
language plpgsql set search_path = '' as $$
declare a record; alt int; ko uuid;
begin
  for a in select * from public.forschungsauftraege
           where user_id = p_user and ende is not null and ende <= p_zeit + 1e-9 order by ende, id loop
    insert into public.forschungen (user_id, forschung, stufe) values (public._spieler(p_user), a.forschung, a.ziel_stufe)
      on conflict (user_id, forschung) do update set stufe = greatest(public.forschungen.stufe, excluded.stufe);
    if a.forschung = 'K1' then
      -- Landvermessung wirkt in der Siedlung mit dem Kolonielabor
      ko := coalesce((select g.user_id from public.gebaeude g where g.typ = 'kolonielabor'
                      and g.user_id = any(public._siedlungen(public._spieler(p_user))) limit 1), p_user);
      select ringe into alt from public.spielstaende where user_id = ko;
      update public.spielstaende set ringe = alt + 1 where user_id = ko;
      perform public._vorkommen_verteilen(ko, alt + 1, alt + 1, (public._regel('vorkommen_pro_ring'))::text::int);
    end if;
    delete from public.forschungsauftraege where id = a.id;
  end loop;
  perform public._forschung_starten(p_user, p_zeit);
end $$;

create or replace function public.spiel_ausbauen(p_gebaeude bigint) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare u uuid := public._ort(); st record; g record; n int; k jsonb;
begin
  perform public._aktualisieren(u);
  select * into st from public.spielstaende where user_id = u;
  select g2.*, t.hoechststufe into g from public.gebaeude g2 join public.gebaeude_typen t on t.id = g2.typ
    where g2.id = p_gebaeude and g2.user_id = u;
  if not found then raise exception 'Gebäude nicht gefunden'; end if;
  n := public._naechste_stufe(p_gebaeude);
  if n > g.hoechststufe then raise exception 'Höchststufe erreicht'; end if;
  if g.typ = 'arche' then perform public._ring_pruefen(u, n + 2 + public._k1_ringe(u)); end if;
  perform public._platz_in_bauliste(u);
  k := public._kosten(g.typ, n);
  perform public._bezahlen(u, k);
  insert into public.bauauftraege (user_id, gebaeude_id, ziel_stufe, kosten) values (u, p_gebaeude, n, k);
  perform public._auftraege_starten(u, st.spielzeit);
  return public._stand(u);
end $$;

create or replace function public.spiel_forschen(p_forschung text) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare u uuid := public._forschungsort(public._spieler(public._ort())); st record; f record; n int; k jsonb; sperre text; wartend int; plaetze int;
begin
  perform public._aktualisieren(u);
  select * into st from public.spielstaende where user_id = u for update;
  select * into f from public.forschung_typen where id = p_forschung;
  if not found then raise exception 'Unbekannte Forschung'; end if;
  sperre := public._forschung_sperre(u, p_forschung);
  if sperre is not null then raise exception '%', sperre; end if;
  n := public._forschung_naechste(u, p_forschung);
  if p_forschung = 'K1' then
    -- Landvermessung bringt einen Ring in der Siedlung mit dem Kolonielabor: passt er in den Kachelvorrat?
    perform public._ring_pruefen(o, public._ringe_geplant(o) + 1)
      from (select coalesce((select g.user_id from public.gebaeude g where g.typ = 'kolonielabor'
              and g.user_id = any(public._siedlungen(public._spieler(u))) limit 1), u) as o) x;
  end if;
  k := public._forschung_kosten(p_forschung, n);
  if st.forschungspunkte < (k->>'punkte')::float8 then
    raise exception 'Nicht genug Forschungspunkte (% von % da).', floor(st.forschungspunkte), k->>'punkte';
  end if;
  perform public._bezahlen(u, k->'kosten');
  update public.spielstaende set forschungspunkte = forschungspunkte - (k->>'punkte')::float8 where user_id = u;
  insert into public.forschungsauftraege (user_id, forschung, ziel_stufe, labor, kosten, punkte)
    values (u, p_forschung, n, f.labor, k->'kosten', (k->>'punkte')::float8);
  perform public._forschung_starten(u, st.spielzeit);
  select count(*) into wartend from public.forschungsauftraege where user_id = u and start is null;
  select count(distinct typ) + 1 into plaetze from public.gebaeude where user_id = u and stufe >= 1
    and typ in (select distinct labor from public.forschung_typen);
  if wartend > plaetze then
    raise exception 'Die Forschungs-Warteliste ist voll (% Plätze).', plaetze;
  end if;
  perform public._aktualisieren(public._ort());
  return public._stand(public._ort());
end $$;

create or replace function public._fortschreiben(p_user uuid, p_bis double precision) returns void
language plpgsql set search_path = '' as $$
declare
  res text[] := array(select jsonb_array_elements_text(public._regel('rohstoffe')));
  t float8; v jsonb; bil jsonb; cap float8; cap_lager float8; cap_gas float8; tn float8; tb float8;
  rate float8; s float8; neu float8; k int; runde int := 0;
  fp float8; fmax float8; tf float8; te float8; fpause bigint[]; epause bigint[];
begin
  loop
    runde := runde + 1;
    select spielzeit, vorrat, forschungspunkte into t, v, fp from public.spielstaende where user_id = p_user for update;
    bil := public._bilanz(p_user, v);
    cap_lager := (bil->>'lagerplatz')::float8;
    cap_gas := (bil->>'gasplatz')::float8;
    tn := p_bis;
    select min(bau_ende) into tb from public.bauauftraege where user_id = p_user and bau_ende is not null;
    if tb is not null then tn := least(tn, greatest(tb, t)); end if;
    fpause := array(select jsonb_array_elements_text(bil->'forschung_pausiert'))::bigint[];
    epause := array(select jsonb_array_elements_text(bil->'erkundung_pausiert'))::bigint[];
    select min(ende) into tf from public.forschungsauftraege where user_id = p_user and ende is not null and id <> all(fpause);
    if tf is not null then tn := least(tn, greatest(tf, t)); end if;
    select min(ende) into te from public.erkundungen where user_id = p_user and ende is not null and id <> all(epause);
    if te is not null then tn := least(tn, greatest(te, t)); end if;
    select min(ende) into te from public.expeditionen where user_id = public._spieler(p_user) and not abgeschlossen
      and p_user = public._expeditionsort(public._spieler(p_user));
    if te is not null then tn := least(tn, greatest(te, t)); end if;
    select min(ende) into te from public.kapseln where user_id = public._spieler(p_user) and ende is not null
      and p_user = public._expeditionsort(public._spieler(p_user));
    if te is not null then tn := least(tn, greatest(te, t)); end if;
    for k in 1..array_length(res, 1) loop
      cap := case when public._regel('tank_rohstoffe') ? res[k] then cap_gas else cap_lager end;
      rate := (bil->'raten'->>res[k])::float8 / 3600;
      s := coalesce((v->>res[k])::float8, 0);
      if rate < 0 and s > 1e-6 then tn := least(tn, t + s / -rate); end if;
      if rate > 0 and s < cap - 1e-6 then tn := least(tn, t + (cap - s) / rate); end if;
    end loop;
    if tn < t then tn := t; end if;

    for k in 1..array_length(res, 1) loop
      cap := case when public._regel('tank_rohstoffe') ? res[k] then cap_gas else cap_lager end;
      rate := (bil->'raten'->>res[k])::float8 / 3600;
      s := coalesce((v->>res[k])::float8, 0);
      neu := s + rate * (tn - t);
      if rate > 0 then neu := least(neu, greatest(cap, s)); end if;
      if neu < 1e-6 then neu := 0; end if;
      if abs(neu - cap) < 1e-6 then neu := cap; end if;
      v := v || jsonb_build_object(res[k], neu);
    end loop;

    -- Forschungspunkte: wachsen bis zum Vorrat (ein höherer Stand bleibt, sinkt aber nicht durch das Limit)
    fmax := public._forschung_vorrat_max(p_user);
    if fp < fmax then fp := least(fmax, fp + (bil->>'forschung_rate')::float8 / 3600 * (tn - t)); end if;

    update public.spielstaende set vorrat = v, spielzeit = tn, forschungspunkte = fp where user_id = p_user;
    -- Pausierte Forschungen und Erkundungen (zu wenig Arbeiter oder Energie): ihre Zeit läuft nicht weiter
    if tn > t then
      update public.forschungsauftraege set start = start + (tn - t), ende = ende + (tn - t) where id = any(fpause);
      update public.erkundungen set start = start + (tn - t), ende = ende + (tn - t) where id = any(epause);
    end if;
    perform public._auftraege_abschliessen(p_user, tn);
    perform public._forschung_abschliessen(p_user, tn);
    perform public._erkundung_abschliessen(p_user, tn);
    perform public._expeditionen_abschliessen(p_user, tn);
    perform public._kapseln_abschliessen(p_user, tn, p_bis);

    exit when tn >= p_bis or runde > 5000;
  end loop;
end $$;

create or replace function public._expeditionen_abschliessen(p_user uuid, p_zeit double precision) returns void
language plpgsql set search_path = '' as $$
declare e record; s text := public._kontinent_seed(p_user); gel text; h jsonb; txt text;
begin
  -- Reisen laufen in der Zeit der Siedlung mit dem Expeditionszentrum
  if p_user <> public._expeditionsort(public._spieler(p_user)) then return; end if;
  for e in select * from public.expeditionen where user_id = public._spieler(p_user) and not abgeschlossen and ende <= p_zeit + 1e-9
           order by ende, id loop
    gel := public._kontinent_gelaende(s, e.x, e.y);
    h := public._kontinent_hoehle(s, e.x, e.y);
    if e.ergebnis = 'verloren' then
      delete from public.trupps where id = e.trupp_id;
      txt := case when e.entscheidung = 'untersuchen'
        then 'Der Trupp ist bei der Untersuchung der Höhle verschüttet worden. Das Feld bleibt im Nebel.'
        else 'Der Trupp ist nicht zurückgekehrt (Bodeneinbruch). Das Feld bleibt im Nebel.' end;
    else
      insert into public.kontinent_erkundet (user_id, x, y) values (public._spieler(p_user), e.x, e.y) on conflict do nothing;
      txt := case when e.ergebnis = 'spaet' then 'Der Trupp wurde aufgehalten und kam später zurück. ' else '' end
             || 'Feld erkundet: ' || gel || '.';
      if h is not null and e.entscheidung = 'untersuchen' then
        perform public._gutschreiben(p_user, jsonb_build_object(h->>'rohstoff', (h->>'menge')::float8));
        txt := txt || ' Höhle untersucht: ' || replace(to_char((h->>'menge')::numeric, 'FM999,999'), ',', '.') || ' ' || (h->>'rohstoff') || ' mitgebracht.';
      elsif h is not null then
        txt := txt || ' Eine Höhle wurde nicht untersucht.';
      end if;
      if public._siedlungsplatz(s, e.x, e.y) then txt := txt || ' Hier ist Platz für eine Siedlung.'; end if;
    end if;
    update public.expeditionen set abgeschlossen = true, bericht = txt where id = e.id;
  end loop;
end $$;

create or replace function public._expedition_stand(p_user uuid) returns jsonb
language sql stable set search_path = '' as $$
  select jsonb_build_object(
    'zentrum', public._zentrum_stufe(p_user),
    'trupps_max', least(5, public._zentrum_stufe(p_user) * (public._kontinent_regel('trupps_je_stufe'))::text::int),
    'trupp_kosten', public._kontinent_regel('trupp_kosten'),
    'trupp_ausbildung', public._kontinent_regel('trupp_ausbildung'),
    'hoehle_verlust', public._kontinent_regel('hoehle_verlust'),
    'hoehle_menge', jsonb_build_array(public._kontinent_regel('hoehle_menge_min'), public._kontinent_regel('hoehle_menge_max')),
    'kapsel_frei', public._forschung_stufe(p_user, 'K5') >= 1,
    'kapsel_kosten', public._kapsel_kosten(public._spieler(p_user)),
    'kapsel_bauzeit', public._kontinent_regel('kapsel_bauzeit'),
    'siedlungen_max', public._kontinent_regel('siedlungen_max'),
    'kapseln', coalesce((select jsonb_agg(jsonb_build_object('id', k.id, 'fertig', k.fertig, 'x', k.x, 'y', k.y,
        'start', k.start, 'ende', k.ende) order by k.id) from public.kapseln k where k.user_id = public._spieler(p_user)), '[]'),
    'trupps', coalesce((select jsonb_agg(jsonb_build_object('id', t.id, 'fertig', t.fertig,
        'unterwegs', exists (select 1 from public.expeditionen e where e.trupp_id = t.id and not e.abgeschlossen))
        order by t.id) from public.trupps t where t.user_id = public._spieler(p_user)), '[]'),
    'reisen', coalesce((select jsonb_agg(jsonb_build_object('id', e.id, 'x', e.x, 'y', e.y, 'start', e.start, 'ende', e.ende,
          'trupp_id', e.trupp_id, 'ankunft', public._reise_ankunft(e.start, e.x, e.y), 'entscheidung', e.entscheidung,
          -- Höhle erst zeigen, wenn der Trupp angekommen ist (der Seed bleibt auf dem Server)
          'hoehle', st.spielzeit + 1e-9 >= public._reise_ankunft(e.start, e.x, e.y)
                    and public._kontinent_hoehle(public._kontinent_seed(p_user), e.x, e.y) is not null)
        order by e.ende) from public.expeditionen e, public.spielstaende st
        where e.user_id = public._spieler(p_user) and not e.abgeschlossen
          and st.user_id = public._expeditionsort(public._spieler(p_user))), '[]'),
    'berichte', coalesce((select jsonb_agg(b) from (
        select jsonb_build_object('id', e.id, 'x', e.x, 'y', e.y, 'ende', e.ende, 'ergebnis', e.ergebnis, 'bericht', e.bericht) b
        from public.expeditionen e where e.user_id = public._spieler(p_user) and e.abgeschlossen order by e.ende desc, e.id desc limit 5) x), '[]'))
$$;

create or replace function public._stand(p_user uuid) returns jsonb
language sql stable set search_path = '' as $$
  select jsonb_build_object(
    'spielzeit', s.spielzeit, 'zeitfaktor', s.zeitfaktor, 'ringe', s.ringe, 'vorrat', s.vorrat,
    'bilanz', public._bilanz(p_user, s.vorrat),
    'leistung_stufen', public._regel('leistung_stufen'),
    'expedition', public._expedition_stand(p_user),
    -- Siedlungen des Spielers und gemeinsamer Kachelvorrat
    'siedlung', p_user,
    'siedlungen', (select jsonb_agg(jsonb_build_object('id', o, 'x', (public._ort_lage(o))[1], 'y', (public._ort_lage(o))[2],
        'name', coalesce((select name from public.siedlungen where id = o), 'Hauptsiedlung'),
        'ringe', (select ringe from public.spielstaende where user_id = o)) order by i)
      from unnest(public._siedlungen(public._spieler(p_user))) with ordinality u(o, i)),
    'kacheln', jsonb_build_object('genutzt', public._kacheln_genutzt(public._spieler(p_user)),
      'max', public._kontinent_regel('kacheln_max')),
    'bauliste_plaetze', jsonb_build_object(
      'gleichzeitig', public._regel('auftraege_gleichzeitig'), 'warteplaetze', public._regel('auftraege_warteplaetze')),
    'abriss_erstattung', public._regel('abriss_erstattung'),
    'vorkommen_bonus', public._regel('vorkommen_bonus'),
    'verbrauch_pro_bewohner', public._regel('verbrauch_pro_bewohner'),
    'tank_rohstoffe', public._regel('tank_rohstoffe'),
    'gehalt_rohstoffe', public._regel('gehalt_rohstoffe'),
    'gehalt_stufen', public._regel('gehalt_stufen'),
    -- Gehalt nur für bekannte Kacheln; unerkundete zeigen nur den Rohstoff, den eine Mine dort abbaut
    'gehalt', (
      select jsonb_agg(jsonb_build_object('q', a.q, 'r', b.r, 'voll', k.voll, 'g', coalesce((
        select jsonb_object_agg(roh, public._gehalt(p_user, a.q, b.r, roh))
        from jsonb_array_elements_text(public._regel('gehalt_rohstoffe')) as roh
        where k.voll or exists (select 1 from public.gebaeude g join public.gebaeude_typen t on t.id = g.typ
                                where g.user_id = p_user and g.q = a.q and g.r = b.r and t.erzeugt ? roh
                                  and t.braucht_vorkommen is null)), '{}')))
      from generate_series(-s.ringe, s.ringe) as a(q), generate_series(-s.ringe, s.ringe) as b(r)
      cross join lateral (select public._kachel_bekannt(p_user, a.q, b.r) as voll) k
      where (abs(a.q) + abs(b.r) + abs(a.q + b.r)) / 2 between 1 and s.ringe),
    'erkundung', jsonb_build_object(
      'bekannt_bis', public._regel('erkundung_bekannt_bis'),
      'stufe', public._forschung_stufe(p_user, 'K4'),
      'gleichzeitig', public._forschung_stufe(p_user, 'K4'),
      'warteplaetze', public._regel('erkundung_warteplaetze'),
      'kosten', public._regel('erkundung_kosten'), 'punkte', public._regel('erkundung_punkte'),
      'kosten_faktor', public._regel('erkundung_kosten_faktor'), 'bedarf', public._regel('erkundung_bedarf'),
      'auftraege', coalesce((select jsonb_agg(jsonb_build_object('id', e.id, 'q', e.q, 'r', e.r,
          'start', e.start, 'ende', e.ende, 'dauer', public._erkundung_dauer(p_user, e.q, e.r))
          order by (e.start is null), e.ende, e.id)
        from public.erkundungen e where e.user_id = p_user), '[]')),
    'forschung', public._forschung_stand(public._forschungsort(public._spieler(p_user))),
    'gebaeude', coalesce((
      select jsonb_agg(jsonb_build_object(
        'id', g.id, 'typ', g.typ, 'name', t.name, 'q', g.q, 'r', g.r, 'stufe', g.stufe,
        'prioritaet', g.prioritaet, 'leistung', g.leistung,
        'werte', case when g.stufe > 0 then public._werte(g.typ, g.stufe) end,
        'naechste', case when n.stufe <= t.hoechststufe then jsonb_build_object(
          'stufe', n.stufe, 'kosten', public._kosten(g.typ, n.stufe),
          'bauzeit', public._bauzeit(n.stufe), 'werte', public._werte(g.typ, n.stufe)) end,
        'abriss', case when g.typ <> 'arche' and g.stufe >= 1 then (
          select jsonb_object_agg(key, round(value::numeric * (public._regel('abriss_erstattung'))::text::numeric))
          from jsonb_each_text(public._kosten(g.typ, g.stufe))) end,
        'umzug', case when g.typ <> 'arche' and g.stufe >= 1 then (
          select jsonb_object_agg(key, round(value::numeric * (public._regel('umzug_kosten'))::text::numeric))
          from jsonb_each_text(public._kosten(g.typ, g.stufe))) end,
        'braucht_vorkommen', t.braucht_vorkommen
      ) order by g.id)
      from public.gebaeude g
      join public.gebaeude_typen t on t.id = g.typ
      cross join lateral (select public._naechste_stufe(g.id) as stufe) n
      where g.user_id = p_user), '[]'),
    'auftraege', coalesce((
      select jsonb_agg(jsonb_build_object(
        'id', b.id, 'gebaeude_id', b.gebaeude_id, 'name', t.name, 'q', g.q, 'r', g.r,
        'ziel_stufe', b.ziel_stufe, 'kosten', b.kosten, 'bau_start', b.bau_start, 'bau_ende', b.bau_ende,
        'bauzeit', public._bauzeit(b.ziel_stufe),
        'abbrechbar', b.ziel_stufe = (select max(b2.ziel_stufe) from public.bauauftraege b2 where b2.gebaeude_id = b.gebaeude_id)
      ) order by (b.bau_ende is null), b.bau_ende, b.id)
      from public.bauauftraege b
      join public.gebaeude g on g.id = b.gebaeude_id
      join public.gebaeude_typen t on t.id = g.typ
      where b.user_id = p_user), '[]'),
    'vorkommen', coalesce((
      select jsonb_agg(jsonb_build_object('q', v.q, 'r', v.r, 'rohstoff', v.rohstoff))
      from public.vorkommen v where v.user_id = p_user
        and (public._kachel_bekannt(p_user, v.q, v.r) or exists (select 1 from public.gebaeude g
             join public.gebaeude_typen t on t.id = g.typ
             where g.user_id = p_user and g.q = v.q and g.r = v.r and t.braucht_vorkommen = v.rohstoff))), '[]'),
    'bauliste', (
      select jsonb_agg(jsonb_build_object(
        'typ', t.id, 'name', t.name, 'kosten', public._kosten(t.id, 1),
        'bauzeit', public._bauzeit(1), 'werte', public._werte(t.id, 1),
        'frei', public._freigeschaltet(p_user, t.id),
        'freischaltung', case when t.freischaltung is not null then jsonb_build_object(
          'name', (select t2.name from public.gebaeude_typen t2 where t2.id = t.freischaltung->>'typ'),
          'stufe', t.freischaltung->'stufe') end,
        'forschung', case when t.forschung is not null then jsonb_build_object(
          'id', t.forschung, 'name', (select f.name from public.forschung_typen f where f.id = t.forschung),
          'fertig', public._forschung_stufe(p_user, t.forschung) >= 1) end,
        'einmalig_gebaut', t.einmalig and exists (select 1 from public.gebaeude g2
          where g2.user_id = any(public._siedlungen(public._spieler(p_user))) and g2.typ = t.id),
        'braucht_vorkommen', t.braucht_vorkommen) order by t.reihenfolge)
      from public.gebaeude_typen t where t.baubar))
  from public.spielstaende s where s.user_id = p_user
$$;

create or replace function public.spiel_kontinent() returns jsonb
language plpgsql security definer set search_path = '' as $$
declare u uuid := auth.uid();  /* Spieler: der Kontinent gehört ihm */ s text; rad int := (public._kontinent_regel('radius'))::text::int;
begin
  perform public._alle_aktualisieren(u);
  insert into public.orte (user_id) values (u) on conflict (user_id) do nothing;
  s := public._kontinent_seed(u);
  return jsonb_build_object(
    'radius', rad,
    'felder', (select jsonb_agg(jsonb_build_object('x', a.x, 'y', b.y, 'bekannt', k.bekannt,
                 'gelaende', case when k.bekannt then public._kontinent_gelaende(s, a.x, b.y) end,
                 'siedlung', (select coalesce((select si.name from public.siedlungen si where si.id = o), 'Hauptsiedlung')
                   from unnest(public._siedlungen(u)) o where public._ort_lage(o) = array[a.x, b.y] limit 1),
                 'ort', (select o from unnest(public._siedlungen(u)) o where public._ort_lage(o) = array[a.x, b.y] limit 1),
                 'platz', k.bekannt and public._gruenden_sperre(u, a.x, b.y) is null,
                 -- erreichbar: im Nebel und grenzt an ein bekanntes Feld
                 'reise', case when not k.bekannt and exists (
                     select 1 from (values (1,0),(-1,0),(0,1),(0,-1),(1,-1),(-1,1)) d(dx, dy)
                     where public._kontinent_bekannt(u, a.x + d.dx, b.y + d.dy)) then public._reise(a.x, b.y) end)
                 order by a.x, b.y)
               from generate_series(-rad, rad) a(x), generate_series(-rad, rad) b(y)
               cross join lateral (select public._kontinent_bekannt(u, a.x, b.y) as bekannt) k
               where public._feld_abstand(a.x, b.y) <= rad));
end $$;

create or replace function public.spiel_laden() returns jsonb
language plpgsql security definer set search_path = '' as $$
begin
  perform public._alle_aktualisieren(public._spieler(public._ort()));
  return public._stand(public._ort());
end $$;

create or replace function public.spiel_zeitfaktor(p_faktor int) returns jsonb
language plpgsql security definer set search_path = '' as $$
begin
  -- Alle Siedlungen laufen mit demselben Zeitfaktor
  perform public._alle_aktualisieren(public._spieler(public._ort()));
  update public.spielstaende set zeitfaktor = p_faktor where user_id = any(public._siedlungen(public._spieler(public._ort())));
  return public._stand(public._ort());
end $$;

revoke execute on function public._ort_lage(uuid), public._k1_ringe(uuid), public._kacheln_bei(int),
  public._ringe_geplant(uuid), public._kacheln_genutzt(uuid), public._ring_pruefen(uuid, int),
  public._siedlungsplatz(text, int, int), public._gruenden_sperre(uuid, int, int), public._kapsel_kosten(uuid),
  public._kapseln_abschliessen(uuid, double precision, double precision), public._alle_aktualisieren(uuid)
  from public, anon, authenticated;
grant execute on function public.spiel_kapsel_bauen(), public.spiel_kapsel_senden(int, int),
  public.spiel_siedlung_waehlen(uuid) to authenticated;

-- Bestehende Spielstände: Landvermessung über Stufe 2 kürzen (unbebaute Zusatzringe fallen weg, bebaute bleiben)
do $$
declare a record; s record; neu int;
begin
  for a in select * from public.forschungsauftraege where forschung = 'K1' and ziel_stufe > 2 loop
    perform public._gutschreiben(a.user_id, a.kosten);
    update public.spielstaende set forschungspunkte = forschungspunkte + a.punkte where user_id = a.user_id;
    delete from public.forschungsauftraege where id = a.id;
  end loop;
  update public.forschungen set stufe = 2 where forschung = 'K1' and stufe > 2;
  for s in select * from public.spielstaende loop
    neu := greatest(
      coalesce((select max(stufe) from public.gebaeude where user_id = s.user_id and typ = 'arche'), 1) + 2 + public._k1_ringe(s.user_id),
      coalesce((select max(public._feld_abstand(g.q, g.r)) from public.gebaeude g where g.user_id = s.user_id), 0));
    if neu < s.ringe then
      for a in select * from public.erkundungen where user_id = s.user_id and public._feld_abstand(q, r) > neu loop
        perform public._gutschreiben(a.user_id, a.kosten);
        update public.spielstaende set forschungspunkte = forschungspunkte + a.punkte where user_id = a.user_id;
        delete from public.erkundungen where id = a.id;
      end loop;
      delete from public.vorkommen where user_id = s.user_id and public._feld_abstand(q, r) > neu;
      update public.spielstaende set ringe = neu where user_id = s.user_id;
    end if;
  end loop;
end $$;
