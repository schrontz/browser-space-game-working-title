-- Erweiterung der Testversion (Lutz, 21.12.2026):
-- Bauliste (2 gleichzeitig, 5 Warteplätze), Abriss, Arche-Ausbau, rohstoffreiche Felder,
-- optionale Priorisierung bei Energie- oder Arbeitermangel. Regeln siehe docs/testversion.md.

-- ---------------------------------------------------------------------------
-- Tabellen
-- ---------------------------------------------------------------------------
alter table public.gebaeude_typen
  add column hoechststufe int not null default 20,
  add column kosten_ab_stufe int not null default 1;  -- auf dieser Stufe kostet es genau "kosten"

-- Arche: ausbaubar bis Stufe 6 (= 8 Ringe). "kosten" gilt für Stufe 2, danach × 1,5.
update public.gebaeude_typen
  set hoechststufe = 6, kosten_ab_stufe = 2,
      kosten = '{"Ferrit":1000,"Gestein":1000,"Quarzit":500}'
  where id = 'arche';

-- Priorität: 1 = hoch, 2 = normal, 3 = niedrig
alter table public.gebaeude
  add column prioritaet smallint not null default 2 check (prioritaet between 1 and 3);

-- Bauliste: laufende Aufträge haben bau_ende, wartende nicht.
create table public.bauauftraege (
  id          bigint generated always as identity primary key,
  user_id     uuid not null references auth.users (id) on delete cascade,
  gebaeude_id bigint not null references public.gebaeude (id) on delete cascade,
  ziel_stufe  int not null,
  kosten      jsonb not null,
  bau_start   double precision,
  bau_ende    double precision
);
create index bauauftraege_user_idx on public.bauauftraege (user_id);
create index bauauftraege_gebaeude_idx on public.bauauftraege (gebaeude_id);

-- Laufende Bauten aus der ersten Version übernehmen
insert into public.bauauftraege (user_id, gebaeude_id, ziel_stufe, kosten, bau_start, bau_ende)
  select g.user_id, g.id, g.ziel_stufe, '{}', g.bau_ende - public._bauzeit(g.ziel_stufe), g.bau_ende
  from public.gebaeude g where g.ziel_stufe is not null;
alter table public.gebaeude drop column ziel_stufe, drop column bau_ende;

-- Rohstoffreiche Felder
create table public.vorkommen (
  user_id  uuid not null references auth.users (id) on delete cascade,
  q        int not null,
  r        int not null,
  rohstoff text not null,
  primary key (user_id, q, r)
);

alter table public.bauauftraege enable row level security;
alter table public.vorkommen    enable row level security;
create policy "Eigene Bauaufträge lesen" on public.bauauftraege
  for select to authenticated using ((select auth.uid()) = user_id);
create policy "Eigene Vorkommen lesen" on public.vorkommen
  for select to authenticated using ((select auth.uid()) = user_id);

-- ---------------------------------------------------------------------------
-- Regeln
-- ---------------------------------------------------------------------------
create or replace function public._regel(p_name text) returns jsonb
language sql immutable set search_path = '' as $$
  select case p_name
    when 'rohstoffe'  then '["Ferrit","Gestein","Quarzit","Wasser","Kohle","Nahrung"]'::jsonb
    when 'startvorrat' then '{"Ferrit":4400,"Gestein":2600,"Quarzit":1000,"Wasser":200,"Kohle":0,"Nahrung":200}'::jsonb
    when 'vorkommen_rohstoffe' then '["Ferrit","Quarzit","Gestein","Kohle","Wasser"]'::jsonb
    when 'vorkommen_start' then '2'::jsonb        -- je Rohstoff in den ersten 3 Ringen
    when 'vorkommen_pro_ring' then '1'::jsonb     -- je Rohstoff in jedem neuen Ring
    when 'vorkommen_bonus' then '1.5'::jsonb      -- passendes Gebäude fördert +50 %
    when 'auftraege_gleichzeitig' then '2'::jsonb
    when 'auftraege_warteplaetze' then '5'::jsonb
    when 'abriss_erstattung' then '0.5'::jsonb
  end
$$;

create or replace function public._kosten(p_typ text, n int) returns jsonb
language sql stable set search_path = '' as $$
  select coalesce(jsonb_object_agg(key, round(value::numeric * power(1.5::numeric, n - t.kosten_ab_stufe))), '{}')
  from public.gebaeude_typen t, jsonb_each_text(t.kosten)
  where t.id = p_typ
$$;

-- Vorkommen zufällig auf freie Felder (ohne Vorkommen, nicht die Mitte) zwischen zwei Ringen verteilen.
create function public._vorkommen_verteilen(p_user uuid, p_von int, p_bis int, p_je int) returns void
language plpgsql set search_path = '' as $$
declare roh text;
begin
  for roh in select jsonb_array_elements_text(public._regel('vorkommen_rohstoffe')) loop
    insert into public.vorkommen (user_id, q, r, rohstoff)
      select p_user, a.q, b.r, roh
      from generate_series(-p_bis, p_bis) as a(q), generate_series(-p_bis, p_bis) as b(r)
      where (abs(a.q) + abs(b.r) + abs(a.q + b.r)) / 2 between greatest(p_von, 1) and p_bis
        and not exists (select 1 from public.vorkommen v where v.user_id = p_user and v.q = a.q and v.r = b.r)
      order by random()
      limit p_je;
  end loop;
end $$;

-- ---------------------------------------------------------------------------
-- Bilanz mit Vorkommen und Priorität
-- Arbeitskräfte und Energie gehen zuerst an "hoch", dann "normal", dann "niedrig".
-- Innerhalb einer Prioritätsstufe laufen alle Gebäude mit demselben Anteil.
-- ---------------------------------------------------------------------------
create or replace function public._bilanz(p_user uuid, p_vorrat jsonb) returns jsonb
language plpgsql stable set search_path = '' as $$
declare
  res text[] := array(select jsonb_array_elements_text(public._regel('rohstoffe')));
  bonus float8 := (public._regel('vorkommen_bonus'))::text::float8;
  nr int := 6;
  g record; w jsonb;
  ids bigint[] := '{}'; en float8[] := '{}'; arb float8[] := '{}'; pri int[] := '{}';
  erz float8[] := '{}'; ver float8[] := '{}';
  nb int := 0; i int; k int; iter int; p int;
  bew float8 := 0; arb_sum float8 := 0; lager float8 := 0; rest float8;
  arb_t float8[] := array[0,0,0]; wr_t float8[] := array[1,1,1];
  ed_t float8[]; er_t float8[];
  e_prod float8; e_bed float8; base float8; inpmin float8;
  prod float8[]; dem float8[]; inp float8[]; inp_neu float8[];
  effs jsonb := '{}'; raten jsonb := '{}'; erz_j jsonb := '{}'; ver_j jsonb := '{}';
begin
  for g in select g2.id, g2.typ, g2.stufe, g2.prioritaet, v.rohstoff
           from public.gebaeude g2
           left join public.vorkommen v on v.user_id = g2.user_id and v.q = g2.q and v.r = g2.r
           where g2.user_id = p_user and g2.stufe >= 1 order by g2.id loop
    w := public._werte(g.typ, g.stufe);
    nb := nb + 1;
    ids := ids || g.id;
    pri := pri || g.prioritaet::int;
    en  := en  || (w->>'energie')::float8;
    arb := arb || (w->>'arbeiter')::float8;
    bew := bew + (w->>'bewohner')::float8;
    arb_sum := arb_sum + (w->>'arbeiter')::float8;
    arb_t[g.prioritaet] := arb_t[g.prioritaet] + (w->>'arbeiter')::float8;
    lager := lager + (w->>'lagerplatz')::float8;
    for k in 1..nr loop
      erz := erz || coalesce((w->'erzeugt'->>res[k])::float8, 0)
                    * case when g.rohstoff = res[k] then bonus else 1 end;
      ver := ver || coalesce((w->'verbraucht'->>res[k])::float8, 0);
    end loop;
  end loop;

  -- Arbeitskräfte nach Priorität verteilen
  rest := bew;
  for p in 1..3 loop
    if arb_t[p] > 0 then
      wr_t[p] := least(1, rest / arb_t[p]);
      rest := greatest(0, rest - arb_t[p] * wr_t[p]);
    end if;
  end loop;

  inp := array_fill(1::float8, array[nr]);
  for iter in 1..10 loop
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
    'lagerplatz', lager, 'leistung', effs);
end $$;

-- ---------------------------------------------------------------------------
-- Bauliste
-- ---------------------------------------------------------------------------
-- Wartende Aufträge starten, solange Plätze frei sind. Ein Gebäude wird nie doppelt gleichzeitig ausgebaut.
create function public._auftraege_starten(p_user uuid, p_zeit double precision) returns void
language plpgsql set search_path = '' as $$
declare a record; aktiv int;
begin
  for a in select * from public.bauauftraege where user_id = p_user and bau_ende is null order by id loop
    select count(*) into aktiv from public.bauauftraege where user_id = p_user and bau_ende is not null;
    exit when aktiv >= (public._regel('auftraege_gleichzeitig'))::text::int;
    if not exists (select 1 from public.bauauftraege b
                   where b.gebaeude_id = a.gebaeude_id and b.bau_ende is not null) then
      update public.bauauftraege set bau_start = p_zeit, bau_ende = p_zeit + public._bauzeit(a.ziel_stufe)
        where id = a.id;
    end if;
  end loop;
end $$;

-- Fertige Aufträge abschließen (Arche: neuer Ring mit neuen Vorkommen), dann Nächste starten.
create function public._auftraege_abschliessen(p_user uuid, p_zeit double precision) returns void
language plpgsql set search_path = '' as $$
declare a record; alt int; neu int;
begin
  for a in select b.*, g.typ from public.bauauftraege b join public.gebaeude g on g.id = b.gebaeude_id
           where b.user_id = p_user and b.bau_ende is not null and b.bau_ende <= p_zeit + 1e-9
           order by b.bau_ende, b.id loop
    update public.gebaeude set stufe = a.ziel_stufe where id = a.gebaeude_id;
    if a.typ = 'arche' then
      select ringe into alt from public.spielstaende where user_id = p_user;
      neu := a.ziel_stufe + 2;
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

create or replace function public._fortschreiben(p_user uuid, p_bis double precision) returns void
language plpgsql set search_path = '' as $$
declare
  res text[] := array(select jsonb_array_elements_text(public._regel('rohstoffe')));
  t float8; v jsonb; bil jsonb; cap float8; tn float8; tb float8;
  rate float8; s float8; neu float8; k int; runde int := 0;
begin
  loop
    runde := runde + 1;
    select spielzeit, vorrat into t, v from public.spielstaende where user_id = p_user for update;
    bil := public._bilanz(p_user, v);
    cap := (bil->>'lagerplatz')::float8;
    tn := p_bis;
    select min(bau_ende) into tb from public.bauauftraege where user_id = p_user and bau_ende is not null;
    if tb is not null then tn := least(tn, greatest(tb, t)); end if;
    for k in 1..array_length(res, 1) loop
      rate := (bil->'raten'->>res[k])::float8 / 3600;
      s := coalesce((v->>res[k])::float8, 0);
      if rate < 0 and s > 1e-6 then tn := least(tn, t + s / -rate); end if;
      if rate > 0 and s < cap - 1e-6 then tn := least(tn, t + (cap - s) / rate); end if;
    end loop;
    if tn < t then tn := t; end if;

    for k in 1..array_length(res, 1) loop
      rate := (bil->'raten'->>res[k])::float8 / 3600;
      s := coalesce((v->>res[k])::float8, 0);
      neu := s + rate * (tn - t);
      if rate > 0 then neu := least(neu, greatest(cap, s)); end if;
      if neu < 1e-6 then neu := 0; end if;
      if abs(neu - cap) < 1e-6 then neu := cap; end if;
      v := v || jsonb_build_object(res[k], neu);
    end loop;

    update public.spielstaende set vorrat = v, spielzeit = tn where user_id = p_user;
    perform public._auftraege_abschliessen(p_user, tn);

    exit when tn >= p_bis or runde > 5000;
  end loop;
end $$;

create or replace function public._aktualisieren(p_user uuid) returns void
language plpgsql set search_path = '' as $$
declare st record;
begin
  if p_user is null then raise exception 'Nicht eingeloggt'; end if;
  insert into public.spielstaende (user_id, vorrat) values (p_user, public._regel('startvorrat'))
    on conflict (user_id) do nothing;
  insert into public.gebaeude (user_id, typ, q, r, stufe) values (p_user, 'arche', 0, 0, 1)
    on conflict (user_id, q, r) do nothing;
  select * into st from public.spielstaende where user_id = p_user for update;
  if not exists (select 1 from public.vorkommen where user_id = p_user) then
    perform public._vorkommen_verteilen(p_user, 1, st.ringe, (public._regel('vorkommen_start'))::text::int);
  end if;
  perform public._fortschreiben(p_user,
    st.spielzeit + extract(epoch from (now() - st.echtzeit)) * st.zeitfaktor);
  update public.spielstaende set echtzeit = now() where user_id = p_user;
end $$;

-- Nächste Stufe eines Gebäudes, wenn man jetzt einen Auftrag einreiht (bereits eingereihte mitgezählt)
create function public._naechste_stufe(p_gebaeude bigint) returns int
language sql stable set search_path = '' as $$
  select greatest(g.stufe, coalesce(max(b.ziel_stufe), 0)) + 1
  from public.gebaeude g left join public.bauauftraege b on b.gebaeude_id = g.id
  where g.id = p_gebaeude group by g.stufe
$$;

create function public._platz_in_bauliste(p_user uuid) returns void
language plpgsql set search_path = '' as $$
begin
  if (select count(*) from public.bauauftraege where user_id = p_user)
     >= (public._regel('auftraege_gleichzeitig'))::text::int + (public._regel('auftraege_warteplaetze'))::text::int then
    raise exception 'Die Bauliste ist voll (2 laufende und 5 wartende Aufträge).';
  end if;
end $$;

-- Gutschrift (Abbrechen, Abriss)
create function public._gutschreiben(p_user uuid, p_menge jsonb) returns void
language plpgsql set search_path = '' as $$
declare v jsonb; kv record;
begin
  select vorrat into v from public.spielstaende where user_id = p_user for update;
  for kv in select key, value::float8 as menge from jsonb_each_text(p_menge) loop
    v := v || jsonb_build_object(kv.key, coalesce((v->>kv.key)::float8, 0) + kv.menge);
  end loop;
  update public.spielstaende set vorrat = v where user_id = p_user;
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
          from jsonb_each_text(public._kosten(g.typ, g.stufe))) end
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
        'bauzeit', public._bauzeit(1), 'werte', public._werte(t.id, 1)) order by t.reihenfolge)
      from public.gebaeude_typen t where t.baubar))
  from public.spielstaende s where s.user_id = p_user
$$;

-- ---------------------------------------------------------------------------
-- Öffentliche Funktionen
-- ---------------------------------------------------------------------------
create or replace function public.spiel_bauen(p_typ text, p_q int, p_r int) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare u uuid := auth.uid(); st record; gid bigint; k jsonb;
begin
  perform public._aktualisieren(u);
  select * into st from public.spielstaende where user_id = u;
  if not exists (select 1 from public.gebaeude_typen where id = p_typ and baubar) then
    raise exception 'Unbekanntes Gebäude';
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

create or replace function public.spiel_ausbauen(p_gebaeude bigint) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare u uuid := auth.uid(); st record; g record; n int; k jsonb;
begin
  perform public._aktualisieren(u);
  select * into st from public.spielstaende where user_id = u;
  select g2.*, t.hoechststufe into g from public.gebaeude g2 join public.gebaeude_typen t on t.id = g2.typ
    where g2.id = p_gebaeude and g2.user_id = u;
  if not found then raise exception 'Gebäude nicht gefunden'; end if;
  n := public._naechste_stufe(p_gebaeude);
  if n > g.hoechststufe then raise exception 'Höchststufe erreicht'; end if;
  perform public._platz_in_bauliste(u);
  k := public._kosten(g.typ, n);
  perform public._bezahlen(u, k);
  insert into public.bauauftraege (user_id, gebaeude_id, ziel_stufe, kosten) values (u, p_gebaeude, n, k);
  perform public._auftraege_starten(u, st.spielzeit);
  return public._stand(u);
end $$;

-- Auftrag abbrechen: volle Erstattung. Nur der letzte Auftrag eines Gebäudes, damit keine Lücke entsteht.
create function public.spiel_abbrechen(p_auftrag bigint) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare u uuid := auth.uid(); st record; a record;
begin
  perform public._aktualisieren(u);
  select * into st from public.spielstaende where user_id = u;
  select * into a from public.bauauftraege where id = p_auftrag and user_id = u;
  if not found then raise exception 'Auftrag nicht gefunden'; end if;
  if exists (select 1 from public.bauauftraege where gebaeude_id = a.gebaeude_id and ziel_stufe > a.ziel_stufe) then
    raise exception 'Bitte zuerst den späteren Ausbau dieses Gebäudes abbrechen.';
  end if;
  perform public._gutschreiben(u, a.kosten);
  delete from public.bauauftraege where id = a.id;
  delete from public.gebaeude where id = a.gebaeude_id and stufe = 0
    and not exists (select 1 from public.bauauftraege where gebaeude_id = a.gebaeude_id);
  perform public._auftraege_starten(u, st.spielzeit);
  return public._stand(u);
end $$;

-- Abriss: sofort, 50 % der Kosten der aktuellen Stufe zurück. Nicht die Arche, nicht während eines Auftrags.
create function public.spiel_abreissen(p_gebaeude bigint) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare u uuid := auth.uid(); g record;
begin
  perform public._aktualisieren(u);
  select * into g from public.gebaeude where id = p_gebaeude and user_id = u;
  if not found then raise exception 'Gebäude nicht gefunden'; end if;
  if g.typ = 'arche' then raise exception 'Die Arche kann man nicht abreißen.'; end if;
  if exists (select 1 from public.bauauftraege where gebaeude_id = g.id) then
    raise exception 'Bitte zuerst die Bauaufträge für dieses Gebäude abbrechen.';
  end if;
  perform public._gutschreiben(u, (
    select jsonb_object_agg(key, round(value::numeric * (public._regel('abriss_erstattung'))::text::numeric))
    from jsonb_each_text(public._kosten(g.typ, g.stufe))));
  delete from public.gebaeude where id = g.id;
  return public._stand(u);
end $$;

create function public.spiel_prioritaet(p_gebaeude bigint, p_prioritaet int) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare u uuid := auth.uid();
begin
  perform public._aktualisieren(u);
  if p_prioritaet not between 1 and 3 then raise exception 'Priorität muss 1, 2 oder 3 sein'; end if;
  update public.gebaeude set prioritaet = p_prioritaet where id = p_gebaeude and user_id = u;
  return public._stand(u);
end $$;

create or replace function public.spiel_neustart() returns jsonb
language plpgsql security definer set search_path = '' as $$
begin
  if auth.uid() is null then raise exception 'Nicht eingeloggt'; end if;
  delete from public.bauauftraege where user_id = auth.uid();
  delete from public.vorkommen where user_id = auth.uid();
  delete from public.gebaeude where user_id = auth.uid();
  delete from public.spielstaende where user_id = auth.uid();
  return public.spiel_laden();
end $$;

-- Vorkommen für bestehende Spielstände verteilen
select public._vorkommen_verteilen(s.user_id, 1, s.ringe, 2) from public.spielstaende s;

revoke execute on all functions in schema public from public, anon, authenticated;
grant execute on function public.spiel_laden(), public.spiel_bauen(text, int, int),
  public.spiel_ausbauen(bigint), public.spiel_zeitfaktor(int), public.spiel_neustart(),
  public.spiel_abbrechen(bigint), public.spiel_abreissen(bigint), public.spiel_prioritaet(bigint, int)
  to authenticated;
