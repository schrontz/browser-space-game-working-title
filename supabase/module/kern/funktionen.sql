-- Modul kern: Funktionen und ihre Rechte.
-- Aktueller Stand. Bei Änderungen diese Datei anpassen UND eine Migration anlegen;
-- die Prüfung module_pruefen.sh stellt sicher, dass beides dasselbe ergibt.

CREATE FUNCTION public._abzuege(p_user uuid) RETURNS jsonb
    LANGUAGE sql STABLE
    SET search_path TO ''
    AS $$
  -- Kern: Abzüge aller Module, in fester Reihenfolge. Neues Modul: eine Zeile ergänzen.
  select jsonb_build_array(
    public._abzug_kontinent(p_user),
    public._abzug_logistik(p_user))
$$;

CREATE FUNCTION public._aktualisieren(p_user uuid) RETURNS void
    LANGUAGE plpgsql
    SET search_path TO ''
    AS $$
  -- Kern: vor jedem Spielzug. Rechnet alle Siedlungen des Spielers bis jetzt weiter, p_user auf jeden Fall einmal.
begin
  if p_user is null then raise exception 'Nicht eingeloggt'; end if;
  if public._nachholen(public._spieler(p_user), array[p_user]) > 0 then
    raise exception 'Deine Siedlungen holen noch die Zeit seit deinem letzten Besuch nach. Bitte einen Moment warten.';
  end if;
end $$;

CREATE FUNCTION public._alle_aktualisieren(p_spieler uuid) RETURNS void
    LANGUAGE plpgsql
    SET search_path TO ''
    AS $$
  -- Kern: wie _aktualisieren, aber jede Siedlung wird auf jeden Fall einmal gerechnet
begin
  if public._nachholen(p_spieler, public._siedlungen(p_spieler)) > 0 then
    raise exception 'Deine Siedlungen holen noch die Zeit seit deinem letzten Besuch nach. Bitte einen Moment warten.';
  end if;
end $$;

CREATE FUNCTION public._auftraege(p_user uuid) RETURNS TABLE(modul text, id bigint, start double precision, bedarf jsonb)
    LANGUAGE sql STABLE
    SET search_path TO ''
    AS $$
  -- Kern: laufende Aufträge aller Module. Neues Modul: eine Zeile ergänzen.
  select 'forschung', * from public._auftrag_forschung(p_user)
  union all select 'erkundung', * from public._auftrag_erkundung(p_user)
$$;

CREATE FUNCTION public._auftraege_pausieren(p_bilanz jsonb, p_dauer double precision) RETURNS void
    LANGUAGE plpgsql
    SET search_path TO ''
    AS $$
  -- Kern: pausierte Aufträge aller Module um p_dauer verschieben. Neues Modul: eine Zeile ergänzen.
declare
  ids jsonb := p_bilanz->'auftraege_pausiert';
begin
  perform public._pause_forschung(array(select jsonb_array_elements_text(coalesce(ids->'forschung', '[]')))::bigint[], p_dauer);
  perform public._pause_erkundung(array(select jsonb_array_elements_text(coalesce(ids->'erkundung', '[]')))::bigint[], p_dauer);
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

CREATE FUNCTION public._basis(p_ort uuid) RETURNS jsonb
    LANGUAGE plpgsql STABLE
    SET search_path TO ''
    AS $$
  -- Kern: teure Zwischenwerte der Siedlung, wenn möglich aus dem Zwischenspeicher. Er zählt nur, wenn sein Fingerabdruck
  -- noch passt; sonst wird neu gerechnet. Gespeichert wird in _basis_merken.
declare neu text := public._basis_abdruck(p_ort); b jsonb;
begin
  select basis into b from public.bilanz_basis where ort = p_ort and abdruck = neu;
  return coalesce(b, public._basis_rechnen(p_ort));
end $$;

CREATE FUNCTION public._basis_abdruck(p_ort uuid) RETURNS text
    LANGUAGE sql STABLE
    SET search_path TO ''
    AS $$
  -- Kern: Fingerabdruck von allem, wovon _basis_rechnen abhängt. Ändert sich etwas davon, gilt der Zwischenspeicher nicht mehr.
  -- Liest ein Modul in _kontext_, _mod_ oder beim Forschungslimit eine neue Tabelle, gehört sie hier dazu.
  -- Der Prüfstand (tests/pruefstand/basis.sh) meldet, wenn eine fehlt.
  with sp as (select public._spieler(p_ort) as id)
  select md5(row(
    (select string_agg(g::text, ';' order by g.id) from public.gebaeude g where g.user_id = p_ort),
    (select string_agg(n::text, ';' order by n.q, n.r) from public.netz n where n.user_id = p_ort),
    (select string_agg(v::text, ';' order by v.q, v.r) from public.vorkommen v where v.user_id = p_ort),
    -- Der Schwerpunkt wirkt ab einem Zeitpunkt, auch wenn niemand etwas baut
    'schwerpunkt ' || coalesce(public._schwerpunkt_aktiv(p_ort), '-'),
    -- Von Forschungsaufträgen zählt nur, was in der Liste steht, nicht die Restzeit (sie verschiebt sich bei Pausen)
    (select string_agg(a.forschung || a.ziel_stufe, ';' order by a.id) from public.forschungsauftraege a where a.user_id = p_ort),
    (select string_agg(f::text, ';' order by f.forschung) from public.forschungen f, sp where f.user_id = sp.id),
    (select string_agg(s::text, ';' order by s.id) from public.siedlungen s, sp where s.user_id = sp.id),
    (select string_agg(o::text, ';' order by o.user_id) from public.orte o, sp where o.user_id in (p_ort, sp.id)),
    (select string_agg(f::text, ';' order by f.nr) from public.planet_funde f, sp where f.user_id = sp.id),
    -- „Alte Sprache“ taucht mit dem ersten lückenhaften Fund auf und zählt dann beim Punktevorrat mit
    public._lore_forschung_offen(p_ort, 'K8'),
    -- Spielwerte, Typen und die Funktionen selbst: Eine Migration macht alle Zwischenstände ungültig
    (select md5(string_agg(r::text, ';' order by r.bereich, r.name)) from public.regeln r),
    (select md5(string_agg(t::text, ';' order by t.id)) from public.gebaeude_typen t),
    (select md5(string_agg(t::text, ';' order by t.id)) from public.forschung_typen t),
    (select md5(string_agg(p.oid || ':' || p.xmin, ';' order by p.oid)) from pg_catalog.pg_proc p
       where p.pronamespace = 'public'::regnamespace))::text)
$$;

CREATE FUNCTION public._basis_merken(p_ort uuid) RETURNS jsonb
    LANGUAGE plpgsql
    SET search_path TO ''
    AS $$
  -- Kern: wie _basis, legt neu gerechnete Werte aber in den Zwischenspeicher. Läuft vor jedem Zeitabschnitt.
declare neu text := public._basis_abdruck(p_ort); b jsonb;
begin
  select basis into b from public.bilanz_basis where ort = p_ort and abdruck = neu;
  if b is null then
    b := public._basis_rechnen(p_ort);
    insert into public.bilanz_basis (ort, abdruck, basis) values (p_ort, neu, b)
      on conflict (ort) do update set abdruck = excluded.abdruck, basis = excluded.basis;
  end if;
  return b;
end $$;

CREATE FUNCTION public._basis_rechnen(p_ort uuid) RETURNS jsonb
    LANGUAGE plpgsql STABLE
    SET search_path TO ''
    AS $$
  -- Kern: alles für die Bilanz, was nur von Gebäuden, Netz, Forschung und Lage abhängt, nicht vom Vorrat. _bilanz verteilt
  -- damit Arbeiter, Energie und Rohstoffe. Listen haben einen Eintrag je Gebäude (ids), erz und ver je Gebäude und Rohstoff.
declare
  res text[] := array(select jsonb_array_elements_text(public._regel('rohstoffe')));
  g record; w jsonb; k int; mult float8;
  ids bigint[] := '{}'; en float8[] := '{}'; arb float8[] := '{}'; pri int[] := '{}';
  erz float8[] := '{}'; ver float8[] := '{}';
  bew float8 := 0; arb_sum float8 := 0; lager float8 := 0; gas float8 := 0; arb_t float8[] := array[0,0,0];
  -- Forschungspunkte der Labore
  labore text[] := array(select distinct labor from public.forschung_typen); pkt float8[] := '{}';
  -- Zwischenergebnisse der Module (Kontext) und ihre Faktoren (Modifikatoren): Schlüssel 'gebäude|wert|rohstoff', * = alle
  kontext jsonb := public._kontext(p_ort); mods jsonb := '{}'; m record; mk text;
  lf float8;
  -- Stillstehende Gebäude (Faktor 0 auf „alle“, z. B. ohne Strom)
  an float8; ohne bigint[] := '{}';
begin
  for m in select * from public._modifikatoren(p_ort, kontext) loop
    mk := coalesce(m.gebaeude_id::text, '*') || '|' || m.wert || '|' || coalesce(m.rohstoff, '*');
    mods := mods || jsonb_build_object(mk, coalesce((mods->>mk)::float8, 1) * m.faktor);
  end loop;

  for g in select g2.id, g2.typ, g2.stufe, g2.prioritaet, g2.q, g2.r, g2.leistung, t.braucht_vorkommen
           from public.gebaeude g2
           join public.gebaeude_typen t on t.id = g2.typ
           where g2.user_id = p_ort and g2.stufe >= 1 order by g2.id loop
    w := public._werte(g.typ, g.stufe);
    lf := g.leistung / 100.0;   -- manuell gedrosselt: Produktion, Verbrauch, Arbeiter und Energie sinken gleich stark
    -- Faktor 0 auf „alle“ (z. B. ohne Strom): Das Gebäude steht still, nichts wirkt
    an := public._faktor(mods, g.id, 'alle');
    if an = 0 then ohne := ohne || g.id; end if;
    lf := lf * an;
    ids := ids || g.id;
    pri := pri || g.prioritaet::int;
    en  := en  || lf * case when (w->>'energie')::float8 < 0 then (w->>'energie')::float8 * public._faktor(mods, g.id, 'energie_minus')
                       else (w->>'energie')::float8 * public._faktor(mods, g.id, 'energie_plus') end;
    mult := (w->>'arbeiter')::float8 * lf * public._faktor(mods, g.id, 'arbeiter');
    arb := arb || mult;
    bew := bew + an * (w->>'bewohner')::float8 * public._faktor(mods, g.id, 'bewohner');
    pkt := pkt || case when g.typ = any(labore) then 10 * power(1.32, g.stufe - 1) * lf * public._faktor(mods, g.id, 'forschung') else 0 end;
    arb_sum := arb_sum + mult;
    arb_t[g.prioritaet] := arb_t[g.prioritaet] + mult;
    mult := an * public._faktor(mods, g.id, 'lager');
    lager := lager + (w->>'lagerplatz')::float8 * mult;
    gas := gas + (w->>'gasplatz')::float8 * mult;
    for k in 1..array_length(res, 1) loop
      erz := erz || case when w->'erzeugt' ? res[k] then (w->'erzeugt'->>res[k])::float8
                    * public._faktor(mods, g.id, 'erzeugt', res[k]) * lf else 0 end;
      ver := ver || case when w->'verbraucht' ? res[k] then (w->'verbraucht'->>res[k])::float8 * lf
                    * public._faktor(mods, g.id, 'verbraucht', res[k]) else 0 end;
    end loop;
  end loop;

  return jsonb_build_object('kontext', kontext, 'ids', ids, 'prioritaet', pri, 'energie', en, 'arbeiter', arb, 'punkte', pkt,
    'erzeugt', erz, 'verbraucht', ver, 'ohne_strom', ohne, 'bewohner', bew, 'arbeiter_summe', arb_sum, 'arbeiter_prio', arb_t,
    'lagerplatz', lager, 'gasplatz', gas,
    'arbeitskraft', public._faktor(mods, null, 'arbeitskraft'), 'auftrag_energie', public._faktor(mods, null, 'energie_minus'),
    'vorrat_max', public._forschung_vorrat_max(p_ort));   -- so viele Forschungspunkte passen in den Vorrat
end $$;

CREATE FUNCTION public._bilanz(p_user uuid, p_vorrat jsonb) RETURNS jsonb
    LANGUAGE plpgsql STABLE
    SET search_path TO ''
    AS $$
declare
  res text[] := array(select jsonb_array_elements_text(public._regel('rohstoffe')));
  nr int := array_length(res, 1);
  -- Alles, was nicht vom Vorrat abhängt, meist aus dem Zwischenspeicher (Erklärung in _basis_rechnen)
  basis jsonb := public._basis(p_user);
  ids bigint[] := public._zahlen(basis->'ids'); en float8[] := public._zahlen(basis->'energie');
  arb float8[] := public._zahlen(basis->'arbeiter'); pri int[] := public._zahlen(basis->'prioritaet');
  erz float8[] := public._zahlen(basis->'erzeugt'); ver float8[] := public._zahlen(basis->'verbraucht');
  nb int := cardinality(ids); i int; k int; iter int; p int;
  bew float8 := (basis->>'bewohner')::float8; arb_sum float8 := (basis->>'arbeiter_summe')::float8; rest float8;
  arb_t float8[] := public._zahlen(basis->'arbeiter_prio'); wr_t float8[] := array[1,1,1];
  ed_t float8[]; er_t float8[];
  e_prod float8; e_bed float8; base float8; inpmin float8;
  prod float8[]; dem float8[]; inp float8[]; inp_neu float8[];
  bedarf jsonb := public._regel('verbrauch_pro_bewohner'); versorgung float8 := 1;
  effs jsonb := '{}'; raten jsonb := '{}'; erz_j jsonb := '{}'; ver_j jsonb := '{}';
  -- Forschungspunkte der Labore
  pkt float8[] := public._zahlen(basis->'punkte'); f_rate float8 := 0;
  f_arbeitskraft float8 := (basis->>'arbeitskraft')::float8; f_auftrag_en float8 := (basis->>'auftrag_energie')::float8;
  -- Aufträge, die Arbeiter und Energie brauchen
  w_rest float8; e_rest float8; a record; a_arb float8 := 0; a_en float8 := 0;
  -- Abzüge der Module: fest gebundene Arbeiter und Energie (z. B. Trupps und Transporter unterwegs)
  abzuege jsonb := public._abzuege(p_user); abz jsonb;
  abz_modul jsonb := '{}'; ges_arb float8; ges_en float8;
  -- Laufende Aufträge der Module (Forschung, Erkundung …), die Arbeiter und Energie brauchen: je Modul die ids
  aktiv jsonb := '{}'; pausiert jsonb := '{}';
begin
  for abz in select * from jsonb_array_elements(abzuege) loop
    abz_modul := abz_modul || jsonb_build_object(abz->>'modul', abz);
  end loop;

  inp := array_fill(1::float8, array[nr]);
  for iter in 1..10 loop
    -- Versorgung der Bewohner: Fehlt Nahrung oder Wasser, arbeiten entsprechend weniger
    versorgung := 1;
    for k in 1..nr loop
      if bedarf ? res[k] then versorgung := least(versorgung, inp[k]); end if;
    end loop;
    -- Arbeitskräfte nach Priorität verteilen
    wr_t := array[1,1,1]; rest := bew * versorgung * f_arbeitskraft;
    for abz in select * from jsonb_array_elements(abzuege) loop rest := rest - (abz->>'arbeiter')::float8; end loop;
    rest := greatest(0, rest);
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
    for abz in select * from jsonb_array_elements(abzuege) loop rest := rest - (abz->>'energie')::float8; end loop;
    rest := greatest(0, rest);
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
  w_rest := bew * versorgung * f_arbeitskraft;
  for abz in select * from jsonb_array_elements(abzuege) loop w_rest := w_rest - (abz->>'arbeiter')::float8; end loop;
  for p in 1..3 loop w_rest := w_rest - arb_t[p] * wr_t[p]; end loop;
  e_rest := e_prod;
  for abz in select * from jsonb_array_elements(abzuege) loop e_rest := e_rest - (abz->>'energie')::float8; end loop;
  for p in 1..3 loop e_rest := e_rest - ed_t[p] * er_t[p]; end loop;
  w_rest := greatest(0, w_rest); e_rest := greatest(0, e_rest);
  for a in select x.modul, x.id, x.bedarf as b from public._auftraege(p_user) x order by x.start, x.modul, x.id loop
    if (a.b->>'arbeiter')::float8 <= w_rest + 1e-9 and (a.b->>'energie')::float8 * f_auftrag_en <= e_rest + 1e-9 then
      w_rest := w_rest - (a.b->>'arbeiter')::float8; e_rest := e_rest - (a.b->>'energie')::float8 * f_auftrag_en;
      a_arb := a_arb + (a.b->>'arbeiter')::float8; a_en := a_en + (a.b->>'energie')::float8 * f_auftrag_en;
      aktiv := jsonb_set(aktiv, array[a.modul], coalesce(aktiv->a.modul, '[]') || to_jsonb(a.id));
    else
      pausiert := jsonb_set(pausiert, array[a.modul], coalesce(pausiert->a.modul, '[]') || to_jsonb(a.id));
    end if;
  end loop;

  for k in 1..nr loop
    erz_j := erz_j || jsonb_build_object(res[k], prod[k]);
    ver_j := ver_j || jsonb_build_object(res[k], dem[k] * inp[k]);
    raten := raten || jsonb_build_object(res[k], prod[k] - dem[k] * inp[k]);
  end loop;

  -- Gesamter Bedarf: Gebäude, Aufträge, dann die Abzüge der Module
  ges_arb := arb_sum + a_arb;
  for abz in select * from jsonb_array_elements(abzuege) loop ges_arb := ges_arb + (abz->>'arbeiter')::float8; end loop;
  ges_en := e_bed + a_en;
  for abz in select * from jsonb_array_elements(abzuege) loop ges_en := ges_en + (abz->>'energie')::float8; end loop;

  return jsonb_build_object(
    'raten', raten, 'erzeugt', erz_j, 'verbraucht', ver_j,
    'energie_erzeugt', e_prod, 'energie_bedarf', ges_en,
    'energie_anteil', case when e_bed <= 0 then 1 else least(1, e_prod / e_bed) end,
    'bewohner', bew, 'arbeiter_bedarf', ges_arb,
    'reise_arbeiter', coalesce((abz_modul->'kontinent'->>'arbeiter')::float8, 0),
    'transport_bedarf', jsonb_build_object('arbeiter', coalesce((abz_modul->'logistik'->>'arbeiter')::float8, 0),
                                           'energie', coalesce((abz_modul->'logistik'->>'energie')::float8, 0)),
    'abzuege', abzuege,
    'auftraege_bedarf', jsonb_build_object('arbeiter', a_arb, 'energie', a_en),
    'frei', jsonb_build_object('arbeiter', w_rest, 'energie', e_rest),
    'auftraege_aktiv', aktiv, 'auftraege_pausiert', pausiert,
    'forschung_aktiv', coalesce(aktiv->'forschung', '[]'), 'forschung_pausiert', coalesce(pausiert->'forschung', '[]'),
    'erkundung_aktiv', coalesce(aktiv->'erkundung', '[]'), 'erkundung_pausiert', coalesce(pausiert->'erkundung', '[]'),
    'arbeiter_anteil', case when arb_sum <= 0 then 1 else least(1, bew / arb_sum) end,
    'lagerplatz', basis->'lagerplatz', 'gasplatz', basis->'gasplatz', 'versorgung', versorgung, 'leistung', effs,
    'forschung_rate', f_rate, 'ohne_strom', basis->'ohne_strom')
    || public._bilanz_info(p_user, basis->'kontext');
end $$;

CREATE FUNCTION public._bilanz_info(p_ort uuid, p_kontext jsonb) RETURNS jsonb
    LANGUAGE sql STABLE
    SET search_path TO ''
    AS $$
  -- Kern: zusätzliche Felder der Module für die Bilanz. Neues Modul: eine Zeile ergänzen.
  select '{}'::jsonb
    || public._info_umwelt(p_ort, p_kontext)
$$;

CREATE FUNCTION public._ereignisse_abschliessen(p_user uuid, p_zeit double precision, p_bis double precision) RETURNS void
    LANGUAGE plpgsql
    SET search_path TO ''
    AS $$
  -- Kern: alle fälligen Ereignisse bis p_zeit abschließen. Neues Modul: eine Zeile ergänzen (Reihenfolge zählt).
begin
  perform public._planeten_abschliessen(p_user, p_zeit);  -- zuerst: Der Satellit rechnet mit der bisherigen Stufe der Fernerkundung
  perform public._auftraege_abschliessen(p_user, p_zeit);
  perform public._forschung_abschliessen(p_user, p_zeit);
  perform public._erkundung_abschliessen(p_user, p_zeit);
  perform public._expeditionen_abschliessen(p_user, p_zeit);
  perform public._kapseln_abschliessen(p_user, p_zeit, p_bis);
  perform public._transporte_abschliessen(p_user, p_zeit);
end $$;

CREATE FUNCTION public._faktor(p_mods jsonb, p_id bigint, p_wert text, p_roh text DEFAULT NULL::text) RETURNS double precision
    LANGUAGE sql IMMUTABLE
    SET search_path TO ''
    AS $$
  -- Kern: Produkt aller Faktoren, die zu diesem Gebäude, Wert und Rohstoff passen
  select coalesce((p_mods->>(p_id || '|' || p_wert || '|' || coalesce(p_roh, '*')))::float8, 1)
       * case when p_roh is null then 1 else coalesce((p_mods->>(p_id || '|' || p_wert || '|*'))::float8, 1) end
       * coalesce((p_mods->>('*|' || p_wert || '|' || coalesce(p_roh, '*')))::float8, 1)
       * case when p_roh is null then 1 else coalesce((p_mods->>('*|' || p_wert || '|*'))::float8, 1) end
$$;

CREATE FUNCTION public._feld_abstand(p_x integer, p_y integer) RETURNS integer
    LANGUAGE sql IMMUTABLE
    SET search_path TO ''
    AS $$ select (abs(p_x) + abs(p_y) + abs(p_x + p_y)) / 2 $$;

CREATE FUNCTION public._fortschreiben(p_user uuid, p_bis double precision) RETURNS void
    LANGUAGE plpgsql
    SET search_path TO ''
    AS $$
  -- Kern: genau einen Zeitabschnitt weiterrechnen, höchstens bis p_bis. Die Schleife darüber ist _nachholen.
declare
  res text[] := array(select jsonb_array_elements_text(public._regel('rohstoffe')));
  t float8; v jsonb; bil jsonb; cap float8; cap_lager float8; cap_gas float8; tn float8; te float8;
  rate float8; s float8; neu float8; k int;
  fp float8; fmax float8;
begin
  fmax := (public._basis_merken(p_user)->>'vorrat_max')::float8;
  select spielzeit, vorrat, forschungspunkte into t, v, fp from public.spielstaende where user_id = p_user for update;
  bil := public._bilanz(p_user, v);
  cap_lager := (bil->>'lagerplatz')::float8;
  cap_gas := (bil->>'gasplatz')::float8;
  -- Abschnitt endet beim nächsten Ereignis eines Moduls …
  tn := p_bis;
  te := public._naechstes_ereignis(p_user, t, bil);
  if te is not null then tn := least(tn, greatest(te, t)); end if;
  -- … oder wenn ein Lager leer oder voll wird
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
  if fp < fmax then fp := least(fmax, fp + (bil->>'forschung_rate')::float8 / 3600 * (tn - t)); end if;

  update public.spielstaende set vorrat = v, spielzeit = tn, forschungspunkte = fp where user_id = p_user;
  -- Pausierte Forschungen und Erkundungen (zu wenig Arbeiter oder Energie): ihre Zeit läuft nicht weiter
  if tn > t then
    perform public._auftraege_pausieren(bil, tn - t);
  end if;
  perform public._ereignisse_abschliessen(p_user, tn, p_bis);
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

CREATE FUNCTION public._kontext(p_ort uuid) RETURNS jsonb
    LANGUAGE plpgsql STABLE
    SET search_path TO ''
    AS $$
  -- Kern: Zwischenergebnisse der Module, je Modul einmal gerechnet. Neues Modul: eine Zeile ergänzen
  -- (Reihenfolge zählt: ein Modul sieht die Ergebnisse der Zeilen davor).
declare k jsonb := '{}';
begin
  k := k || jsonb_build_object('netz', public._kontext_netz(p_ort, k));
  k := k || jsonb_build_object('umwelt', public._kontext_umwelt(p_ort, k));
  return k;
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

CREATE FUNCTION public._modifikatoren(p_ort uuid, p_kontext jsonb) RETURNS TABLE(gebaeude_id bigint, wert text, rohstoff text, faktor double precision)
    LANGUAGE sql STABLE
    SET search_path TO ''
    AS $$
  -- Kern: Faktoren aller Module. Neues Modul: eine Zeile ergänzen.
  select * from public._mod_forschung(p_ort, p_kontext)
  union all select * from public._mod_umwelt(p_ort, p_kontext)
  union all select * from public._mod_siedlungen(p_ort, p_kontext)
  union all select * from public._mod_welt(p_ort, p_kontext)
  union all select * from public._mod_netz(p_ort, p_kontext)
$$;

CREATE FUNCTION public._nachholen(p_spieler uuid, p_mindestens uuid[]) RETURNS double precision
    LANGUAGE plpgsql
    SET search_path TO ''
    AS $$
  -- Kern: alle Siedlungen eines Spielers gemeinsam bis jetzt weiterrechnen. Gibt zurück, wie viele Spielsekunden noch
  -- fehlen (0 = fertig).
  -- * Zuerst den ganzen Spieler sperren: Gleichzeitige Anfragen warten hier und kommen sich nicht in die Quere.
  -- * Immer ist die Siedlung dran, deren Uhr am weitesten zurückliegt. So passieren Dinge zwischen Siedlungen
  --   (Transporte, Forschung) in der richtigen Reihenfolge.
  -- * Dauert es zu lange (Spielwert rechenzeit_max), hört die Funktion auf. Das Geschaffte bleibt gespeichert, und
  --   echtzeit zeigt, bis wohin gerechnet ist. Der nächste Aufruf macht dort weiter.
  -- Siedlungen in p_mindestens bekommen auch ohne vergangene Zeit einen Abschnitt.
declare
  orte uuid[]; o uuid; st record; ziele jsonb := '{}'; offen uuid[] := p_mindestens; fehlt float8 := 0;
  runde int := 0; anfang float8; schluss timestamptz;
  grenze interval := make_interval(secs => (public._regel('rechenzeit_max'))::text::float8);
begin
  if p_spieler is null then raise exception 'Nicht eingeloggt'; end if;
  perform public._spieler_sperren(p_spieler);
  -- Rechenzeit zählt ab der Sperre. Hat die Anfrage lange darauf gewartet, bleibt weniger (Supabase zählt das Warten mit).
  schluss := least(clock_timestamp() + grenze, statement_timestamp() + 2 * grenze);
  orte := public._siedlungen(p_spieler);

  foreach o in array orte loop
    if o = any(p_mindestens) then  -- beim allerersten Aufruf: Spielstand und Arche anlegen
      insert into public.spielstaende (user_id, vorrat, spieler) values (o, public._regel('startvorrat'), p_spieler)
        on conflict (user_id) do nothing;
      insert into public.gebaeude (user_id, typ, q, r, stufe) values (o, 'arche', 0, 0, 1)
        on conflict (user_id, q, r) do nothing;
    end if;
    select * into st from public.spielstaende where user_id = o for update;
    if not exists (select 1 from public.vorkommen where user_id = o) then
      perform public._vorkommen_verteilen(o, 1, st.ringe, (public._regel('vorkommen_start'))::text::int);
    end if;
    -- now() ist der Beginn der Anfrage. Hat sie auf eine andere gewartet, kann echtzeit schon weiter sein: dann ist nichts vergangen.
    ziele := ziele || jsonb_build_object(o::text,
      st.spielzeit + greatest(0, extract(epoch from (now() - st.echtzeit))::float8) * st.zeitfaktor);
  end loop;

  select sum(spielzeit) into anfang from public.spielstaende where user_id = any(orte);
  loop
    select s.user_id into o from public.spielstaende s
      where s.user_id = any(orte) and (s.spielzeit < (ziele->>s.user_id::text)::float8 or s.user_id = any(offen))
      order by s.spielzeit, array_position(orte, s.user_id) limit 1;
    exit when not found;
    exit when runde > 0 and clock_timestamp() > schluss;
    perform public._fortschreiben(o, (ziele->>o::text)::float8);
    offen := array_remove(offen, o); runde := runde + 1;
  end loop;

  update public.spielstaende s
    set echtzeit = greatest(s.echtzeit, now() - make_interval(secs => greatest(0, (ziele->>s.user_id::text)::float8 - s.spielzeit) / s.zeitfaktor))
    where s.user_id = any(orte);
  select max(greatest(0, (ziele->>s.user_id::text)::float8 - s.spielzeit)) into fehlt
    from public.spielstaende s where s.user_id = any(orte);
  -- Notausgang: Tritt die Rechnung auf der Stelle, überspringt sie die fehlende Zeit, damit der Spielstand nicht feststeckt
  if fehlt > 0 and runde >= 50 and (select sum(spielzeit) from public.spielstaende where user_id = any(orte)) <= anfang then
    raise warning 'Zeitrechnung kommt nicht voran, Spieler %, % Spielsekunden übersprungen', p_spieler, fehlt;
    update public.spielstaende s set spielzeit = greatest(s.spielzeit, (ziele->>s.user_id::text)::float8), echtzeit = greatest(s.echtzeit, now())
      where s.user_id = any(orte);
    return 0;
  end if;
  return fehlt;
end $$;

CREATE FUNCTION public._naechstes_ereignis(p_user uuid, p_zeit double precision, p_bilanz jsonb) RETURNS double precision
    LANGUAGE sql STABLE
    SET search_path TO ''
    AS $$
  -- Kern: frühestes Ereignis aller Module (null = keins). Neues Modul: eine Zeile ergänzen.
  select least(
    public._ereignis_gebaeude(p_user, p_zeit, p_bilanz),
    public._ereignis_forschung(p_user, p_zeit, p_bilanz),
    public._ereignis_erkundung(p_user, p_zeit, p_bilanz),
    public._ereignis_kontinent(p_user, p_zeit, p_bilanz),
    public._ereignis_siedlungen(p_user, p_zeit, p_bilanz),
    public._ereignis_logistik(p_user, p_zeit, p_bilanz),
    public._ereignis_planeten(p_user, p_zeit, p_bilanz))
$$;

CREATE FUNCTION public._ort() RETURNS uuid
    LANGUAGE sql STABLE
    SET search_path TO ''
    AS $$
  select coalesce((select w.ort from public.spieler_wahl w where w.user_id = auth.uid()
                   and w.ort = any(public._siedlungen(auth.uid()))), auth.uid())
$$;

CREATE FUNCTION public._regel(p_name text) RETURNS jsonb
    LANGUAGE sql STABLE
    SET search_path TO ''
    AS $$
  select wert from public.regeln where bereich = 'spiel' and name = p_name
$$;

CREATE FUNCTION public._spieler(p_ort uuid) RETURNS uuid
    LANGUAGE sql STABLE
    SET search_path TO ''
    AS $$
  select coalesce((select s.user_id from public.siedlungen s where s.id = p_ort), p_ort)
$$;

CREATE FUNCTION public._spieler_sperren(p_spieler uuid) RETURNS void
    LANGUAGE sql
    SET search_path TO ''
    AS $$
  -- Kern: ein Spielzug je Spieler zur selben Zeit. Gilt bis zum Ende der Anfrage, mehrfaches Sperren schadet nicht.
  -- Immer vor allen anderen Änderungen aufrufen. Später bei mehreren Spielern: in fester Reihenfolge (kleinste ID zuerst).
  select pg_advisory_xact_lock(hashtextextended('spieler ' || p_spieler::text, 0))
$$;

CREATE FUNCTION public._stand(p_user uuid) RETURNS jsonb
    LANGUAGE sql STABLE
    SET search_path TO ''
    AS $$
  -- Kern: Spielstand und Bilanz, dazu die Abschnitte aller Module (Andockstelle Anzeige)
  select jsonb_build_object(
    'spielzeit', s.spielzeit,
    'zeitfaktor', s.zeitfaktor,
    'ringe', s.ringe,
    'vorrat', s.vorrat,
    'bilanz', public._bilanz(p_user, s.vorrat),
    'verbrauch_pro_bewohner', public._regel('verbrauch_pro_bewohner'),
    'tank_rohstoffe', public._regel('tank_rohstoffe'))
    || public._stand_module(p_user)
  from public.spielstaende s where s.user_id = p_user
$$;

CREATE FUNCTION public._stand_module(p_user uuid) RETURNS jsonb
    LANGUAGE sql STABLE
    SET search_path TO ''
    AS $$
  -- Kern: Abschnitte aller Module für den Browser. Neues Modul: eine Zeile ergänzen.
  select '{}'::jsonb
    || public._stand_gebaeude(p_user)
    || public._stand_welt(p_user)
    || public._stand_forschung(p_user)
    || public._stand_erkundung(p_user)
    || public._stand_kontinent(p_user)
    || public._stand_siedlungen(p_user)
    || public._stand_logistik(p_user)
    || public._stand_netz(p_user)
    || public._stand_planeten(p_user)
    || public._stand_sonnensystem(p_user)
    || public._stand_lore(p_user)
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
  -- Nach langer Abwesenheit reicht ein Aufruf eventuell nicht: Dann steht im Stand 'aufholen' (fehlende Spielsekunden),
  -- und der Browser lädt gleich weiter.
declare sp uuid := public._spieler(public._ort()); fehlt float8;
begin
  fehlt := public._nachholen(sp, public._siedlungen(sp));
  return public._stand(public._ort()) || case when fehlt > 0 then jsonb_build_object('aufholen', fehlt) else '{}' end;
end $$;

CREATE FUNCTION public.spiel_neustart() RETURNS jsonb
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO ''
    AS $$
begin
  if auth.uid() is null then raise exception 'Nicht eingeloggt'; end if;
  perform public._spieler_sperren(auth.uid());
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

CREATE FUNCTION public._zahlen(p_liste jsonb) RETURNS double precision[]
    LANGUAGE sql IMMUTABLE
    SET search_path TO ''
    AS $$
  -- Kern: Liste aus dem Zwischenspeicher als Feld von Zahlen
  select array(select x::float8 from jsonb_array_elements_text(p_liste) with ordinality e(x, nr) order by nr)
$$;

REVOKE ALL ON FUNCTION public._abzuege(p_user uuid) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._aktualisieren(p_user uuid) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._alle_aktualisieren(p_spieler uuid) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._auftraege(p_user uuid) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._auftraege_pausieren(p_bilanz jsonb, p_dauer double precision) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._bauzeit(n integer) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._bezahlen(p_user uuid, p_kosten jsonb) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._basis(p_ort uuid) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._basis_abdruck(p_ort uuid) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._basis_merken(p_ort uuid) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._basis_rechnen(p_ort uuid) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._bilanz(p_user uuid, p_vorrat jsonb) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._bilanz_info(p_ort uuid, p_kontext jsonb) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._ereignisse_abschliessen(p_user uuid, p_zeit double precision, p_bis double precision) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._faktor(p_mods jsonb, p_id bigint, p_wert text, p_roh text) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._feld_abstand(p_x integer, p_y integer) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._fortschreiben(p_user uuid, p_bis double precision) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._gutschreiben(p_user uuid, p_menge jsonb) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._kontext(p_ort uuid) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._kosten(p_typ text, n integer) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._modifikatoren(p_ort uuid, p_kontext jsonb) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._nachholen(p_spieler uuid, p_mindestens uuid[]) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._naechstes_ereignis(p_user uuid, p_zeit double precision, p_bilanz jsonb) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._ort() FROM PUBLIC;

REVOKE ALL ON FUNCTION public._regel(p_name text) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._spieler(p_ort uuid) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._spieler_sperren(p_spieler uuid) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._stand(p_user uuid) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._stand_module(p_user uuid) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._umkreis(p_q integer, p_r integer, p_d integer) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._werte(p_typ text, n integer) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._zahlen(p_liste jsonb) FROM PUBLIC;

REVOKE ALL ON FUNCTION public.spiel_laden() FROM PUBLIC;
GRANT ALL ON FUNCTION public.spiel_laden() TO authenticated;

REVOKE ALL ON FUNCTION public.spiel_neustart() FROM PUBLIC;
GRANT ALL ON FUNCTION public.spiel_neustart() TO authenticated;

REVOKE ALL ON FUNCTION public.spiel_zeitfaktor(p_faktor integer) FROM PUBLIC;
GRANT ALL ON FUNCTION public.spiel_zeitfaktor(p_faktor integer) TO authenticated;
