-- Andockstellen „Abzüge“ und „Aufträge“ (#48, Schritt 4b)
-- _bilanz verteilt Arbeiter und Energie. Bisher standen darin direkt die Trupps (Kontinent), die Transporter
-- (Logistik), die Forschungen und die Erkundungen. Jetzt melden die Module ihren Teil über feste Funktionen:
--   _abzug_<modul>(ort)   fest gebundene Arbeiter und Energie, gehen vor allen Gebäuden ab
--   _auftrag_<modul>(ort) laufende Aufträge mit Bedarf; bekommen, was die Gebäude übrig lassen, sonst pausieren sie
--   _pause_<modul>(ids, dauer) verschiebt pausierte Aufträge, damit ihre Zeit nicht weiterläuft
-- Die Sammel-Funktionen im Kern (_abzuege, _auftraege, _auftraege_pausieren) haben je Modul eine Zeile.
-- Am Ergebnis ändert sich nichts; _bilanz liefert dieselben Felder wie bisher und zusätzlich
-- abzuege, auftraege_aktiv und auftraege_pausiert (je Modul).

create or replace function public._abzug_kontinent(p_user uuid) returns jsonb
language sql stable set search_path = '' as $$
  -- Erkundungstrupps unterwegs: ihre Arbeitskräfte fehlen in der Siedlung mit dem Expeditionszentrum
  select jsonb_build_object('modul', 'kontinent', 'energie', 0, 'arbeiter',
    case when p_user = public._expeditionsort(public._spieler(p_user)) then
      (select count(*) from public.expeditionen ex where ex.user_id = public._spieler(p_user) and not ex.abgeschlossen)
      * (public._kontinent_regel('reise_arbeiter'))::text::float8 else 0 end)
$$;

create or replace function public._abzug_logistik(p_user uuid) returns jsonb
language sql stable set search_path = '' as $$
  -- Transporter unterwegs: binden Arbeiter und Energie der Startsiedlung
  select jsonb_build_object('modul', 'logistik',
    'arbeiter', n * (public._kontinent_regel('transport_arbeiter'))::text::float8,
    'energie', n * (public._kontinent_regel('transport_energie'))::text::float8)
  from (select count(*)::float8 as n from public.transporte tr where tr.user_id = p_user and not tr.frei) x
$$;

create or replace function public._abzuege(p_user uuid) returns jsonb
language sql stable set search_path = '' as $$
  -- Kern: Abzüge aller Module, in fester Reihenfolge. Neues Modul: eine Zeile ergänzen.
  select jsonb_build_array(
    public._abzug_kontinent(p_user),
    public._abzug_logistik(p_user))
$$;

create or replace function public._auftrag_forschung(p_user uuid)
returns table (id bigint, start float8, bedarf jsonb)
language sql stable set search_path = '' as $$
  -- Laufende Forschungen und ihr Bedarf an Arbeitern und Energie
  select fa.id, fa.start, public._forschung_bedarf(fa.forschung, fa.ziel_stufe)
  from public.forschungsauftraege fa where fa.user_id = p_user and fa.start is not null
$$;

create or replace function public._auftrag_erkundung(p_user uuid)
returns table (id bigint, start float8, bedarf jsonb)
language sql stable set search_path = '' as $$
  -- Laufende Erkundungen und ihr Bedarf an Arbeitern und Energie
  select ea.id, ea.start, public._regel('erkundung_bedarf')
  from public.erkundungen ea where ea.user_id = p_user and ea.start is not null
$$;

create or replace function public._auftraege(p_user uuid)
returns table (modul text, id bigint, start float8, bedarf jsonb)
language sql stable set search_path = '' as $$
  -- Kern: laufende Aufträge aller Module. Neues Modul: eine Zeile ergänzen.
  select 'forschung', * from public._auftrag_forschung(p_user)
  union all select 'erkundung', * from public._auftrag_erkundung(p_user)
$$;

create or replace function public._pause_forschung(p_ids bigint[], p_dauer float8) returns void
language sql set search_path = '' as $$
  -- Pausierte Forschungen (zu wenig Arbeiter oder Energie): ihre Zeit läuft nicht weiter
  update public.forschungsauftraege set start = start + p_dauer, ende = ende + p_dauer where id = any(p_ids)
$$;

create or replace function public._pause_erkundung(p_ids bigint[], p_dauer float8) returns void
language sql set search_path = '' as $$
  -- Pausierte Erkundungen (zu wenig Arbeiter oder Energie): ihre Zeit läuft nicht weiter
  update public.erkundungen set start = start + p_dauer, ende = ende + p_dauer where id = any(p_ids)
$$;

create or replace function public._auftraege_pausieren(p_bilanz jsonb, p_dauer float8) returns void
language plpgsql set search_path = '' as $$
  -- Kern: pausierte Aufträge aller Module um p_dauer verschieben. Neues Modul: eine Zeile ergänzen.
declare
  ids jsonb := p_bilanz->'auftraege_pausiert';
begin
  perform public._pause_forschung(array(select jsonb_array_elements_text(coalesce(ids->'forschung', '[]')))::bigint[], p_dauer);
  perform public._pause_erkundung(array(select jsonb_array_elements_text(coalesce(ids->'erkundung', '[]')))::bigint[], p_dauer);
end $$;

CREATE OR REPLACE FUNCTION public._bilanz(p_user uuid, p_vorrat jsonb) RETURNS jsonb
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
  -- Abzüge der Module: fest gebundene Arbeiter und Energie (z. B. Trupps und Transporter unterwegs)
  abzuege jsonb := public._abzuege(p_user); abz jsonb;
  abz_modul jsonb := '{}'; ges_arb float8; ges_en float8;
  -- Schwerpunkt und reiche Lage der Siedlung
  sp_art text := public._schwerpunkt_aktiv(p_user);
  sp_typen jsonb := coalesce(public._kontinent_regel('schwerpunkte')->sp_art, '[]');
  sp_bonus float8 := (public._kontinent_regel('schwerpunkt_bonus'))::text::float8;
  reich text := public._ort_reich(p_user);
  reich_bonus float8 := (public._kontinent_regel('lage_bonus'))::text::float8;
  -- Strom und Wege (Trassen und Wege)
  netz jsonb := public._netz(p_user); an float8; wb float8; ohne bigint[] := '{}';
  -- Laufende Aufträge der Module (Forschung, Erkundung …), die Arbeiter und Energie brauchen: je Modul die ids
  aktiv jsonb := '{}'; pausiert jsonb := '{}';
begin
  for abz in select * from jsonb_array_elements(abzuege) loop
    abz_modul := abz_modul || jsonb_build_object(abz->>'modul', abz);
  end loop;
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
    wr_t := array[1,1,1]; rest := bew * versorgung * (1 - u_arbeit);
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
  w_rest := bew * versorgung * (1 - u_arbeit);
  for abz in select * from jsonb_array_elements(abzuege) loop w_rest := w_rest - (abz->>'arbeiter')::float8; end loop;
  for p in 1..3 loop w_rest := w_rest - arb_t[p] * wr_t[p]; end loop;
  e_rest := e_prod;
  for abz in select * from jsonb_array_elements(abzuege) loop e_rest := e_rest - (abz->>'energie')::float8; end loop;
  for p in 1..3 loop e_rest := e_rest - ed_t[p] * er_t[p]; end loop;
  w_rest := greatest(0, w_rest); e_rest := greatest(0, e_rest);
  for a in select x.modul, x.id, x.bedarf as b from public._auftraege(p_user) x order by x.start, x.modul, x.id loop
    if (a.b->>'arbeiter')::float8 <= w_rest + 1e-9 and (a.b->>'energie')::float8 * f_netz <= e_rest + 1e-9 then
      w_rest := w_rest - (a.b->>'arbeiter')::float8; e_rest := e_rest - (a.b->>'energie')::float8 * f_netz;
      a_arb := a_arb + (a.b->>'arbeiter')::float8; a_en := a_en + (a.b->>'energie')::float8 * f_netz;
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
    'lagerplatz', lager, 'gasplatz', gas, 'versorgung', versorgung, 'leistung', effs,
    'forschung_rate', f_rate, 'ohne_strom', to_jsonb(ohne),
    'umwelt', jsonb_build_object('wert', u_wert, 'ausstoss', u_aus, 'natur', public._regel('umwelt_natur'),
      'stufe', u_st, 'nachbarn', u_nachbarn));
end $$;

CREATE OR REPLACE FUNCTION public._fortschreiben(p_user uuid, p_bis double precision) RETURNS void
    LANGUAGE plpgsql
    SET search_path TO ''
    AS $$
declare
  res text[] := array(select jsonb_array_elements_text(public._regel('rohstoffe')));
  t float8; v jsonb; bil jsonb; cap float8; cap_lager float8; cap_gas float8; tn float8; te float8;
  rate float8; s float8; neu float8; k int; runde int := 0;
  fp float8; fmax float8;
begin
  loop
    runde := runde + 1;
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
    fmax := public._forschung_vorrat_max(p_user);
    if fp < fmax then fp := least(fmax, fp + (bil->>'forschung_rate')::float8 / 3600 * (tn - t)); end if;

    update public.spielstaende set vorrat = v, spielzeit = tn, forschungspunkte = fp where user_id = p_user;
    -- Pausierte Forschungen und Erkundungen (zu wenig Arbeiter oder Energie): ihre Zeit läuft nicht weiter
    if tn > t then
      perform public._auftraege_pausieren(bil, tn - t);
    end if;
    perform public._ereignisse_abschliessen(p_user, tn, p_bis);

    exit when tn >= p_bis or runde > 5000;
  end loop;
end $$;

revoke execute on function
  public._abzug_kontinent(uuid), public._abzug_logistik(uuid), public._abzuege(uuid),
  public._auftrag_forschung(uuid), public._auftrag_erkundung(uuid), public._auftraege(uuid),
  public._pause_forschung(bigint[], float8), public._pause_erkundung(bigint[], float8),
  public._auftraege_pausieren(jsonb, float8)
  from public, anon, authenticated;
