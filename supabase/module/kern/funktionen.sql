-- Modul kern: Funktionen und ihre Rechte.
-- Aktueller Stand. Bei Änderungen diese Datei anpassen UND eine Migration anlegen;
-- die Prüfung module_pruefen.sh stellt sicher, dass beides dasselbe ergibt.

CREATE FUNCTION public._aktualisieren(p_user uuid) RETURNS void
    LANGUAGE plpgsql
    SET search_path TO ''
    AS $$
declare st record;
begin
  if p_user is null then raise exception 'Nicht eingeloggt'; end if;
  insert into public.spielstaende (user_id, vorrat, spieler) values (p_user, public._regel('startvorrat'), public._spieler(p_user))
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

CREATE FUNCTION public._alle_aktualisieren(p_spieler uuid) RETURNS void
    LANGUAGE plpgsql
    SET search_path TO ''
    AS $$
declare o uuid;
begin
  foreach o in array public._siedlungen(p_spieler) loop
    perform public._aktualisieren(o);
  end loop;
end $$;

CREATE FUNCTION public._bauzeit(n integer) RETURNS double precision
    LANGUAGE plpgsql IMMUTABLE
    SET search_path TO ''
    AS $$
declare t double precision := 35; k int;
begin
  for k in 2..n loop
    t := t * (1.4 + 0.27 * (1 - power(0.8, k - 2)));
  end loop;
  return t;
end $$;

CREATE FUNCTION public._bezahlen(p_user uuid, p_kosten jsonb) RETURNS void
    LANGUAGE plpgsql
    SET search_path TO ''
    AS $$
declare v jsonb; kv record;
begin
  select vorrat into v from public.spielstaende where user_id = p_user for update;
  for kv in select key, value::float8 as menge from jsonb_each_text(p_kosten) loop
    if coalesce((v->>kv.key)::float8, 0) < kv.menge then
      raise exception 'Nicht genug %', kv.key;
    end if;
    v := v || jsonb_build_object(kv.key, (v->>kv.key)::float8 - kv.menge);
  end loop;
  update public.spielstaende set vorrat = v where user_id = p_user;
end $$;

CREATE FUNCTION public._bilanz(p_user uuid, p_vorrat jsonb) RETURNS jsonb
    LANGUAGE plpgsql STABLE
    SET search_path TO ''
    AS $$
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
  -- Umwelt
  u_aus float8 := 0; u_wert float8; u_st jsonb; u_bonus float8; u_arbeit float8; u_ertrag float8;
  u_ertrag_geb jsonb := public._regel('umwelt_ertrag_gebaeude'); u_nb jsonb := public._regel('umwelt_nachbar');
  u_nachbarn int := 0; nb_malus boolean;
  -- Leistung (manuell gedrosselt) und Aufträge, die Arbeiter und Energie brauchen
  lf float8; w_rest float8; e_rest float8; a record; a_arb float8 := 0; a_en float8 := 0;
  -- Erkundungstrupps unterwegs: ihre Arbeitskräfte fehlen in der Siedlung
  reise_arb float8 := case when p_user = public._expeditionsort(public._spieler(p_user)) then
                      (select count(*) from public.expeditionen ex where ex.user_id = public._spieler(p_user) and not ex.abgeschlossen)
                      * (public._kontinent_regel('reise_arbeiter'))::text::float8 else 0 end;
  -- Transporter unterwegs: binden Arbeiter und Energie der Startsiedlung
  tr_n float8 := (select count(*) from public.transporte tr where tr.user_id = p_user and not tr.frei);
  tr_arb float8 := tr_n * (public._kontinent_regel('transport_arbeiter'))::text::float8;
  tr_en float8 := tr_n * (public._kontinent_regel('transport_energie'))::text::float8;
  -- Schwerpunkt und reiche Lage der Siedlung
  sp_art text := public._schwerpunkt_aktiv(p_user);
  sp_typen jsonb := coalesce(public._kontinent_regel('schwerpunkte')->sp_art, '[]');
  sp_bonus float8 := (public._kontinent_regel('schwerpunkt_bonus'))::text::float8;
  reich text := public._ort_reich(p_user);
  reich_bonus float8 := (public._kontinent_regel('lage_bonus'))::text::float8;
  -- Strom und Wege (Trassen und Wege)
  netz jsonb := public._netz(p_user); an float8; wb float8; ohne bigint[] := '{}';
  f_aktiv bigint[] := '{}'; f_pause bigint[] := '{}'; e_aktiv bigint[] := '{}'; e_pause bigint[] := '{}';
begin
  -- Umweltbelastung der Siedlung: Ausstoß aller fertigen Gebäude minus Selbstreinigung der Natur (fester Wert, wie Energie)
  select coalesce(sum((public._werte(g2.typ, g2.stufe)->>'umwelt')::float8 * g2.leistung / 100.0), 0) into u_aus
    from public.gebaeude g2 where g2.user_id = p_user and g2.stufe >= 1
      and (not (netz->>'aktiv')::boolean or g2.typ = 'arche' or (netz->'strom') ? (g2.q || ',' || g2.r));
  u_aus := u_aus * greatest(0, 1 - (public._regel('forschung_bonus'))::text::float8 * public._forschung_stufe(p_user, 'U1'));
  u_wert := greatest(0, u_aus - (public._regel('umwelt_natur'))::text::float8);
  select s into u_st from jsonb_array_elements(public._regel('umwelt_stufen')) s
    where (s->>'ab')::float8 <= u_wert order by (s->>'ab')::float8 desc limit 1;
  u_bonus := (u_st->>'bonus')::float8; u_arbeit := (u_st->>'arbeit')::float8; u_ertrag := (u_st->>'ertrag')::float8;

  for g in select g2.id, g2.typ, g2.stufe, g2.prioritaet, g2.q, g2.r, g2.leistung, t.braucht_vorkommen
           from public.gebaeude g2
           join public.gebaeude_typen t on t.id = g2.typ
           where g2.user_id = p_user and g2.stufe >= 1 order by g2.id loop
    w := public._werte(g.typ, g.stufe);
    lf := g.leistung / 100.0;   -- manuell gedrosselt: Produktion, Verbrauch, Arbeiter und Energie sinken gleich stark
    -- Ohne Strom steht das Gebäude still: nichts wirkt
    an := case when not (netz->>'aktiv')::boolean or g.typ = 'arche' or (netz->'strom') ? (g.q || ',' || g.r) then 1 else 0 end;
    if an = 0 then ohne := ohne || g.id; end if;
    lf := lf * an;
    -- Verbundener Weg daneben: Produktion und Forschung besser
    wb := coalesce((netz->'bonus'->>(g.q || ',' || g.r))::float8, 0);
    nb := nb + 1;
    ids := ids || g.id;
    pri := pri || g.prioritaet::int;
    en  := en  || lf * case when (w->>'energie')::float8 < 0 then (w->>'energie')::float8 * f_netz
                       else (w->>'energie')::float8 * (1 + u_bonus) end;
    -- Nachbarschaft: Wohngebäude direkt neben einem Kohlekraftwerk hat weniger Bewohner
    nb_malus := g.typ = u_nb->>'ziel' and exists (select 1 from public.gebaeude n2 where n2.user_id = p_user
      and n2.typ = u_nb->>'quelle' and n2.stufe >= 1
      and (abs(n2.q - g.q) + abs(n2.r - g.r) + abs(n2.q + n2.r - g.q - g.r)) / 2 = 1);
    if nb_malus then u_nachbarn := u_nachbarn + 1; end if;
    arb := arb || (w->>'arbeiter')::float8 * lf;
    bew := bew + an * (w->>'bewohner')::float8 * case when g.typ = 'wohngebaeude' then f_wohn else 1 end
                 * case when nb_malus then 1 - (u_nb->>'malus')::float8 else 1 end;
    pkt := pkt || case when g.typ = any(labore) then 10 * power(1.32, g.stufe - 1) * lf * (1 + wb) else 0 end;
    arb_sum := arb_sum + (w->>'arbeiter')::float8 * lf;
    arb_t[g.prioritaet] := arb_t[g.prioritaet] + (w->>'arbeiter')::float8 * lf;
    lager := lager + an * (w->>'lagerplatz')::float8;
    gas := gas + an * (w->>'gasplatz')::float8;
    for k in 1..nr loop
      mult := 1;
      if grund_roh ? res[k] then mult := f_berg; end if;
      if g.typ = 'treibhaus' and res[k] = 'Nahrung' then mult := 1 + fb * f_agrar; end if;
      mult := mult * (1 + u_bonus) * case when u_ertrag_geb ? g.typ then 1 - u_ertrag else 1 end;
      if sp_typen ? g.typ then mult := mult * (1 + sp_bonus); end if;
      if reich = res[k] then mult := mult * (1 + reich_bonus); end if;
      mult := mult * (1 + wb);
      erz := erz || case when w->'erzeugt' ? res[k] then (w->'erzeugt'->>res[k])::float8 * mult * lf
                    * case when gehalt_roh ? res[k] and g.braucht_vorkommen is null
                           then public._gehalt(p_user, g.q, g.r, res[k]) else 1 end
                    else 0 end;
      ver := ver || coalesce((w->'verbraucht'->>res[k])::float8, 0) * lf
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
    wr_t := array[1,1,1]; rest := greatest(0, bew * versorgung * (1 - u_arbeit) - reise_arb - tr_arb);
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
    er_t := array[1,1,1]; rest := greatest(0, e_prod - tr_en);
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

  -- Laufende Forschungen und Erkundungen bekommen, was die Gebäude übrig lassen (alles oder nichts, in Startreihenfolge).
  -- Reicht es nicht, pausieren sie.
  w_rest := bew * versorgung * (1 - u_arbeit) - reise_arb - tr_arb;
  for p in 1..3 loop w_rest := w_rest - arb_t[p] * wr_t[p]; end loop;
  e_rest := e_prod - tr_en;
  for p in 1..3 loop e_rest := e_rest - ed_t[p] * er_t[p]; end loop;
  w_rest := greatest(0, w_rest); e_rest := greatest(0, e_rest);
  for a in select x.art, x.id, x.b from (
      select 'f' as art, fa.id, fa.start, public._forschung_bedarf(fa.forschung, fa.ziel_stufe) as b
        from public.forschungsauftraege fa where fa.user_id = p_user and fa.start is not null
      union all
      select 'e', ea.id, ea.start, public._regel('erkundung_bedarf')
        from public.erkundungen ea where ea.user_id = p_user and ea.start is not null) x
    order by x.start, x.art, x.id loop
    if (a.b->>'arbeiter')::float8 <= w_rest + 1e-9 and (a.b->>'energie')::float8 * f_netz <= e_rest + 1e-9 then
      w_rest := w_rest - (a.b->>'arbeiter')::float8; e_rest := e_rest - (a.b->>'energie')::float8 * f_netz;
      a_arb := a_arb + (a.b->>'arbeiter')::float8; a_en := a_en + (a.b->>'energie')::float8 * f_netz;
      if a.art = 'f' then f_aktiv := f_aktiv || a.id; else e_aktiv := e_aktiv || a.id; end if;
    else
      if a.art = 'f' then f_pause := f_pause || a.id; else e_pause := e_pause || a.id; end if;
    end if;
  end loop;

  for k in 1..nr loop
    erz_j := erz_j || jsonb_build_object(res[k], prod[k]);
    ver_j := ver_j || jsonb_build_object(res[k], dem[k] * inp[k]);
    raten := raten || jsonb_build_object(res[k], prod[k] - dem[k] * inp[k]);
  end loop;

  return jsonb_build_object(
    'raten', raten, 'erzeugt', erz_j, 'verbraucht', ver_j,
    'energie_erzeugt', e_prod, 'energie_bedarf', e_bed + a_en + tr_en,
    'energie_anteil', case when e_bed <= 0 then 1 else least(1, e_prod / e_bed) end,
    'bewohner', bew, 'arbeiter_bedarf', arb_sum + a_arb + reise_arb + tr_arb, 'reise_arbeiter', reise_arb,
    'transport_bedarf', jsonb_build_object('arbeiter', tr_arb, 'energie', tr_en),
    'auftraege_bedarf', jsonb_build_object('arbeiter', a_arb, 'energie', a_en),
    'frei', jsonb_build_object('arbeiter', w_rest, 'energie', e_rest),
    'forschung_aktiv', to_jsonb(f_aktiv), 'forschung_pausiert', to_jsonb(f_pause),
    'erkundung_aktiv', to_jsonb(e_aktiv), 'erkundung_pausiert', to_jsonb(e_pause),
    'arbeiter_anteil', case when arb_sum <= 0 then 1 else least(1, bew / arb_sum) end,
    'lagerplatz', lager, 'gasplatz', gas, 'versorgung', versorgung, 'leistung', effs,
    'forschung_rate', f_rate, 'ohne_strom', to_jsonb(ohne),
    'umwelt', jsonb_build_object('wert', u_wert, 'ausstoss', u_aus, 'natur', public._regel('umwelt_natur'),
      'stufe', u_st, 'nachbarn', u_nachbarn));
end $$;

CREATE FUNCTION public._feld_abstand(p_x integer, p_y integer) RETURNS integer
    LANGUAGE sql IMMUTABLE
    SET search_path TO ''
    AS $$ select (abs(p_x) + abs(p_y) + abs(p_x + p_y)) / 2 $$;

CREATE FUNCTION public._fortschreiben(p_user uuid, p_bis double precision) RETURNS void
    LANGUAGE plpgsql
    SET search_path TO ''
    AS $$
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
    -- Transporte: Ankunft hier, Rückkehr hierher, fällige Routen von hier
    select min(x) into te from (
      select min(ankunft) x from public.transporte where ort_nach = p_user and not geliefert
      union all select min(zurueck) from public.transporte where user_id = p_user and not frei
      union all select min(naechste) from public.routen where user_id = p_user) z;
    if te is not null then tn := least(tn, greatest(te, t)); end if;
    -- Ende einer Schwerpunkt-Umstellung
    select schwerpunkt_ab into te from public.spielstaende where user_id = p_user and schwerpunkt_ab > t;
    if te is not null then tn := least(tn, te); end if;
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
    perform public._transporte_abschliessen(p_user, tn);

    exit when tn >= p_bis or runde > 5000;
  end loop;
end $$;

CREATE FUNCTION public._gutschreiben(p_user uuid, p_menge jsonb) RETURNS void
    LANGUAGE plpgsql
    SET search_path TO ''
    AS $$
declare v jsonb; kv record;
begin
  select vorrat into v from public.spielstaende where user_id = p_user for update;
  for kv in select key, value::float8 as menge from jsonb_each_text(p_menge) loop
    v := v || jsonb_build_object(kv.key, coalesce((v->>kv.key)::float8, 0) + kv.menge);
  end loop;
  update public.spielstaende set vorrat = v where user_id = p_user;
end $$;

CREATE FUNCTION public._kosten(p_typ text, n integer) RETURNS jsonb
    LANGUAGE sql STABLE
    SET search_path TO ''
    AS $$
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

CREATE FUNCTION public._ort() RETURNS uuid
    LANGUAGE sql STABLE
    SET search_path TO ''
    AS $$
  select coalesce((select w.ort from public.spieler_wahl w where w.user_id = auth.uid()
                   and w.ort = any(public._siedlungen(auth.uid()))), auth.uid())
$$;

CREATE FUNCTION public._regel(p_name text) RETURNS jsonb
    LANGUAGE sql IMMUTABLE
    SET search_path TO ''
    AS $$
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
    -- Forschung und Erkundung brauchen Arbeiter und Energie, solange sie laufen (Lutz, 22.12.2026)
    when 'forschung_bedarf' then '[{"arbeiter":5,"energie":20},{"arbeiter":10,"energie":40},{"arbeiter":20,"energie":80},{"arbeiter":40,"energie":160}]'::jsonb
    when 'forschung_bedarf_stufen' then '[1,3,6,10]'::jsonb   -- Forschungen mit Stufen: Stufe n zählt wie die Baum-Stufe mit Laborstufe n
    when 'erkundung_bedarf' then '{"arbeiter":3,"energie":10}'::jsonb
    when 'erkundung_kosten_faktor' then '1.2'::jsonb  -- je Ring hinter Ring 5: 20 % teurer
    when 'leistung_stufen' then '[0,25,50,75,100]'::jsonb
    when 'umwelt_nachbar' then '{"quelle":"kohlekraftwerk","ziel":"wohngebaeude","malus":0.2}'::jsonb
  end
$$;

CREATE FUNCTION public._spieler(p_ort uuid) RETURNS uuid
    LANGUAGE sql STABLE
    SET search_path TO ''
    AS $$
  select coalesce((select s.user_id from public.siedlungen s where s.id = p_ort), p_ort)
$$;

CREATE FUNCTION public._stand(p_user uuid) RETURNS jsonb
    LANGUAGE sql STABLE
    SET search_path TO ''
    AS $$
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
    'logistik', public._logistik_stand(p_user),
    'schwerpunkt', public._schwerpunkt_stand(p_user),
    'netz', public._netz_stand(p_user),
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

CREATE FUNCTION public._umkreis(p_q integer, p_r integer, p_d integer) RETURNS text[]
    LANGUAGE sql IMMUTABLE
    SET search_path TO ''
    AS $$
  select array(select (p_q + a.dq) || ',' || (p_r + b.dr) from generate_series(-p_d, p_d) a(dq), generate_series(-p_d, p_d) b(dr)
               where (abs(a.dq) + abs(b.dr) + abs(a.dq + b.dr)) / 2 <= p_d)
$$;

CREATE FUNCTION public._werte(p_typ text, n integer) RETURNS jsonb
    LANGUAGE sql STABLE
    SET search_path TO ''
    AS $$
  select jsonb_build_object(
    'erzeugt',    (select coalesce(jsonb_object_agg(key, value::float8 * power(1.32, n - 1)), '{}') from jsonb_each_text(t.erzeugt)),
    'verbraucht', (select coalesce(jsonb_object_agg(key, value::float8 * power(1.32, n - 1)), '{}') from jsonb_each_text(t.verbraucht)),
    'energie',    t.energie  * power(1.32, n - 1),
    'arbeiter',   round(t.arbeiter * power(1.2, n - 1)),
    'bewohner',   round(t.bewohner * power(1.32, n - 1)),
    'lagerplatz', case when t.id = 'arche' then t.lagerplatz else round(t.lagerplatz * power(1.5, n - 1)) end,
    'gasplatz',   round(t.gasplatz * power(1.5, n - 1)),
    'umwelt',     t.umwelt * power(1.32, n - 1))
  from public.gebaeude_typen t where t.id = p_typ
$$;

CREATE FUNCTION public.spiel_laden() RETURNS jsonb
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO ''
    AS $$
begin
  perform public._alle_aktualisieren(public._spieler(public._ort()));
  return public._stand(public._ort());
end $$;

CREATE FUNCTION public.spiel_neustart() RETURNS jsonb
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO ''
    AS $$
begin
  if auth.uid() is null then raise exception 'Nicht eingeloggt'; end if;
  -- Weitere Siedlungen zuerst (ihre Spielstände), dann die Hauptsiedlung
  delete from public.bauauftraege where user_id in (select id from public.siedlungen where user_id = auth.uid());
  delete from public.forschungsauftraege where user_id in (select id from public.siedlungen where user_id = auth.uid());
  delete from public.erkundungen where user_id in (select id from public.siedlungen where user_id = auth.uid());
  delete from public.erkundet where user_id in (select id from public.siedlungen where user_id = auth.uid());
  delete from public.vorkommen where user_id in (select id from public.siedlungen where user_id = auth.uid());
  delete from public.gebaeude where user_id in (select id from public.siedlungen where user_id = auth.uid());
  delete from public.orte where user_id in (select id from public.siedlungen where user_id = auth.uid());
  delete from public.spielstaende where user_id in (select id from public.siedlungen where user_id = auth.uid());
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

CREATE FUNCTION public.spiel_zeitfaktor(p_faktor integer) RETURNS jsonb
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO ''
    AS $$
begin
  -- Alle Siedlungen laufen mit demselben Zeitfaktor
  perform public._alle_aktualisieren(public._spieler(public._ort()));
  update public.spielstaende set zeitfaktor = p_faktor where user_id = any(public._siedlungen(public._spieler(public._ort())));
  return public._stand(public._ort());
end $$;


SET default_tablespace = '';

SET default_table_access_method = heap;

REVOKE ALL ON FUNCTION public._aktualisieren(p_user uuid) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._alle_aktualisieren(p_spieler uuid) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._bauzeit(n integer) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._bezahlen(p_user uuid, p_kosten jsonb) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._bilanz(p_user uuid, p_vorrat jsonb) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._feld_abstand(p_x integer, p_y integer) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._fortschreiben(p_user uuid, p_bis double precision) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._gutschreiben(p_user uuid, p_menge jsonb) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._kosten(p_typ text, n integer) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._ort() FROM PUBLIC;

REVOKE ALL ON FUNCTION public._regel(p_name text) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._spieler(p_ort uuid) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._stand(p_user uuid) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._umkreis(p_q integer, p_r integer, p_d integer) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._werte(p_typ text, n integer) FROM PUBLIC;

REVOKE ALL ON FUNCTION public.spiel_laden() FROM PUBLIC;
GRANT ALL ON FUNCTION public.spiel_laden() TO authenticated;

REVOKE ALL ON FUNCTION public.spiel_neustart() FROM PUBLIC;
GRANT ALL ON FUNCTION public.spiel_neustart() TO authenticated;

REVOKE ALL ON FUNCTION public.spiel_zeitfaktor(p_faktor integer) FROM PUBLIC;
GRANT ALL ON FUNCTION public.spiel_zeitfaktor(p_faktor integer) TO authenticated;
