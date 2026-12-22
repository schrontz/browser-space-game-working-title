-- Kontinent: unregelmäßige Form aus dem Seed statt Wabe (Wunsch von Lutz, 22.12.2026, nach dem ersten Test).
-- - Jeder Kontinent hat eine eigene, meist langgestreckte Form mit unregelmäßiger Küste. Alles aus dem Seed.
-- - ❓ Etwa 75 Felder (bisher 61), gestreckt 1,5- bis 2,5-mal so lang wie breit, in beliebiger Richtung.
-- - Die Hauptsiedlung und ihre Nachbarfelder gehören immer dazu, die Form hängt immer zusammen.
-- - Neue Berechnung = generator_version 2. Version 1 (Wabe mit Radius 4) bleibt im Code.
--   Die bestehenden Test-Spielstände bekommen die neue Form (Wunsch von Lutz). Damit nichts verloren geht, gehören
--   erkundete Felder, Siedlungen und Ziele von Trupps und Kapseln unterwegs immer zum Kontinent, auch außerhalb der Form.

-- Regeln: kopiert aus der jüngsten Fassung, ergänzt um die Form
create or replace function public._kontinent_regel(p_name text) returns jsonb
language sql immutable set search_path = '' as $$
  select case p_name
    when 'radius' then '4'::jsonb          -- 4 Ringe um die Hauptsiedlung = 61 Felder
    -- Form (generator_version 2)
    when 'form_radius' then '8'::jsonb               -- größter Abstand von der Mitte
    when 'form_felder' then '75'::jsonb              -- ❓ ungefähre Zahl der Felder
    when 'form_streckung_min' then '1.5'::jsonb      -- ❓ Länge zu Breite
    when 'form_streckung_max' then '2.5'::jsonb
    when 'form_kueste' then '1.6'::jsonb             -- wie zerklüftet die Küste ist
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
    -- Transporte
    when 'transport_ladung' then '1000'::jsonb        -- Stufe 1, +32 % je Stufe
    when 'transport_fahrt_feld' then '1800'::jsonb    -- 30 Minuten pro Feld
    when 'transport_arbeiter' then '10'::jsonb        -- unterwegs gebunden (Lutz)
    when 'transport_energie' then '20'::jsonb         -- ❓ unterwegs gebunden
    -- Schwerpunkte
    when 'schwerpunkte' then '{
      "Bergbau": ["ferritmine","quarzitbohrer","steinbruch","kohlemine","gasfoerderung","oelbohrturm","seltene_erden_mine"],
      "Industrie": ["stahlwerk","betonmischwerk","glashuette","kunststoffwerk","siliziumschmelze"],
      "Landwirtschaft": ["treibhaus","wasserpumpe"]}'::jsonb   -- ❓ Zuordnung der Gebäude
    when 'schwerpunkt_bonus' then '0.2'::jsonb
    when 'schwerpunkt_ringe_max' then '5'::jsonb
    when 'schwerpunkt_wechsel_kosten' then '{"Ferrit":5000,"Stahl":500}'::jsonb
    when 'schwerpunkt_wechsel_zeit' then '43200'::jsonb   -- 12 Stunden ohne Bonus
    -- Reiche Lagen
    when 'lage_anteil' then '0.2'::jsonb               -- ❓ etwa jedes fünfte Feld
    when 'lage_rohstoffe' then '["Öl","Gas","Seltene Erden"]'::jsonb
    when 'lage_bonus' then '0.5'::jsonb                -- ❓ +50 % Förderung dieses Rohstoffs
    when 'siedlungsplatz_anteil' then '0.5'::jsonb    -- ❓ etwa jedes zweite Feld mit Ebene, Wald oder Hügel
  end
$$;

-- Felder des Kontinents (als 'x,y') aus Seed und Version
create or replace function public._kontinent_form(p_seed text, p_version int) returns text[]
language plpgsql immutable set search_path = '' as $$
declare
  rad int; win float8; str float8; s float8; a float8; b float8; x int; y int;
  px float8; py float8; u float8; v float8; m float8; rausch float8;
  drin text[] := '{}'; ergebnis text[]; rand text[]; neu text[];
begin
  if coalesce(p_version, 1) < 2 then
    rad := (public._kontinent_regel('radius'))::text::int;
    return array(select a2.x || ',' || b2.y from generate_series(-rad, rad) a2(x), generate_series(-rad, rad) b2(y)
                 where public._feld_abstand(a2.x, b2.y) <= rad);
  end if;
  rad := (public._kontinent_regel('form_radius'))::text::int;
  win := pi() * public._zufall(p_seed, 'form_winkel', 0, 0);
  str := (public._kontinent_regel('form_streckung_min'))::text::float8 + public._zufall(p_seed, 'form_streckung', 0, 0)
         * ((public._kontinent_regel('form_streckung_max'))::text::float8 - (public._kontinent_regel('form_streckung_min'))::text::float8);
  -- Ellipse mit der Fläche von etwa form_felder Feldern (ein Feld = 3·√3/2 Flächeneinheiten)
  s := sqrt((public._kontinent_regel('form_felder'))::text::float8 * 3 * sqrt(3) / 2 / pi());
  a := s * sqrt(str); b := s / sqrt(str);
  for x in -rad..rad loop
    for y in -rad..rad loop
      continue when public._feld_abstand(x, y) > rad;
      px := sqrt(3) * (x + y / 2.0); py := 1.5 * y;
      u := px * cos(win) + py * sin(win); v := -px * sin(win) + py * cos(win);
      m := sqrt((u / a) ^ 2 + (v / b) ^ 2);
      -- Küste: geglätteter Zufall (eigenes Feld doppelt, sechs Nachbarn einfach), um 0,5
      select (2 * public._zufall(p_seed, 'form', x, y) + sum(public._zufall(p_seed, 'form', x + d.dx, y + d.dy))) / 8
        into rausch from (values (1,0),(-1,0),(0,1),(0,-1),(1,-1),(-1,1)) d(dx, dy);
      if public._feld_abstand(x, y) <= 1 or m + (public._kontinent_regel('form_kueste'))::text::float8 * (rausch - 0.5) <= 1 then
        drin := drin || (x || ',' || y);
      end if;
    end loop;
  end loop;
  -- Nur was mit der Mitte zusammenhängt (keine Inseln)
  ergebnis := array['0,0']; rand := ergebnis;
  loop
    neu := array(select distinct (split_part(r, ',', 1)::int + d.dx) || ',' || (split_part(r, ',', 2)::int + d.dy)
                 from unnest(rand) r, (values (1,0),(-1,0),(0,1),(0,-1),(1,-1),(-1,1)) d(dx, dy));
    neu := array(select n from unnest(neu) n where n = any(drin) and not n = any(ergebnis));
    exit when cardinality(neu) = 0;
    ergebnis := ergebnis || neu; rand := neu;
  end loop;
  return ergebnis;
end $$;

-- Felder des Kontinents eines Spielers: Form plus alles, was der Spieler dort schon hat
create or replace function public._kontinent_felder(p_spieler uuid) returns text[]
language sql stable set search_path = '' as $$
  select array(select distinct k from (
    select unnest(public._kontinent_form(public._kontinent_seed(p_spieler),
      (select o.generator_version from public.orte o where o.user_id = public._spieler(p_spieler)))) k
    union all select e.x || ',' || e.y from public.kontinent_erkundet e where e.user_id = public._spieler(p_spieler)
    union all select s.x || ',' || s.y from public.siedlungen s where s.user_id = public._spieler(p_spieler)
    union all select k.x || ',' || k.y from public.kapseln k where k.user_id = public._spieler(p_spieler) and k.x is not null
    union all select x.x || ',' || x.y from public.expeditionen x where x.user_id = public._spieler(p_spieler) and not x.abgeschlossen) z)
$$;

create or replace function public._reise(p_x int, p_y int) returns jsonb
language sql immutable set search_path = '' as $$
  select jsonb_build_object(
    'entfernung', d,
    'dauer', d * (public._kontinent_regel('reise_dauer_feld'))::text::float8,
    'kosten', (select jsonb_object_agg(key, value::numeric * d) from jsonb_each_text(public._kontinent_regel('reise_versorgung_feld'))),
    'arbeiter', public._kontinent_regel('reise_arbeiter'),
    'spaet', public._kontinent_regel('risiko_spaet'),
    'verlust', round((nah + (weit - nah) * (d - 1) / greatest(1, rad - 1))::numeric, 4))
  from (select public._feld_abstand(p_x, p_y) as d,
               (public._kontinent_regel('risiko_verlust_nah'))::text::float8 as nah,
               (public._kontinent_regel('risiko_verlust_weit'))::text::float8 as weit,
               (public._kontinent_regel('form_radius'))::text::int as rad) w
$$;

create or replace function public.spiel_expedition(p_x int, p_y int) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare u uuid := public._expeditionsort(public._spieler(public._ort())); st record; rs jsonb := public._reise(p_x, p_y); tid bigint; z float8; erg text;
  frei float8;
begin
  perform public._aktualisieren(u);
  select * into st from public.spielstaende where user_id = u for update;
  if not ((p_x || ',' || p_y) = any(public._kontinent_felder(u))) then raise exception 'Dieses Feld gibt es nicht.'; end if;
  if public._kontinent_bekannt(u, p_x, p_y) then raise exception 'Dieses Feld ist schon erkundet.'; end if;
  if not exists (select 1 from (values (1,0),(-1,0),(0,1),(0,-1),(1,-1),(-1,1)) d(dx, dy)
                 where public._kontinent_bekannt(u, p_x + d.dx, p_y + d.dy)) then
    raise exception 'Trupps erreichen nur Felder, die an erkundetes Gebiet grenzen.';
  end if;
  if exists (select 1 from public.expeditionen where user_id = public._spieler(u) and x = p_x and y = p_y and not abgeschlossen) then
    raise exception 'Zu diesem Feld ist schon ein Trupp unterwegs.';
  end if;
  select t.id into tid from public.trupps t where t.user_id = public._spieler(u) and t.fertig <= st.spielzeit + 1e-9
    and not exists (select 1 from public.expeditionen e where e.trupp_id = t.id and not e.abgeschlossen)
    order by t.id limit 1;
  if tid is null then raise exception 'Kein Trupp bereit.'; end if;
  -- ❓ Der Trupp startet nur, wenn genug Arbeitskräfte frei sind
  frei := (public._bilanz(u, st.vorrat)->'frei'->>'arbeiter')::float8;
  if frei + 1e-9 < (rs->>'arbeiter')::float8 then
    raise exception 'Zu wenig freie Arbeitskräfte (% nötig, % frei).', rs->>'arbeiter', floor(frei);
  end if;
  perform public._bezahlen(u, rs->'kosten');
  -- Ergebnis auswürfeln (kein Teil der Welt, darum kein Seed)
  z := random();
  erg := case when z < (rs->>'verlust')::float8 then 'verloren'
              when z < (rs->>'verlust')::float8 + (rs->>'spaet')::float8 then 'spaet' else 'gut' end;
  insert into public.expeditionen (user_id, trupp_id, x, y, start, ende, ergebnis, kosten)
    values (public._spieler(u), tid, p_x, p_y, st.spielzeit,
            st.spielzeit + (rs->>'dauer')::float8
              * case when erg = 'spaet' then (public._kontinent_regel('spaet_faktor'))::text::float8 else 1 end,
            erg, rs->'kosten');
  perform public._aktualisieren(public._ort());
  return public._stand(public._ort());
end $$;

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
      where ((k.x + d.dx) || ',' || (k.y + d.dy)) = any(public._kontinent_felder(sp))
      on conflict do nothing;
    delete from public.kapseln where id = k.id;
  end loop;
end $$;

create or replace function public.spiel_kontinent() returns jsonb
language plpgsql security definer set search_path = '' as $$
declare u uuid := auth.uid();  /* Spieler: der Kontinent gehört ihm */ s text; rad int := (public._kontinent_regel('form_radius'))::text::int; fe text[];
begin
  perform public._alle_aktualisieren(u);
  insert into public.orte (user_id) values (u) on conflict (user_id) do nothing;
  s := public._kontinent_seed(u);
  fe := public._kontinent_felder(u);
  return jsonb_build_object(
    'radius', rad,
    'felder', (select jsonb_agg(jsonb_build_object('x', a.x, 'y', b.y, 'bekannt', k.bekannt,
                 'gelaende', case when k.bekannt then public._kontinent_gelaende(s, a.x, b.y) end,
                 'siedlung', (select coalesce((select si.name from public.siedlungen si where si.id = o), 'Hauptsiedlung')
                   from unnest(public._siedlungen(u)) o where public._ort_lage(o) = array[a.x, b.y] limit 1),
                 'ort', (select o from unnest(public._siedlungen(u)) o where public._ort_lage(o) = array[a.x, b.y] limit 1),
                 'platz', k.bekannt and public._gruenden_sperre(u, a.x, b.y) is null,
                 'reich', case when k.bekannt then public._kontinent_lage(s, a.x, b.y) end,
                 -- erreichbar: im Nebel und grenzt an ein bekanntes Feld
                 'reise', case when not k.bekannt and exists (
                     select 1 from (values (1,0),(-1,0),(0,1),(0,-1),(1,-1),(-1,1)) d(dx, dy)
                     where public._kontinent_bekannt(u, a.x + d.dx, b.y + d.dy)) then public._reise(a.x, b.y) end)
                 order by a.x, b.y)
               from generate_series(-rad, rad) a(x), generate_series(-rad, rad) b(y)
               cross join lateral (select public._kontinent_bekannt(u, a.x, b.y) as bekannt) k
               where (a.x || ',' || b.y) = any(fe)));
end $$;

-- Neue Orte rechnen mit Version 2; die bestehenden Test-Spielstände bekommen sie auch (Wunsch von Lutz)
alter table public.orte alter column generator_version set default 2;
update public.orte set generator_version = 2 where generator_version < 2;

revoke execute on function public._kontinent_form(text, int), public._kontinent_felder(uuid) from public, anon, authenticated;
