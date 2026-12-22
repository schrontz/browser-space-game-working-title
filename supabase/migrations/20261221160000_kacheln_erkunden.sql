-- Kacheln erkunden (Lutz, 21.12.2026, Regeln in docs/forschung.md, PR #47).
-- Eigene Migration, damit man sie als Ganzes zurücknehmen kann.
-- Die ersten 4 Ringe kennt man. Dahinter sind Rohstoffgehalt und Sonderfelder versteckt, bis man die Kachel
-- erkundet. Erkunden braucht die Forschung K4 (mit Stufen), kostet 50 Ferrit + 10 Forschungspunkte und dauert
-- 5 Minuten in Ring 5, je weiterem Ring 2 Minuten mehr. Eigene Erkundungsliste.
-- Blind bauen geht: Eine Mine zeigt dann nur den Gehalt ihres Rohstoffs.

create table public.erkundet (
  user_id uuid not null references auth.users (id) on delete cascade,
  q int not null,
  r int not null,
  primary key (user_id, q, r)
);

create table public.erkundungen (
  id      bigint generated always as identity primary key,
  user_id uuid not null references auth.users (id) on delete cascade,
  q       int not null,
  r       int not null,
  kosten  jsonb not null,
  punkte  double precision not null,
  start   double precision,     -- Spielzeit; null = wartet
  ende    double precision
);
create index erkundungen_user_idx on public.erkundungen (user_id);

alter table public.erkundet    enable row level security;
alter table public.erkundungen enable row level security;
create policy "Eigene erkundete Kacheln lesen" on public.erkundet
  for select to authenticated using ((select auth.uid()) = user_id);
create policy "Eigene Erkundungen lesen" on public.erkundungen
  for select to authenticated using ((select auth.uid()) = user_id);

-- K4 Erkundung wird eine Forschung mit Stufen: Stufe = gleichzeitige Erkundungen, je Stufe 10 % schneller
update public.forschung_typen
  set baumstufe = null, hoechststufe = 10, wirkung_aktiv = true,
      beschreibung = 'Kacheln erkunden: je Stufe +1 Erkundung gleichzeitig und 10 % schneller'
  where id = 'K4';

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
    -- Umwelt: Selbstreinigung der Natur pro Stunde und Belastungsstufen (ab Wert)
    when 'umwelt_natur' then '10'::jsonb
    when 'umwelt_stufen' then '[
      {"name":"sauber","ab":0,"bonus":0.10,"arbeit":0,"ertrag":0},
      {"name":"belastet","ab":10,"bonus":0,"arbeit":0,"ertrag":0},
      {"name":"verschmutzt","ab":30,"bonus":0,"arbeit":0.10,"ertrag":0.20},
      {"name":"kritisch","ab":60,"bonus":0,"arbeit":0.25,"ertrag":0.50}]'::jsonb
    when 'umwelt_ertrag_gebaeude' then '["treibhaus","wasserpumpe"]'::jsonb  -- leiden unter Verschmutzung
    -- Kacheln erkunden
    when 'erkundung_bekannt_bis' then '4'::jsonb
    when 'erkundung_kosten' then '{"Ferrit":50}'::jsonb
    when 'erkundung_punkte' then '10'::jsonb
    when 'erkundung_dauer_start' then '300'::jsonb   -- Spielsekunden in Ring 5
    when 'erkundung_dauer_ring' then '120'::jsonb    -- je weiterem Ring
    when 'erkundung_warteplaetze' then '5'::jsonb    -- wartende Erkundungen (Annahme)
    when 'umwelt_nachbar' then '{"quelle":"kohlekraftwerk","ziel":"wohngebaeude","malus":0.2}'::jsonb
  end
$$;

-- Kennt man die Kachel ganz? (erste 4 Ringe oder erkundet)
create function public._kachel_bekannt(p_user uuid, p_q int, p_r int) returns boolean
language sql stable set search_path = '' as $$
  select (abs(p_q) + abs(p_r) + abs(p_q + p_r)) / 2 <= (public._regel('erkundung_bekannt_bis'))::text::int
      or exists (select 1 from public.erkundet where user_id = p_user and q = p_q and r = p_r)
$$;

-- Dauer einer Erkundung (Spielsekunden): 5 Min in Ring 5, +2 Min je Ring, je K4-Stufe 10 % schneller
create function public._erkundung_dauer(p_user uuid, p_q int, p_r int) returns double precision
language sql stable set search_path = '' as $$
  select ((public._regel('erkundung_dauer_start'))::text::float8
          + (public._regel('erkundung_dauer_ring'))::text::float8
            * greatest(0, (abs(p_q) + abs(p_r) + abs(p_q + p_r)) / 2 - (public._regel('erkundung_bekannt_bis'))::text::int - 1))
         * power(0.9, greatest(public._forschung_stufe(p_user, 'K4'), 1) - 1)
$$;

create function public._erkundung_starten(p_user uuid, p_zeit double precision) returns void
language plpgsql set search_path = '' as $$
declare a record; aktiv int;
begin
  for a in select * from public.erkundungen where user_id = p_user and start is null order by id loop
    select count(*) into aktiv from public.erkundungen where user_id = p_user and start is not null;
    exit when aktiv >= public._forschung_stufe(p_user, 'K4');
    update public.erkundungen set start = p_zeit, ende = p_zeit + public._erkundung_dauer(p_user, a.q, a.r)
      where id = a.id;
  end loop;
end $$;

create function public._erkundung_abschliessen(p_user uuid, p_zeit double precision) returns void
language plpgsql set search_path = '' as $$
declare a record;
begin
  for a in select * from public.erkundungen
           where user_id = p_user and ende is not null and ende <= p_zeit + 1e-9 order by ende, id loop
    insert into public.erkundet (user_id, q, r) values (p_user, a.q, a.r) on conflict do nothing;
    delete from public.erkundungen where id = a.id;
  end loop;
  perform public._erkundung_starten(p_user, p_zeit);
end $$;

create or replace function public._fortschreiben(p_user uuid, p_bis double precision) returns void
language plpgsql set search_path = '' as $$
declare
  res text[] := array(select jsonb_array_elements_text(public._regel('rohstoffe')));
  t float8; v jsonb; bil jsonb; cap float8; cap_lager float8; cap_gas float8; tn float8; tb float8;
  rate float8; s float8; neu float8; k int; runde int := 0;
  fp float8; fmax float8; tf float8; te float8;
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
    select min(ende) into te from public.erkundungen where user_id = p_user and ende is not null;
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
    perform public._auftraege_abschliessen(p_user, tn);
    perform public._forschung_abschliessen(p_user, tn);
    perform public._erkundung_abschliessen(p_user, tn);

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
      'auftraege', coalesce((select jsonb_agg(jsonb_build_object('id', e.id, 'q', e.q, 'r', e.r,
          'start', e.start, 'ende', e.ende, 'dauer', public._erkundung_dauer(p_user, e.q, e.r))
          order by (e.start is null), e.ende, e.id)
        from public.erkundungen e where e.user_id = p_user), '[]')),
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
        'einmalig_gebaut', t.einmalig and exists (select 1 from public.gebaeude g2 where g2.user_id = p_user and g2.typ = t.id),
        'braucht_vorkommen', t.braucht_vorkommen) order by t.reihenfolge)
      from public.gebaeude_typen t where t.baubar))
  from public.spielstaende s where s.user_id = p_user
$$;

-- Gebäude für Sonderfelder (Gas, Öl, Seltene Erden) nur auf erkundeten Kacheln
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
  if exists (select 1 from public.gebaeude_typen t where t.id = p_typ and t.braucht_vorkommen is not null)
     and not public._kachel_bekannt(u, p_q, p_r) then
    raise exception 'Diese Kachel ist noch nicht erkundet.';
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
  delete from public.erkundungen where user_id = auth.uid();
  delete from public.erkundet where user_id = auth.uid();
  delete from public.vorkommen where user_id = auth.uid();
  delete from public.gebaeude where user_id = auth.uid();
  delete from public.spielstaende where user_id = auth.uid();
  return public.spiel_laden();
end $$;

-- Kachel erkunden: Kosten sofort, eigene Liste
create function public.spiel_erkunden(p_q int, p_r int) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare u uuid := auth.uid(); st record; k jsonb := public._regel('erkundung_kosten');
  pkt float8 := (public._regel('erkundung_punkte'))::text::float8; wartend int;
begin
  perform public._aktualisieren(u);
  select * into st from public.spielstaende where user_id = u for update;
  if public._forschung_stufe(u, 'K4') < 1 then raise exception 'Erst die Forschung Erkundung erforschen.'; end if;
  if (abs(p_q) + abs(p_r) + abs(p_q + p_r)) / 2 > st.ringe then raise exception 'Diese Kachel liegt noch außerhalb.'; end if;
  if public._kachel_bekannt(u, p_q, p_r) then raise exception 'Diese Kachel ist schon erkundet.'; end if;
  if exists (select 1 from public.erkundungen where user_id = u and q = p_q and r = p_r) then
    raise exception 'Diese Kachel wird schon erkundet.';
  end if;
  if st.forschungspunkte < pkt then raise exception 'Nicht genug Forschungspunkte (% nötig).', pkt; end if;
  perform public._bezahlen(u, k);
  update public.spielstaende set forschungspunkte = forschungspunkte - pkt where user_id = u;
  insert into public.erkundungen (user_id, q, r, kosten, punkte) values (u, p_q, p_r, k, pkt);
  perform public._erkundung_starten(u, st.spielzeit);
  select count(*) into wartend from public.erkundungen where user_id = u and start is null;
  if wartend > (public._regel('erkundung_warteplaetze'))::text::int then
    raise exception 'Die Erkundungsliste ist voll.';
  end if;
  return public._stand(u);
end $$;

create function public.spiel_erkundung_abbrechen(p_auftrag bigint) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare u uuid := auth.uid(); st record; a record;
begin
  perform public._aktualisieren(u);
  select * into st from public.spielstaende where user_id = u;
  select * into a from public.erkundungen where id = p_auftrag and user_id = u;
  if not found then raise exception 'Erkundung nicht gefunden'; end if;
  perform public._gutschreiben(u, a.kosten);
  update public.spielstaende set forschungspunkte = forschungspunkte + a.punkte where user_id = u;
  delete from public.erkundungen where id = a.id;
  perform public._erkundung_starten(u, st.spielzeit);
  return public._stand(u);
end $$;

revoke execute on all functions in schema public from public, anon, authenticated;
grant execute on function public.spiel_laden(), public.spiel_bauen(text, int, int),
  public.spiel_ausbauen(bigint), public.spiel_zeitfaktor(int), public.spiel_neustart(),
  public.spiel_abbrechen(bigint), public.spiel_abreissen(bigint), public.spiel_prioritaet(bigint, int),
  public.spiel_umziehen(bigint, int, int), public.spiel_forschen(text), public.spiel_forschung_abbrechen(bigint),
  public.spiel_erkunden(int, int), public.spiel_erkundung_abbrechen(bigint)
  to authenticated;
