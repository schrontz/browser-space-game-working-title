-- Verbrauch der Bewohner, Gebäude umziehen, Stufe 2 (Lutz, 21.12.2026).
-- Jeder Bewohner braucht pro Stunde 8 Nahrung und 10 Wasser; bei Mangel arbeiten entsprechend weniger.
-- Umziehen: sofort, 25 % der Kosten der aktuellen Stufe.
-- Stufe 2: Öl, Seltene Erden, Plastik, Silizium. Öl lagert wie Gas im Tank. Regeln siehe docs/testversion.md.

insert into public.gebaeude_typen
  (id, name, reihenfolge, baubar, kosten, erzeugt, verbraucht, energie, arbeiter, bewohner, lagerplatz, gasplatz, freischaltung, braucht_vorkommen) values
  ('oelbohrturm',     'Ölbohrturm',          17, true, '{"Ferrit":500,"Gestein":300,"Stahl":50}',             '{"Öl":120}',            '{}',                    -40, 6, 0, 0, 0, '{"typ":"gasfoerderung","stufe":3}', 'Öl'),
  ('seltene_erden_mine','Seltene-Erden-Mine', 18, true, '{"Ferrit":600,"Gestein":300,"Stahl":50}',            '{"Seltene Erden":60}',  '{}',                    -50, 8, 0, 0, 0, '{"typ":"quarzitbohrer","stufe":5}', 'Seltene Erden'),
  ('kunststoffwerk',  'Kunststoffwerk',      19, true, '{"Ferrit":400,"Gestein":200,"Stahl":50,"Beton":50}', '{"Plastik":50}',        '{"Öl":100,"Kohle":25}', -50, 6, 0, 0, 0, '{"typ":"oelbohrturm","stufe":1}', null),
  ('siliziumschmelze','Siliziumschmelze',    20, true, '{"Ferrit":400,"Gestein":200,"Stahl":50}',             '{"Silizium":40}',       '{"Quarzit":100}',       -80, 6, 0, 0, 0, '{"typ":"glashuette","stufe":3}', null),
  ('solaranlage',     'Solaranlage',         21, true, '{"Ferrit":200,"Glas":50,"Silizium":30}',              '{}',                    '{}',                     60, 1, 0, 0, 0, '{"typ":"siliziumschmelze","stufe":1}', null),
  ('geothermie',      'Geothermiekraftwerk', 22, true, '{"Ferrit":600,"Stahl":100,"Beton":300}',              '{}',                    '{}',                    250, 4, 0, 0, 0, '{"typ":"gaskraftwerk","stufe":3}', null);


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
  end
$$;

create or replace function public._vorkommen_verteilen(p_user uuid, p_von int, p_bis int, p_je int) returns void
language plpgsql set search_path = '' as $$
declare roh text; anzahl int;
begin
  for roh in select jsonb_array_elements_text(public._regel('vorkommen_rohstoffe')) loop
    anzahl := case when public._regel('vorkommen_selten') ? roh then greatest(1, p_je / 2) else p_je end;
    insert into public.vorkommen (user_id, q, r, rohstoff)
      select p_user, a.q, b.r, roh
      from generate_series(-p_bis, p_bis) as a(q), generate_series(-p_bis, p_bis) as b(r)
      where (abs(a.q) + abs(b.r) + abs(a.q + b.r)) / 2 between greatest(p_von, 1) and p_bis
        and not exists (select 1 from public.vorkommen v where v.user_id = p_user and v.q = a.q and v.r = b.r)
      order by random()
      limit anzahl;
  end loop;
end $$;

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
  bedarf jsonb := public._regel('verbrauch_pro_bewohner'); versorgung float8 := 1;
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
    'lagerplatz', lager, 'gasplatz', gas, 'versorgung', versorgung, 'leistung', effs);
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

    update public.spielstaende set vorrat = v, spielzeit = tn where user_id = p_user;
    perform public._auftraege_abschliessen(p_user, tn);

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
        'braucht_vorkommen', t.braucht_vorkommen) order by t.reihenfolge)
      from public.gebaeude_typen t where t.baubar))
  from public.spielstaende s where s.user_id = p_user
$$;

-- Umziehen: sofort auf eine freie Kachel, 25 % der Kosten der aktuellen Stufe.
create function public.spiel_umziehen(p_gebaeude bigint, p_q int, p_r int) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare u uuid := auth.uid(); st record; g record;
begin
  perform public._aktualisieren(u);
  select * into st from public.spielstaende where user_id = u;
  select g2.*, t.braucht_vorkommen into g from public.gebaeude g2 join public.gebaeude_typen t on t.id = g2.typ
    where g2.id = p_gebaeude and g2.user_id = u;
  if not found then raise exception 'Gebäude nicht gefunden'; end if;
  if g.typ = 'arche' then raise exception 'Die Arche kann nicht umziehen.'; end if;
  if g.stufe < 1 then raise exception 'Das Gebäude ist noch nicht fertig.'; end if;
  if exists (select 1 from public.bauauftraege where gebaeude_id = g.id) then
    raise exception 'Bitte zuerst die Bauaufträge für dieses Gebäude abbrechen.';
  end if;
  if (abs(p_q) + abs(p_r) + abs(p_q + p_r)) / 2 > st.ringe then
    raise exception 'Diese Kachel ist noch nicht bebaubar';
  end if;
  if exists (select 1 from public.gebaeude where user_id = u and q = p_q and r = p_r) then
    raise exception 'Kachel ist schon belegt';
  end if;
  if g.braucht_vorkommen is not null and not exists (
       select 1 from public.vorkommen v where v.user_id = u and v.q = p_q and v.r = p_r and v.rohstoff = g.braucht_vorkommen) then
    raise exception 'Dieses Gebäude geht nur auf ein %-Feld.', g.braucht_vorkommen;
  end if;
  perform public._bezahlen(u, (
    select jsonb_object_agg(key, round(value::numeric * (public._regel('umzug_kosten'))::text::numeric))
    from jsonb_each_text(public._kosten(g.typ, g.stufe))));
  update public.gebaeude set q = p_q, r = p_r where id = g.id;
  return public._stand(u);
end $$;

-- Öl- und Seltene-Erden-Felder für bestehende Spielstände: je 1 in den ersten 3 Ringen, je 1 pro weiterem Ring
do $$
declare s record; roh text;
begin
  for s in select user_id, ringe from public.spielstaende loop
    foreach roh in array array['Öl', 'Seltene Erden'] loop
      insert into public.vorkommen (user_id, q, r, rohstoff)
        select s.user_id, a.q, b.r, roh
        from generate_series(-3, 3) as a(q), generate_series(-3, 3) as b(r)
        where (abs(a.q) + abs(b.r) + abs(a.q + b.r)) / 2 between 1 and 3
          and not exists (select 1 from public.vorkommen v where v.user_id = s.user_id and v.q = a.q and v.r = b.r)
          and not exists (select 1 from public.gebaeude g where g.user_id = s.user_id and g.q = a.q and g.r = b.r)
        order by random() limit 1;
      if s.ringe > 3 then
        insert into public.vorkommen (user_id, q, r, rohstoff)
          select s.user_id, a.q, b.r, roh
          from generate_series(-s.ringe, s.ringe) as a(q), generate_series(-s.ringe, s.ringe) as b(r)
          where (abs(a.q) + abs(b.r) + abs(a.q + b.r)) / 2 between 4 and s.ringe
            and not exists (select 1 from public.vorkommen v where v.user_id = s.user_id and v.q = a.q and v.r = b.r)
            and not exists (select 1 from public.gebaeude g where g.user_id = s.user_id and g.q = a.q and g.r = b.r)
          order by random() limit (s.ringe - 3);
      end if;
    end loop;
  end loop;
end $$;

revoke execute on all functions in schema public from public, anon, authenticated;
grant execute on function public.spiel_laden(), public.spiel_bauen(text, int, int),
  public.spiel_ausbauen(bigint), public.spiel_zeitfaktor(int), public.spiel_neustart(),
  public.spiel_abbrechen(bigint), public.spiel_abreissen(bigint), public.spiel_prioritaet(bigint, int),
  public.spiel_umziehen(bigint, int, int)
  to authenticated;
