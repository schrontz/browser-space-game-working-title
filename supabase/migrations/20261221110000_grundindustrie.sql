-- Grundindustrie (Lutz, 21.12.2026): Stahl, Beton, Glas, Gas.
-- Neue Gebäude: Stahlwerk, Betonmischwerk, Glashütte, Gasförderung, Gaskraftwerk, Gastank.
-- Verarbeitungsgebäude werden durch Stufe 3 des passenden Grundgebäudes freigeschaltet.
-- Gas braucht eigene Felder und lagert nur im Gastank. Ab Stufe 4 kosten Grundgebäude etwas Stahl
-- (Wohngebäude zusätzlich Beton, Treibhaus Glas). Regeln siehe docs/testversion.md.

alter table public.gebaeude_typen
  add column gasplatz double precision not null default 0,
  add column freischaltung jsonb,             -- z. B. {"typ":"ferritmine","stufe":3}
  add column braucht_vorkommen text,          -- Gebäude geht nur auf einem Feld mit diesem Vorkommen
  add column zusatzkosten jsonb,              -- z. B. {"Stahl":{"aus":"Ferrit","anteil":0.1}}
  add column zusatz_ab_stufe int not null default 4;

insert into public.gebaeude_typen
  (id, name, reihenfolge, baubar, kosten, erzeugt, verbraucht, energie, arbeiter, bewohner, lagerplatz, gasplatz, freischaltung, braucht_vorkommen) values
  ('stahlwerk',      'Stahlwerk',      11, true, '{"Ferrit":400,"Gestein":300,"Quarzit":100}', '{"Stahl":50}',  '{"Ferrit":100,"Kohle":50}',   -60, 8, 0, 0, 0,   '{"typ":"ferritmine","stufe":3}', null),
  ('betonmischwerk', 'Betonmischwerk', 12, true, '{"Ferrit":300,"Gestein":200}',               '{"Beton":75}',  '{"Gestein":100,"Wasser":50}', -30, 5, 0, 0, 0,   '{"typ":"steinbruch","stufe":3}', null),
  ('glashuette',     'Glashütte',      13, true, '{"Ferrit":300,"Gestein":200,"Quarzit":100}', '{"Glas":50}',   '{"Quarzit":100}',             -50, 5, 0, 0, 0,   '{"typ":"quarzitbohrer","stufe":3}', null),
  ('gasfoerderung',  'Gasförderung',   14, true, '{"Ferrit":300,"Gestein":150}',               '{"Gas":150}',   '{}',                          -30, 5, 0, 0, 0,   '{"typ":"kohlemine","stufe":3}', 'Gas'),
  ('gaskraftwerk',   'Gaskraftwerk',   15, true, '{"Ferrit":500,"Gestein":300,"Quarzit":200}', '{}',            '{"Gas":100}',                 200, 4, 0, 0, 0,   '{"typ":"gasfoerderung","stufe":1}', null),
  ('gastank',        'Gastank',        16, true, '{"Ferrit":300,"Quarzit":100}',               '{}',            '{}',                            0, 0, 0, 0, 500, '{"typ":"kohlemine","stufe":3}', null);

-- Ab Stufe 4: Stahl für alle Grundgebäude (10 % der Ferrit-Kosten), Beton beim Wohngebäude, Glas beim Treibhaus
update public.gebaeude_typen set zusatzkosten = '{"Stahl":{"aus":"Ferrit","anteil":0.1}}'
  where id in ('ferritmine','quarzitbohrer','steinbruch','wasserpumpe','kohlemine','treibhaus',
               'kohlekraftwerk','windrad','wohngebaeude','lager');
update public.gebaeude_typen set zusatzkosten = zusatzkosten || '{"Beton":{"aus":"Gestein","anteil":0.1}}' where id = 'wohngebaeude';
update public.gebaeude_typen set zusatzkosten = zusatzkosten || '{"Glas":{"aus":"Quarzit","anteil":0.1}}' where id = 'treibhaus';


create or replace function public._regel(p_name text) returns jsonb
language sql immutable set search_path = '' as $$
  select case p_name
    when 'rohstoffe'  then '["Ferrit","Gestein","Quarzit","Wasser","Kohle","Nahrung","Stahl","Beton","Glas","Gas"]'::jsonb
    when 'startvorrat' then '{"Ferrit":4400,"Gestein":2600,"Quarzit":1000,"Wasser":200,"Kohle":0,"Nahrung":200,"Stahl":0,"Beton":0,"Glas":0,"Gas":0}'::jsonb
    when 'vorkommen_rohstoffe' then '["Ferrit","Quarzit","Gestein","Kohle","Wasser","Gas"]'::jsonb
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
  with grund as (
    select key, round(value::numeric * power(1.5::numeric, n - t.kosten_ab_stufe)) as menge
    from public.gebaeude_typen t, jsonb_each_text(t.kosten) where t.id = p_typ
  ), zusatz as (
    select z.key, round(g.menge * (z.value->>'anteil')::numeric) as menge
    from public.gebaeude_typen t, jsonb_each(coalesce(t.zusatzkosten, '{}')) z
    join grund g on g.key = z.value->>'aus'
    where t.id = p_typ and n >= t.zusatz_ab_stufe
  )
  select coalesce(jsonb_object_agg(key, menge), '{}') from (select * from grund union all select * from zusatz) x
$$;

create or replace function public._werte(p_typ text, n int) returns jsonb
language sql stable set search_path = '' as $$
  select jsonb_build_object(
    'erzeugt',    (select coalesce(jsonb_object_agg(key, value::float8 * power(1.32, n - 1)), '{}') from jsonb_each_text(t.erzeugt)),
    'verbraucht', (select coalesce(jsonb_object_agg(key, value::float8 * power(1.32, n - 1)), '{}') from jsonb_each_text(t.verbraucht)),
    'energie',    t.energie  * power(1.32, n - 1),
    'arbeiter',   round(t.arbeiter * power(1.2, n - 1)),
    'bewohner',   round(t.bewohner * power(1.32, n - 1)),
    'lagerplatz', case when t.id = 'arche' then t.lagerplatz else round(t.lagerplatz * power(1.5, n - 1)) end,
    'gasplatz',   round(t.gasplatz * power(1.5, n - 1)))
  from public.gebaeude_typen t where t.id = p_typ
$$;

create or replace function public._bilanz(p_user uuid, p_vorrat jsonb) returns jsonb
language plpgsql stable set search_path = '' as $$
declare
  res text[] := array(select jsonb_array_elements_text(public._regel('rohstoffe')));
  bonus float8 := (public._regel('vorkommen_bonus'))::text::float8;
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
  effs jsonb := '{}'; raten jsonb := '{}'; erz_j jsonb := '{}'; ver_j jsonb := '{}';
begin
  for g in select g2.id, g2.typ, g2.stufe, g2.prioritaet, v.rohstoff, t.braucht_vorkommen
           from public.gebaeude g2
           join public.gebaeude_typen t on t.id = g2.typ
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
    gas := gas + (w->>'gasplatz')::float8;
    for k in 1..nr loop
      erz := erz || coalesce((w->'erzeugt'->>res[k])::float8, 0)
                    * case when g.rohstoff = res[k] and g.braucht_vorkommen is null then bonus else 1 end;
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
    'lagerplatz', lager, 'gasplatz', gas, 'leistung', effs);
end $$;

create or replace function public._fortschreiben(p_user uuid, p_bis double precision) returns void
language plpgsql set search_path = '' as $$
declare
  res text[] := array(select jsonb_array_elements_text(public._regel('rohstoffe')));
  t float8; v jsonb; bil jsonb; cap float8; cap_lager float8; cap_gas float8; tn float8; tb float8;
  rate float8; s float8; neu float8; k int; runde int := 0;
begin
  loop
    runde := runde + 1;
    select spielzeit, vorrat into t, v from public.spielstaende where user_id = p_user for update;
    bil := public._bilanz(p_user, v);
    cap_lager := (bil->>'lagerplatz')::float8;
    cap_gas := (bil->>'gasplatz')::float8;
    tn := p_bis;
    select min(bau_ende) into tb from public.bauauftraege where user_id = p_user and bau_ende is not null;
    if tb is not null then tn := least(tn, greatest(tb, t)); end if;
    for k in 1..array_length(res, 1) loop
      cap := case when res[k] = 'Gas' then cap_gas else cap_lager end;
      rate := (bil->'raten'->>res[k])::float8 / 3600;
      s := coalesce((v->>res[k])::float8, 0);
      if rate < 0 and s > 1e-6 then tn := least(tn, t + s / -rate); end if;
      if rate > 0 and s < cap - 1e-6 then tn := least(tn, t + (cap - s) / rate); end if;
    end loop;
    if tn < t then tn := t; end if;

    for k in 1..array_length(res, 1) loop
      cap := case when res[k] = 'Gas' then cap_gas else cap_lager end;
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

-- Ist ein Gebäudetyp freigeschaltet? (ein Gebäude des nötigen Typs hat mindestens die nötige Stufe)
create function public._freigeschaltet(p_user uuid, p_typ text) returns boolean
language sql stable set search_path = '' as $$
  select t.freischaltung is null or exists (
    select 1 from public.gebaeude g
    where g.user_id = p_user and g.typ = t.freischaltung->>'typ' and g.stufe >= (t.freischaltung->>'stufe')::int)
  from public.gebaeude_typen t where t.id = p_typ
$$;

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
        'bauzeit', public._bauzeit(1), 'werte', public._werte(t.id, 1),
        'frei', public._freigeschaltet(p_user, t.id),
        'freischaltung', case when t.freischaltung is not null then jsonb_build_object(
          'name', (select t2.name from public.gebaeude_typen t2 where t2.id = t.freischaltung->>'typ'),
          'stufe', t.freischaltung->'stufe') end,
        'braucht_vorkommen', t.braucht_vorkommen) order by t.reihenfolge)
      from public.gebaeude_typen t where t.baubar))
  from public.spielstaende s where s.user_id = p_user
$$;

create or replace function public.spiel_bauen(p_typ text, p_q int, p_r int) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare u uuid := auth.uid(); st record; gid bigint; k jsonb;
begin
  perform public._aktualisieren(u);
  select * into st from public.spielstaende where user_id = u;
  if not exists (select 1 from public.gebaeude_typen where id = p_typ and baubar) then
    raise exception 'Unbekanntes Gebäude';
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

-- Gas-Felder für bestehende Spielstände: 2 in den ersten 3 Ringen, je 1 in jedem weiteren Ring
do $$
declare s record; roh text;
begin
  for s in select user_id, ringe from public.spielstaende loop
    insert into public.vorkommen (user_id, q, r, rohstoff)
      select s.user_id, a.q, b.r, 'Gas'
      from generate_series(-3, 3) as a(q), generate_series(-3, 3) as b(r)
      where (abs(a.q) + abs(b.r) + abs(a.q + b.r)) / 2 between 1 and 3
        and not exists (select 1 from public.vorkommen v where v.user_id = s.user_id and v.q = a.q and v.r = b.r)
        and not exists (select 1 from public.gebaeude g where g.user_id = s.user_id and g.q = a.q and g.r = b.r)
      order by random() limit 2;
    if s.ringe > 3 then
      insert into public.vorkommen (user_id, q, r, rohstoff)
        select s.user_id, a.q, b.r, 'Gas'
        from generate_series(-s.ringe, s.ringe) as a(q), generate_series(-s.ringe, s.ringe) as b(r)
        where (abs(a.q) + abs(b.r) + abs(a.q + b.r)) / 2 between 4 and s.ringe
          and not exists (select 1 from public.vorkommen v where v.user_id = s.user_id and v.q = a.q and v.r = b.r)
          and not exists (select 1 from public.gebaeude g where g.user_id = s.user_id and g.q = a.q and g.r = b.r)
        order by random() limit (s.ringe - 3);
    end if;
  end loop;
end $$;

revoke execute on all functions in schema public from public, anon, authenticated;
grant execute on function public.spiel_laden(), public.spiel_bauen(text, int, int),
  public.spiel_ausbauen(bigint), public.spiel_zeitfaktor(int), public.spiel_neustart(),
  public.spiel_abbrechen(bigint), public.spiel_abreissen(bigint), public.spiel_prioritaet(bigint, int)
  to authenticated;
