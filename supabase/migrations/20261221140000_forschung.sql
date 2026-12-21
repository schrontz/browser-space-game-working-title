-- Forschung (Lutz, 21.12.2026), nach docs/forschung.md (PR #47).
-- Eigene Migration, damit man sie als Ganzes zurücknehmen kann.
-- Labore je Fachgebiet erzeugen Forschungspunkte für einen gemeinsamen Topf. Jede Forschung kostet Punkte
-- und Rohstoffe. Ein Auftrag pro Labor gleichzeitig, gemeinsame Warteliste = Anzahl Labore + 1.
-- Forschung ergänzt die Freischaltung über Gebäudestufen. Regeln siehe docs/testversion.md.

-- ---------------------------------------------------------------------------
-- Tabellen
-- ---------------------------------------------------------------------------
alter table public.gebaeude_typen
  add column forschung text,                         -- braucht zusätzlich diese Forschung
  add column einmalig boolean not null default false; -- nur einmal pro Spieler (Labore)

alter table public.spielstaende add column forschungspunkte double precision not null default 0;

create table public.forschung_typen (
  id               text primary key,
  name             text not null,
  labor            text not null references public.gebaeude_typen (id),
  reihenfolge      int not null,
  baumstufe        int,                    -- 1–4 (Kosten und Dauer), null bei Forschungen mit Stufen
  hoechststufe     int not null default 1, -- > 1 = Forschung mit Stufen
  voraussetzungen  text[] not null default '{}',
  beschreibung     text not null,
  wirkung_aktiv    boolean not null default true  -- false = Wirkung kommt erst später ins Spiel
);

create table public.forschungen (
  user_id   uuid not null references auth.users (id) on delete cascade,
  forschung text not null references public.forschung_typen (id),
  stufe     int not null,
  primary key (user_id, forschung)
);

create table public.forschungsauftraege (
  id          bigint generated always as identity primary key,
  user_id     uuid not null references auth.users (id) on delete cascade,
  forschung   text not null references public.forschung_typen (id),
  ziel_stufe  int not null,
  labor       text not null,
  kosten      jsonb not null,             -- Rohstoffe
  punkte      double precision not null,  -- Forschungspunkte
  start       double precision,           -- Spielzeit; null = wartet
  ende        double precision
);
create index forschungsauftraege_user_idx on public.forschungsauftraege (user_id);

alter table public.forschung_typen     enable row level security;
alter table public.forschungen         enable row level security;
alter table public.forschungsauftraege enable row level security;
create policy "Forschungstypen lesen" on public.forschung_typen for select to authenticated using (true);
create policy "Eigene Forschungen lesen" on public.forschungen
  for select to authenticated using ((select auth.uid()) = user_id);
create policy "Eigene Forschungsaufträge lesen" on public.forschungsauftraege
  for select to authenticated using ((select auth.uid()) = user_id);

-- ---------------------------------------------------------------------------
-- Labore (Kosten Stufe 1: 400 Ferrit, 200 Quarzit, 100 Gestein; Energie und Arbeiter: Annahme)
-- ---------------------------------------------------------------------------
insert into public.gebaeude_typen
  (id, name, reihenfolge, baubar, kosten, erzeugt, verbraucht, energie, arbeiter, bewohner, lagerplatz, gasplatz, freischaltung, einmalig) values
  ('wirtschaftslabor', 'Wirtschaftslabor', 23, true, '{"Ferrit":400,"Quarzit":200,"Gestein":100}', '{}', '{}', -30, 4, 0, 0, 0, '{"typ":"arche","stufe":3}', true),
  ('kolonielabor',     'Kolonielabor',     24, true, '{"Ferrit":400,"Quarzit":200,"Gestein":100}', '{}', '{}', -30, 4, 0, 0, 0, '{"typ":"arche","stufe":3}', true),
  ('energielabor',     'Energielabor',     25, true, '{"Ferrit":400,"Quarzit":200,"Gestein":100}', '{}', '{}', -30, 4, 0, 0, 0, '{"typ":"arche","stufe":4}', true),
  ('umweltlabor',      'Umweltlabor',      26, true, '{"Ferrit":400,"Quarzit":200,"Gestein":100}', '{}', '{}', -30, 4, 0, 0, 0, '{"typ":"arche","stufe":4}', true);

-- Skilltree. Baumstufe bestimmt Kosten und Dauer; Forschungen mit Stufen haben eigene Kosten.
insert into public.forschung_typen (id, name, labor, reihenfolge, baumstufe, hoechststufe, voraussetzungen, beschreibung, wirkung_aktiv) values
  ('W1', 'Effizienter Bergbau', 'wirtschaftslabor',  1, null, 10, '{}',        '+5 % Förderung der Grundrohstoffe je Stufe', true),
  ('W2', 'Metallurgie',         'wirtschaftslabor',  2, 1, 1, '{}',            'Schaltet das Stahlwerk frei', true),
  ('W3', 'Baustoffe',           'wirtschaftslabor',  3, 1, 1, '{}',            'Schaltet Betonmischwerk und Glashütte frei', true),
  ('W7', 'Gastechnik',          'wirtschaftslabor',  4, 1, 1, '{}',            'Schaltet Gasförderung, Gastank und Gaskraftwerk frei', true),
  ('W4', 'Tiefbohrung',         'wirtschaftslabor',  5, 2, 1, '{W2}',          'Schaltet Ölbohrturm und Seltene-Erden-Mine frei', true),
  ('W5', 'Chemie',              'wirtschaftslabor',  6, 2, 1, '{W4}',          'Schaltet Kunststoffwerk und Siliziumschmelze frei', true),
  ('W6', 'Legierungen',         'wirtschaftslabor',  7, 3, 1, '{W5}',          'Legierungsschmiede', false),
  ('E2', 'Netzeffizienz',       'energielabor',      1, null, 10, '{}',        '−5 % Energieverbrauch je Stufe', true),
  ('E3', 'Photovoltaik',        'energielabor',      2, 3, 1, '{W5}',          'Schaltet die Solaranlage frei', true),
  ('E4', 'Erdwärme',            'energielabor',      3, 2, 1, '{W7}',          'Schaltet das Geothermiekraftwerk frei', true),
  ('E5', 'Plasmatechnik',       'energielabor',      4, 3, 1, '{E3}',          'Plasmawandler', false),
  ('E6', 'Fusion',              'energielabor',      5, 4, 1, '{E5}',          'Deuteriumförderung und Fusionskraftwerk', false),
  ('U1', 'Nachhaltigkeit',      'umweltlabor',       1, null, 10, '{}',        '−5 % Verschmutzung je Stufe', false),
  ('U2', 'Wasseraufbereitung',  'umweltlabor',       2, 1, 1, '{}',            'Aufbereitungsanlage', false),
  ('U3', 'Filtertechnik',       'umweltlabor',       3, 2, 1, '{U2}',          'Filter für Kraftwerke und Industrie', false),
  ('U4', 'Renaturierung',       'umweltlabor',       4, 3, 1, '{U3}',          'Verschmutzte Kacheln heilen langsam', false),
  ('U5', 'Kreislaufwirtschaft', 'umweltlabor',       5, 3, 1, '{U4,W5}',       'Weniger Rohstoffverbrauch der Industrie', false),
  ('K1', 'Landvermessung',      'kolonielabor',      1, null, 10, '{}',        '+1 Kachelring je Stufe, zusätzlich zur Arche', true),
  ('K2', 'Wohnkomfort',         'kolonielabor',      2, null, 10, '{}',        '+5 % Bewohner pro Wohngebäude je Stufe', true),
  ('K3', 'Agrartechnik',        'kolonielabor',      3, null, 10, '{}',        'Treibhaus: +5 % Nahrung und −5 % Wasserverbrauch je Stufe', true),
  ('K4', 'Erkundung',           'kolonielabor',      4, 1, 1, '{}',            'Rohstofffelder entdecken', false),
  ('K5', 'Siedlerkapsel',       'kolonielabor',      5, 2, 1, '{K1}',          'Zweite Siedlung auf dem Kontinent', false),
  ('K6', 'Atemluft',            'kolonielabor',      6, 3, 1, '{K5,U2}',       'Sauerstoffanlage', false);

-- Diese Gebäude brauchen zusätzlich zur Gebäudestufe eine Forschung
update public.gebaeude_typen set forschung = 'W2' where id = 'stahlwerk';
update public.gebaeude_typen set forschung = 'W3' where id in ('betonmischwerk', 'glashuette');
update public.gebaeude_typen set forschung = 'W7' where id in ('gasfoerderung', 'gastank', 'gaskraftwerk');
update public.gebaeude_typen set forschung = 'W4' where id in ('oelbohrturm', 'seltene_erden_mine');
update public.gebaeude_typen set forschung = 'W5' where id in ('kunststoffwerk', 'siliziumschmelze');
update public.gebaeude_typen set forschung = 'E3' where id = 'solaranlage';
update public.gebaeude_typen set forschung = 'E4' where id = 'geothermie';

-- ---------------------------------------------------------------------------
-- Rechenregeln der Forschung
-- ---------------------------------------------------------------------------
-- Erreichte Stufe einer Forschung (0 = noch nicht erforscht)
create function public._forschung_stufe(p_user uuid, p_forschung text) returns int
language sql stable set search_path = '' as $$
  select coalesce((select stufe from public.forschungen where user_id = p_user and forschung = p_forschung), 0)
$$;

-- Nächste Stufe, wenn man jetzt einreiht (bereits eingereihte mitgezählt)
create function public._forschung_naechste(p_user uuid, p_forschung text) returns int
language sql stable set search_path = '' as $$
  select greatest(public._forschung_stufe(p_user, p_forschung),
    coalesce((select max(ziel_stufe) from public.forschungsauftraege where user_id = p_user and forschung = p_forschung), 0)) + 1
$$;

-- Stufe des Labors (0 = keins)
create function public._labor_stufe(p_user uuid, p_labor text) returns int
language sql stable set search_path = '' as $$
  select coalesce((select max(stufe) from public.gebaeude where user_id = p_user and typ = p_labor), 0)
$$;

-- Punkte, Rohstoffe und Dauer (Labor Stufe 1, Spielsekunden) einer Forschung auf Stufe n
create function public._forschung_kosten(p_forschung text, n int) returns jsonb
language sql stable set search_path = '' as $$
  select case when f.baumstufe is null then
    -- Forschung mit Stufen: Start 50 Punkte, 20 Minuten, 150 Ferrit + 100 Quarzit; ×1,5 je Stufe
    jsonb_build_object(
      'punkte', round(50 * power(1.5, n - 1)),
      'dauer', 1200 * power(1.5, n - 1),
      'kosten', jsonb_build_object('Ferrit', round(150 * power(1.5, n - 1)), 'Quarzit', round(100 * power(1.5, n - 1))))
  else (public._regel('forschung_baumstufen'))->(f.baumstufe - 1) end
  from public.forschung_typen f where f.id = p_forschung
$$;

-- Dauer mit Laborstufe: jede Stufe 10 % schneller
create function public._forschung_dauer(p_user uuid, p_forschung text, n int) returns double precision
language sql stable set search_path = '' as $$
  select ((public._forschung_kosten(f.id, n))->>'dauer')::float8
         * power(0.9, greatest(public._labor_stufe(p_user, f.labor), 1) - 1)
  from public.forschung_typen f where f.id = p_forschung
$$;

-- Warum kann man diese Forschung gerade nicht einreihen? null = geht (Punkte und Rohstoffe nicht geprüft)
create function public._forschung_sperre(p_user uuid, p_forschung text) returns text
language sql stable set search_path = '' as $$
  select case
    when public._forschung_stufe(p_user, f.id) >= f.hoechststufe then 'Höchststufe erreicht.'
    when public._forschung_naechste(p_user, f.id) > f.hoechststufe then 'Ist schon in der Warteliste.'
    when public._labor_stufe(p_user, f.labor) < 1 then 'Braucht ein ' || l.name || '.'
    when exists (select 1 from unnest(f.voraussetzungen) v where public._forschung_stufe(p_user, v) < 1) then
      'Erst erforschen: ' || (select string_agg(t.name, ', ') from unnest(f.voraussetzungen) v
                              join public.forschung_typen t on t.id = v where public._forschung_stufe(p_user, v) < 1) || '.'
  end
  from public.forschung_typen f join public.gebaeude_typen l on l.id = f.labor where f.id = p_forschung
$$;

-- Höchster Punktevorrat: 300 je Labor, ×1,5 je Stufe. Nie kleiner als die teuerste Forschung, die man starten könnte.
create function public._forschung_vorrat_max(p_user uuid) returns double precision
language sql stable set search_path = '' as $$
  select greatest(
    coalesce((select sum(300 * power(1.5, g.stufe - 1)) from public.gebaeude g
              where g.user_id = p_user and g.stufe >= 1 and g.typ in (select distinct labor from public.forschung_typen)), 0),
    coalesce((select max(((public._forschung_kosten(f.id, public._forschung_naechste(p_user, f.id)))->>'punkte')::float8)
              from public.forschung_typen f where public._forschung_sperre(p_user, f.id) is null), 0))
$$;

-- Wartende Forschungen starten: ein Auftrag pro Labor gleichzeitig
create function public._forschung_starten(p_user uuid, p_zeit double precision) returns void
language plpgsql set search_path = '' as $$
declare l text; a record;
begin
  for l in select distinct g.typ from public.gebaeude g
           where g.user_id = p_user and g.stufe >= 1 and g.typ in (select distinct labor from public.forschung_typen) loop
    continue when exists (select 1 from public.forschungsauftraege where user_id = p_user and labor = l and start is not null);
    select * into a from public.forschungsauftraege where user_id = p_user and labor = l and start is null order by id limit 1;
    continue when not found;
    update public.forschungsauftraege
      set start = p_zeit, ende = p_zeit + public._forschung_dauer(p_user, a.forschung, a.ziel_stufe)
      where id = a.id;
  end loop;
end $$;

-- Fertige Forschungen eintragen (Landvermessung: neuer Ring mit Vorkommen), dann nächste starten
create function public._forschung_abschliessen(p_user uuid, p_zeit double precision) returns void
language plpgsql set search_path = '' as $$
declare a record; alt int;
begin
  for a in select * from public.forschungsauftraege
           where user_id = p_user and ende is not null and ende <= p_zeit + 1e-9 order by ende, id loop
    insert into public.forschungen (user_id, forschung, stufe) values (p_user, a.forschung, a.ziel_stufe)
      on conflict (user_id, forschung) do update set stufe = greatest(public.forschungen.stufe, excluded.stufe);
    if a.forschung = 'K1' then
      select ringe into alt from public.spielstaende where user_id = p_user;
      update public.spielstaende set ringe = alt + 1 where user_id = p_user;
      perform public._vorkommen_verteilen(p_user, alt + 1, alt + 1, (public._regel('vorkommen_pro_ring'))::text::int);
    end if;
    delete from public.forschungsauftraege where id = a.id;
  end loop;
  perform public._forschung_starten(p_user, p_zeit);
end $$;

-- Freigeschaltet = Gebäudestufe erreicht UND Forschung erforscht (beides, wo gefordert)
create or replace function public._freigeschaltet(p_user uuid, p_typ text) returns boolean
language sql stable set search_path = '' as $$
  select (t.freischaltung is null or exists (
      select 1 from public.gebaeude g
      where g.user_id = p_user and g.typ = t.freischaltung->>'typ' and g.stufe >= (t.freischaltung->>'stufe')::int))
    and (t.forschung is null or public._forschung_stufe(p_user, t.forschung) >= 1)
  from public.gebaeude_typen t where t.id = p_typ
$$;

-- Arche-Ausbau: Ringe = Arche-Stufe + 2 + Landvermessung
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
      neu := a.ziel_stufe + 2 + public._forschung_stufe(p_user, 'K1');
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

-- ---------------------------------------------------------------------------
-- Bestehende Funktionen mit Forschung (Wirkungen, Punkte, Anzeige)
-- ---------------------------------------------------------------------------
create or replace function public._regel(p_name text) returns jsonb
language sql immutable set search_path = '' as $$
  select case p_name
    when 'rohstoffe'  then '["Ferrit","Gestein","Quarzit","Wasser","Kohle","Nahrung","Stahl","Beton","Glas","Gas","Öl","Seltene Erden","Plastik","Silizium"]'::jsonb
    when 'startvorrat' then '{"Ferrit":4400,"Gestein":2600,"Quarzit":1000,"Wasser":200,"Kohle":0,"Nahrung":200,"Stahl":0,"Beton":0,"Glas":0,"Gas":0,"Öl":0,"Seltene Erden":0,"Plastik":0,"Silizium":0}'::jsonb
    when 'vorkommen_rohstoffe' then '["Ferrit","Quarzit","Gestein","Kohle","Wasser","Gas","Öl","Seltene Erden"]'::jsonb
    when 'vorkommen_start' then '2'::jsonb        -- je Rohstoff in den ersten 3 Ringen
    when 'vorkommen_pro_ring' then '1'::jsonb     -- je Rohstoff in jedem neuen Ring
    when 'vorkommen_bonus' then '1.5'::jsonb      -- passendes Gebäude fördert +50 %
    when 'auftraege_gleichzeitig' then '2'::jsonb
    when 'auftraege_warteplaetze' then '5'::jsonb
    when 'abriss_erstattung' then '0.5'::jsonb
    when 'vorkommen_selten' then '["Öl","Seltene Erden"]'::jsonb   -- seltener: halb so viele Felder (mindestens 1)
    when 'tank_rohstoffe' then '["Gas","Öl"]'::jsonb                -- lagern im Tank statt im Lager
    when 'verbrauch_pro_bewohner' then '{"Nahrung":8,"Wasser":10}'::jsonb  -- pro Stunde
    when 'umzug_kosten' then '0.25'::jsonb
    when 'gehalt_rohstoffe' then '["Ferrit","Quarzit","Gestein","Kohle","Wasser"]'::jsonb
    -- Gehalt jeder Kachel: kaum/wenig/normal per Zufall (Anteil in %), reich = Vorkommen-Feld
    when 'gehalt_stufen' then '[{"name":"kaum","faktor":0.25,"anteil":20},{"name":"wenig","faktor":0.6,"anteil":30},{"name":"normal","faktor":1,"anteil":40},{"name":"reich","faktor":1.5}]'::jsonb
    -- Forschung: Kosten und Dauer (Labor Stufe 1) je Stufe im Baum
    when 'forschung_baumstufen' then '[
      {"punkte":100,"dauer":1800,"kosten":{"Ferrit":300,"Quarzit":200}},
      {"punkte":400,"dauer":7200,"kosten":{"Ferrit":1000,"Quarzit":600,"Stahl":200}},
      {"punkte":1500,"dauer":28800,"kosten":{"Ferrit":1000,"Quarzit":600,"Stahl":200,"Silizium":200,"Plastik":200}},
      {"punkte":5000,"dauer":86400,"kosten":{"Ferrit":1000,"Quarzit":600,"Stahl":200,"Silizium":200,"Plastik":200,"Seltene Erden":200}}]'::jsonb
    when 'forschung_bonus' then '0.05'::jsonb      -- je Stufe von W1, E2, K2, K3
  end
$$;

-- Wirkungen: W1 Förderung, E2 Energieverbrauch, K2 Bewohner, K3 Treibhaus. Labore erzeugen Forschungspunkte.
create or replace function public._bilanz(p_user uuid, p_vorrat jsonb) returns jsonb
language plpgsql stable set search_path = '' as $$
declare
  res text[] := array(select jsonb_array_elements_text(public._regel('rohstoffe')));
  gehalt_roh jsonb := public._regel('gehalt_rohstoffe');
  nr int := array_length(res, 1);
  g record; w jsonb;
  ids bigint[] := '{}'; en float8[] := '{}'; arb float8[] := '{}'; pri int[] := '{}';
  erz float8[] := '{}'; ver float8[] := '{}';
  nb int := 0; i int; k int; iter int; p int;
  bew float8 := 0; arb_sum float8 := 0; lager float8 := 0; gas float8 := 0; rest float8;
  arb_t float8[] := array[0,0,0]; wr_t float8[] := array[1,1,1];
  ed_t float8[]; er_t float8[];
  e_prod float8; e_bed float8; base float8; inpmin float8;
  prod float8[]; dem float8[]; inp float8[]; inp_neu float8[];
  bedarf jsonb := public._regel('verbrauch_pro_bewohner'); versorgung float8 := 1;
  effs jsonb := '{}'; raten jsonb := '{}'; erz_j jsonb := '{}'; ver_j jsonb := '{}';
  -- Forschung
  fb float8 := (public._regel('forschung_bonus'))::text::float8;
  f_berg float8 := 1 + fb * public._forschung_stufe(p_user, 'W1');
  f_netz float8 := greatest(0, 1 - fb * public._forschung_stufe(p_user, 'E2'));
  f_wohn float8 := 1 + fb * public._forschung_stufe(p_user, 'K2');
  f_agrar int := public._forschung_stufe(p_user, 'K3');
  grund_roh jsonb := public._regel('vorkommen_rohstoffe');
  labore text[] := array(select distinct labor from public.forschung_typen);
  pkt float8[] := '{}'; f_rate float8 := 0; mult float8;
begin
  for g in select g2.id, g2.typ, g2.stufe, g2.prioritaet, g2.q, g2.r, t.braucht_vorkommen
           from public.gebaeude g2
           join public.gebaeude_typen t on t.id = g2.typ
           where g2.user_id = p_user and g2.stufe >= 1 order by g2.id loop
    w := public._werte(g.typ, g.stufe);
    nb := nb + 1;
    ids := ids || g.id;
    pri := pri || g.prioritaet::int;
    en  := en  || case when (w->>'energie')::float8 < 0 then (w->>'energie')::float8 * f_netz else (w->>'energie')::float8 end;
    arb := arb || (w->>'arbeiter')::float8;
    bew := bew + (w->>'bewohner')::float8 * case when g.typ = 'wohngebaeude' then f_wohn else 1 end;
    pkt := pkt || case when g.typ = any(labore) then 10 * power(1.32, g.stufe - 1) else 0 end;
    arb_sum := arb_sum + (w->>'arbeiter')::float8;
    arb_t[g.prioritaet] := arb_t[g.prioritaet] + (w->>'arbeiter')::float8;
    lager := lager + (w->>'lagerplatz')::float8;
    gas := gas + (w->>'gasplatz')::float8;
    for k in 1..nr loop
      mult := 1;
      if grund_roh ? res[k] then mult := f_berg; end if;
      if g.typ = 'treibhaus' and res[k] = 'Nahrung' then mult := 1 + fb * f_agrar; end if;
      erz := erz || case when w->'erzeugt' ? res[k] then (w->'erzeugt'->>res[k])::float8 * mult
                    * case when gehalt_roh ? res[k] and g.braucht_vorkommen is null
                           then public._gehalt(p_user, g.q, g.r, res[k]) else 1 end
                    else 0 end;
      ver := ver || coalesce((w->'verbraucht'->>res[k])::float8, 0)
                    * case when g.typ = 'treibhaus' and res[k] = 'Wasser' then greatest(0, 1 - fb * f_agrar) else 1 end;
    end loop;
  end loop;

  inp := array_fill(1::float8, array[nr]);
  for iter in 1..10 loop
    -- Versorgung der Bewohner: Fehlt Nahrung oder Wasser, arbeiten entsprechend weniger
    versorgung := 1;
    for k in 1..nr loop
      if bedarf ? res[k] then versorgung := least(versorgung, inp[k]); end if;
    end loop;
    -- Arbeitskräfte nach Priorität verteilen
    wr_t := array[1,1,1]; rest := bew * versorgung;
    for p in 1..3 loop
      if arb_t[p] > 0 then
        wr_t[p] := least(1, rest / arb_t[p]);
        rest := greatest(0, rest - arb_t[p] * wr_t[p]);
      end if;
    end loop;
    -- Energie erzeugen
    e_prod := 0; e_bed := 0; ed_t := array[0,0,0];
    for i in 1..nb loop
      inpmin := 1;
      for k in 1..nr loop
        if ver[(i-1)*nr+k] > 0 then inpmin := least(inpmin, inp[k]); end if;
      end loop;
      base := case when arb[i] > 0 then wr_t[pri[i]] else 1 end;
      if en[i] > 0 then e_prod := e_prod + en[i] * base * inpmin;
      elsif en[i] < 0 then e_bed := e_bed - en[i]; ed_t[pri[i]] := ed_t[pri[i]] - en[i]; end if;
    end loop;
    -- Energie nach Priorität verteilen
    er_t := array[1,1,1]; rest := e_prod;
    for p in 1..3 loop
      if ed_t[p] > 0 then
        er_t[p] := least(1, rest / ed_t[p]);
        rest := greatest(0, rest - ed_t[p] * er_t[p]);
      end if;
    end loop;

    prod := array_fill(0::float8, array[nr]); dem := array_fill(0::float8, array[nr]);
    for i in 1..nb loop
      base := case when arb[i] > 0 then wr_t[pri[i]] else 1 end;
      if en[i] < 0 then base := least(base, er_t[pri[i]]); end if;
      inpmin := 1;
      for k in 1..nr loop
        if ver[(i-1)*nr+k] > 0 then inpmin := least(inpmin, inp[k]); end if;
      end loop;
      for k in 1..nr loop
        prod[k] := prod[k] + erz[(i-1)*nr+k] * base * inpmin;
        dem[k]  := dem[k]  + ver[(i-1)*nr+k] * base;
      end loop;
    end loop;
    -- Bewohner essen und trinken
    for k in 1..nr loop
      if bedarf ? res[k] then dem[k] := dem[k] + bew * (bedarf->>res[k])::float8; end if;
    end loop;

    inp_neu := array_fill(1::float8, array[nr]);
    for k in 1..nr loop
      if dem[k] > 0 and coalesce((p_vorrat->>res[k])::float8, 0) <= 1e-6 then
        inp_neu[k] := least(1, prod[k] / dem[k]);
      end if;
    end loop;
    exit when inp_neu = inp;
    inp := inp_neu;
  end loop;

  for i in 1..nb loop
    base := case when arb[i] > 0 then wr_t[pri[i]] else 1 end;
    if en[i] < 0 then base := least(base, er_t[pri[i]]); end if;
    inpmin := 1;
    for k in 1..nr loop
      if ver[(i-1)*nr+k] > 0 then inpmin := least(inpmin, inp[k]); end if;
    end loop;
    effs := effs || jsonb_build_object(ids[i]::text, base * inpmin);
    f_rate := f_rate + pkt[i] * base * inpmin;
  end loop;

  for k in 1..nr loop
    erz_j := erz_j || jsonb_build_object(res[k], prod[k]);
    ver_j := ver_j || jsonb_build_object(res[k], dem[k] * inp[k]);
    raten := raten || jsonb_build_object(res[k], prod[k] - dem[k] * inp[k]);
  end loop;

  return jsonb_build_object(
    'raten', raten, 'erzeugt', erz_j, 'verbraucht', ver_j,
    'energie_erzeugt', e_prod, 'energie_bedarf', e_bed,
    'energie_anteil', case when e_bed <= 0 then 1 else least(1, e_prod / e_bed) end,
    'bewohner', bew, 'arbeiter_bedarf', arb_sum,
    'arbeiter_anteil', case when arb_sum <= 0 then 1 else least(1, bew / arb_sum) end,
    'lagerplatz', lager, 'gasplatz', gas, 'versorgung', versorgung, 'leistung', effs,
    'forschung_rate', f_rate);
end $$;

create or replace function public._fortschreiben(p_user uuid, p_bis double precision) returns void
language plpgsql set search_path = '' as $$
declare
  res text[] := array(select jsonb_array_elements_text(public._regel('rohstoffe')));
  t float8; v jsonb; bil jsonb; cap float8; cap_lager float8; cap_gas float8; tn float8; tb float8;
  rate float8; s float8; neu float8; k int; runde int := 0;
  fp float8; fmax float8; tf float8;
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
    select min(ende) into tf from public.forschungsauftraege where user_id = p_user and ende is not null;
    if tf is not null then tn := least(tn, greatest(tf, t)); end if;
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
    perform public._auftraege_abschliessen(p_user, tn);
    perform public._forschung_abschliessen(p_user, tn);

    exit when tn >= p_bis or runde > 5000;
  end loop;
end $$;

create or replace function public._stand(p_user uuid) returns jsonb
language sql stable set search_path = '' as $$
  select jsonb_build_object(
    'spielzeit', s.spielzeit, 'zeitfaktor', s.zeitfaktor, 'ringe', s.ringe, 'vorrat', s.vorrat,
    'bilanz', public._bilanz(p_user, s.vorrat),
    'bauliste_plaetze', jsonb_build_object(
      'gleichzeitig', public._regel('auftraege_gleichzeitig'), 'warteplaetze', public._regel('auftraege_warteplaetze')),
    'abriss_erstattung', public._regel('abriss_erstattung'),
    'vorkommen_bonus', public._regel('vorkommen_bonus'),
    'verbrauch_pro_bewohner', public._regel('verbrauch_pro_bewohner'),
    'tank_rohstoffe', public._regel('tank_rohstoffe'),
    'gehalt_rohstoffe', public._regel('gehalt_rohstoffe'),
    'gehalt_stufen', public._regel('gehalt_stufen'),
    'gehalt', (
      select jsonb_agg(jsonb_build_object('q', a.q, 'r', b.r, 'g', (
        select jsonb_object_agg(roh, public._gehalt(p_user, a.q, b.r, roh))
        from jsonb_array_elements_text(public._regel('gehalt_rohstoffe')) as roh)))
      from generate_series(-s.ringe, s.ringe) as a(q), generate_series(-s.ringe, s.ringe) as b(r)
      where (abs(a.q) + abs(b.r) + abs(a.q + b.r)) / 2 between 1 and s.ringe),
    'forschung', jsonb_build_object(
      'punkte', s.forschungspunkte,
      'vorrat_max', public._forschung_vorrat_max(p_user),
      'warteplaetze', (select count(distinct g.typ) + 1 from public.gebaeude g where g.user_id = p_user and g.stufe >= 1
                       and g.typ in (select distinct labor from public.forschung_typen)),
      'labore', (select jsonb_agg(jsonb_build_object('typ', l.labor, 'name', t.name,
                   'stufe', public._labor_stufe(p_user, l.labor),
                   'freischaltung', t.freischaltung) order by t.reihenfolge)
                 from (select distinct labor from public.forschung_typen) l join public.gebaeude_typen t on t.id = l.labor),
      'liste', (select jsonb_agg(jsonb_build_object(
          'id', f.id, 'name', f.name, 'labor', f.labor, 'beschreibung', f.beschreibung,
          'wirkung_aktiv', f.wirkung_aktiv, 'stufe', public._forschung_stufe(p_user, f.id), 'hoechststufe', f.hoechststufe,
          'voraussetzungen', (select coalesce(jsonb_agg(jsonb_build_object('id', v, 'name', t.name,
              'fertig', public._forschung_stufe(p_user, v) >= 1)), '[]')
            from unnest(f.voraussetzungen) v join public.forschung_typen t on t.id = v),
          'naechste', case when n.stufe <= f.hoechststufe then
            public._forschung_kosten(f.id, n.stufe) || jsonb_build_object('stufe', n.stufe,
              'dauer', public._forschung_dauer(p_user, f.id, n.stufe)) end,
          'sperre', public._forschung_sperre(p_user, f.id)) order by f.labor, f.reihenfolge)
        from public.forschung_typen f cross join lateral (select public._forschung_naechste(p_user, f.id) as stufe) n),
      'auftraege', coalesce((select jsonb_agg(jsonb_build_object(
          'id', a.id, 'forschung', a.forschung, 'name', f.name, 'ziel_stufe', a.ziel_stufe, 'labor', a.labor,
          'start', a.start, 'ende', a.ende, 'kosten', a.kosten, 'punkte', a.punkte,
          'dauer', public._forschung_dauer(p_user, a.forschung, a.ziel_stufe),
          'abbrechbar', a.ziel_stufe = (select max(a2.ziel_stufe) from public.forschungsauftraege a2
                                        where a2.user_id = p_user and a2.forschung = a.forschung))
          order by (a.start is null), a.ende, a.id)
        from public.forschungsauftraege a join public.forschung_typen f on f.id = a.forschung
        where a.user_id = p_user), '[]')),
    'gebaeude', coalesce((
      select jsonb_agg(jsonb_build_object(
        'id', g.id, 'typ', g.typ, 'name', t.name, 'q', g.q, 'r', g.r, 'stufe', g.stufe,
        'prioritaet', g.prioritaet,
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
      from public.vorkommen v where v.user_id = p_user), '[]'),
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
        'einmalig_gebaut', t.einmalig and exists (select 1 from public.gebaeude g2 where g2.user_id = p_user and g2.typ = t.id),
        'braucht_vorkommen', t.braucht_vorkommen) order by t.reihenfolge)
      from public.gebaeude_typen t where t.baubar))
  from public.spielstaende s where s.user_id = p_user
$$;

-- Labore gibt es nur einmal pro Spieler
create or replace function public.spiel_bauen(p_typ text, p_q int, p_r int) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare u uuid := auth.uid(); st record; gid bigint; k jsonb;
begin
  perform public._aktualisieren(u);
  select * into st from public.spielstaende where user_id = u;
  if not exists (select 1 from public.gebaeude_typen where id = p_typ and baubar) then
    raise exception 'Unbekanntes Gebäude';
  end if;
  if exists (select 1 from public.gebaeude_typen t where t.id = p_typ and t.einmalig)
     and exists (select 1 from public.gebaeude where user_id = u and typ = p_typ) then
    raise exception 'Dieses Labor gibt es schon. Baue es lieber aus.';
  end if;
  if not public._freigeschaltet(u, p_typ) then
    raise exception 'Dieses Gebäude ist noch nicht freigeschaltet.';
  end if;
  if exists (select 1 from public.gebaeude_typen t where t.id = p_typ and t.braucht_vorkommen is not null
             and not exists (select 1 from public.vorkommen v where v.user_id = u and v.q = p_q and v.r = p_r
                             and v.rohstoff = t.braucht_vorkommen)) then
    raise exception 'Dieses Gebäude geht nur auf einem passenden Vorkommen-Feld.';
  end if;
  if (abs(p_q) + abs(p_r) + abs(p_q + p_r)) / 2 > st.ringe then
    raise exception 'Diese Kachel ist noch nicht bebaubar';
  end if;
  if exists (select 1 from public.gebaeude where user_id = u and q = p_q and r = p_r) then
    raise exception 'Kachel ist schon belegt';
  end if;
  perform public._platz_in_bauliste(u);
  k := public._kosten(p_typ, 1);
  perform public._bezahlen(u, k);
  insert into public.gebaeude (user_id, typ, q, r, stufe) values (u, p_typ, p_q, p_r, 0) returning id into gid;
  insert into public.bauauftraege (user_id, gebaeude_id, ziel_stufe, kosten) values (u, gid, 1, k);
  perform public._auftraege_starten(u, st.spielzeit);
  return public._stand(u);
end $$;

create or replace function public.spiel_neustart() returns jsonb
language plpgsql security definer set search_path = '' as $$
begin
  if auth.uid() is null then raise exception 'Nicht eingeloggt'; end if;
  delete from public.bauauftraege where user_id = auth.uid();
  delete from public.forschungsauftraege where user_id = auth.uid();
  delete from public.forschungen where user_id = auth.uid();
  delete from public.vorkommen where user_id = auth.uid();
  delete from public.gebaeude where user_id = auth.uid();
  delete from public.spielstaende where user_id = auth.uid();
  return public.spiel_laden();
end $$;

-- ---------------------------------------------------------------------------
-- Öffentliche Funktionen
-- ---------------------------------------------------------------------------
-- Forschung einreihen: Punkte und Rohstoffe werden sofort abgezogen (wie bei der Bauliste)
create function public.spiel_forschen(p_forschung text) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare u uuid := auth.uid(); st record; f record; n int; k jsonb; sperre text; wartend int; plaetze int;
begin
  perform public._aktualisieren(u);
  select * into st from public.spielstaende where user_id = u for update;
  select * into f from public.forschung_typen where id = p_forschung;
  if not found then raise exception 'Unbekannte Forschung'; end if;
  sperre := public._forschung_sperre(u, p_forschung);
  if sperre is not null then raise exception '%', sperre; end if;
  n := public._forschung_naechste(u, p_forschung);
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
  return public._stand(u);
end $$;

-- Forschung abbrechen: Punkte und Rohstoffe kommen ganz zurück. Nur die höchste eingereihte Stufe.
create function public.spiel_forschung_abbrechen(p_auftrag bigint) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare u uuid := auth.uid(); st record; a record;
begin
  perform public._aktualisieren(u);
  select * into st from public.spielstaende where user_id = u;
  select * into a from public.forschungsauftraege where id = p_auftrag and user_id = u;
  if not found then raise exception 'Auftrag nicht gefunden'; end if;
  if exists (select 1 from public.forschungsauftraege where user_id = u and forschung = a.forschung and ziel_stufe > a.ziel_stufe) then
    raise exception 'Bitte zuerst die höhere Stufe dieser Forschung abbrechen.';
  end if;
  perform public._gutschreiben(u, a.kosten);
  update public.spielstaende set forschungspunkte = forschungspunkte + a.punkte where user_id = u;
  delete from public.forschungsauftraege where id = a.id;
  perform public._forschung_starten(u, st.spielzeit);
  return public._stand(u);
end $$;

revoke execute on all functions in schema public from public, anon, authenticated;
grant execute on function public.spiel_laden(), public.spiel_bauen(text, int, int),
  public.spiel_ausbauen(bigint), public.spiel_zeitfaktor(int), public.spiel_neustart(),
  public.spiel_abbrechen(bigint), public.spiel_abreissen(bigint), public.spiel_prioritaet(bigint, int),
  public.spiel_umziehen(bigint, int, int), public.spiel_forschen(text), public.spiel_forschung_abbrechen(bigint)
  to authenticated;
