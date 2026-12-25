-- Andockstelle „Modifikatoren“ (#48, Schritt 4c)
-- Bisher rechnete _bilanz alle Boni und Einbußen selbst aus: Forschung, Umwelt, Nachbarschaft, Schwerpunkt,
-- reiche Lage, Rohstoffgehalt, Strom und Wege. Jetzt meldet jedes Modul seine Faktoren über _mod_<modul>,
-- eine Zeile je Faktor:
--   gebaeude_id  welches Gebäude (null = alle Gebäude der Siedlung)
--   wert         worauf: erzeugt, verbraucht, energie_plus (Erzeugung), energie_minus (Bedarf, gilt auch für
--                Aufträge), arbeiter, bewohner, lager, forschung, alle (Faktor 0 = Gebäude steht still),
--                arbeitskraft (nur mit gebaeude_id null: Anteil der Bewohner, die arbeiten können)
--   rohstoff     nur bei erzeugt und verbraucht: welcher Rohstoff (null = alle)
--   faktor       wird mit allen anderen passenden Faktoren multipliziert
-- Die Sammel-Funktion _modifikatoren hat eine Zeile je Modul. Was ein Modul zusätzlich in der Bilanz zeigen will
-- (z. B. den Umweltwert), liefert es über _info_<modul>; Sammel-Funktion _bilanz_info.
-- Am Ergebnis ändert sich nichts (bis auf Rundung in der 15. Stelle, weil in anderer Reihenfolge multipliziert wird).

create or replace function public._mod_forschung(p_ort uuid)
returns table (gebaeude_id bigint, wert text, rohstoff text, faktor float8)
language sql stable set search_path = '' as $$
  -- W1 Bergbau: Grundrohstoffe +5 % je Stufe; E2: Energiebedarf −5 % je Stufe (auch für Aufträge);
  -- K2: Wohngebäude +5 % Bewohner je Stufe; K3: Treibhaus +5 % Nahrung und −5 % Wasser je Stufe
  with f as (select (public._regel('forschung_bonus'))::text::float8 as fb,
                    public._forschung_stufe(p_ort, 'W1') as w1, public._forschung_stufe(p_ort, 'E2') as e2,
                    public._forschung_stufe(p_ort, 'K2') as k2, public._forschung_stufe(p_ort, 'K3') as k3)
  select null::bigint, 'erzeugt', roh, 1 + fb * w1
    from f, jsonb_array_elements_text(public._regel('vorkommen_rohstoffe')) roh where w1 > 0
  union all select null, 'energie_minus', null, greatest(0, 1 - fb * e2) from f where e2 > 0
  union all select g.id, 'bewohner', null, 1 + fb * k2 from f, public.gebaeude g
    where k2 > 0 and g.user_id = p_ort and g.stufe >= 1 and g.typ = 'wohngebaeude'
  union all select g.id, 'erzeugt', 'Nahrung', 1 + fb * k3 from f, public.gebaeude g
    where k3 > 0 and g.user_id = p_ort and g.stufe >= 1 and g.typ = 'treibhaus'
  union all select g.id, 'verbraucht', 'Wasser', greatest(0, 1 - fb * k3) from f, public.gebaeude g
    where k3 > 0 and g.user_id = p_ort and g.stufe >= 1 and g.typ = 'treibhaus'
$$;

create or replace function public._umwelt(p_ort uuid) returns jsonb
language plpgsql stable set search_path = '' as $$
  -- Umweltbelastung der Siedlung: Ausstoß aller fertigen Gebäude mit Strom minus Selbstreinigung der Natur
declare
  netz jsonb := public._netz(p_ort);
  u_nb jsonb := public._regel('umwelt_nachbar');
  aus float8; wert float8; st jsonb; nachbarn int;
begin
  select coalesce(sum((public._werte(g.typ, g.stufe)->>'umwelt')::float8 * g.leistung / 100.0), 0) into aus
    from public.gebaeude g where g.user_id = p_ort and g.stufe >= 1
      and (not (netz->>'aktiv')::boolean or g.typ = 'arche' or (netz->'strom') ? (g.q || ',' || g.r));
  aus := aus * greatest(0, 1 - (public._regel('forschung_bonus'))::text::float8 * public._forschung_stufe(p_ort, 'U1'));
  wert := greatest(0, aus - (public._regel('umwelt_natur'))::text::float8);
  select s into st from jsonb_array_elements(public._regel('umwelt_stufen')) s
    where (s->>'ab')::float8 <= wert order by (s->>'ab')::float8 desc limit 1;
  -- Nachbarschaft: Wohngebäude direkt neben einem Kohlekraftwerk
  select count(*) into nachbarn from public.gebaeude g where g.user_id = p_ort and g.stufe >= 1 and g.typ = u_nb->>'ziel'
    and exists (select 1 from public.gebaeude n2 where n2.user_id = p_ort and n2.typ = u_nb->>'quelle' and n2.stufe >= 1
                and (abs(n2.q - g.q) + abs(n2.r - g.r) + abs(n2.q + n2.r - g.q - g.r)) / 2 = 1);
  return jsonb_build_object('wert', wert, 'ausstoss', aus, 'natur', public._regel('umwelt_natur'),
    'stufe', st, 'nachbarn', nachbarn);
end $$;

create or replace function public._mod_umwelt(p_ort uuid)
returns table (gebaeude_id bigint, wert text, rohstoff text, faktor float8)
language sql stable set search_path = '' as $$
  -- Saubere Umwelt: Bonus auf Produktion und Energie; verschmutzte: weniger Arbeitskraft, weniger Ertrag bei
  -- Treibhaus und Wasserpumpe. Wohngebäude neben einem Kohlekraftwerk haben weniger Bewohner.
  with u as (select public._umwelt(p_ort)->'stufe' as st, public._regel('umwelt_nachbar') as nb)
  select null::bigint, 'energie_plus', null::text, 1 + (st->>'bonus')::float8 from u
  union all select null, 'erzeugt', null, 1 + (st->>'bonus')::float8 from u
  union all select null, 'arbeitskraft', null, 1 - (st->>'arbeit')::float8 from u
  union all select g.id, 'erzeugt', null, 1 - (st->>'ertrag')::float8 from u, public.gebaeude g
    where g.user_id = p_ort and g.stufe >= 1 and public._regel('umwelt_ertrag_gebaeude') ? g.typ
  union all select g.id, 'bewohner', null, 1 - (nb->>'malus')::float8 from u, public.gebaeude g
    where g.user_id = p_ort and g.stufe >= 1 and g.typ = nb->>'ziel'
      and exists (select 1 from public.gebaeude n2 where n2.user_id = p_ort and n2.typ = nb->>'quelle' and n2.stufe >= 1
                  and (abs(n2.q - g.q) + abs(n2.r - g.r) + abs(n2.q + n2.r - g.q - g.r)) / 2 = 1)
$$;

create or replace function public._info_umwelt(p_ort uuid) returns jsonb
language sql stable set search_path = '' as $$
  -- Umweltwert für die Anzeige (Feld umwelt in der Bilanz)
  select jsonb_build_object('umwelt', public._umwelt(p_ort))
$$;

create or replace function public._mod_siedlungen(p_ort uuid)
returns table (gebaeude_id bigint, wert text, rohstoff text, faktor float8)
language sql stable set search_path = '' as $$
  -- Schwerpunkt: Gebäude des Schwerpunkts produzieren mehr; reiche Lage: ein Rohstoff wird stärker gefördert
  select g.id, 'erzeugt', null::text, 1 + (public._kontinent_regel('schwerpunkt_bonus'))::text::float8
    from public.gebaeude g where g.user_id = p_ort and g.stufe >= 1
      and coalesce(public._kontinent_regel('schwerpunkte')->public._schwerpunkt_aktiv(p_ort), '[]') ? g.typ
  union all
  select null, 'erzeugt', public._ort_reich(p_ort), 1 + (public._kontinent_regel('lage_bonus'))::text::float8
    where public._ort_reich(p_ort) is not null
$$;

create or replace function public._mod_welt(p_ort uuid)
returns table (gebaeude_id bigint, wert text, rohstoff text, faktor float8)
language sql stable set search_path = '' as $$
  -- Rohstoffgehalt der Kachel (kaum, wenig, normal, reich) für Gebäude, die kein Vorkommen brauchen
  select g.id, 'erzeugt', roh, public._gehalt(p_ort, g.q, g.r, roh)
  from public.gebaeude g
  join public.gebaeude_typen t on t.id = g.typ
  cross join jsonb_array_elements_text(public._regel('gehalt_rohstoffe')) roh
  where g.user_id = p_ort and g.stufe >= 1 and t.braucht_vorkommen is null
    and public._werte(g.typ, g.stufe)->'erzeugt' ? roh
$$;

create or replace function public._mod_netz(p_ort uuid)
returns table (gebaeude_id bigint, wert text, rohstoff text, faktor float8)
language sql stable set search_path = '' as $$
  -- Ohne Strom steht ein Gebäude still (außer der Arche); ein verbundener Weg daneben steigert Produktion und Forschung
  with n as (select public._netz(p_ort) as j)
  select g.id, 'alle', null::text, 0::float8 from n, public.gebaeude g
    where g.user_id = p_ort and g.stufe >= 1 and (n.j->>'aktiv')::boolean and g.typ <> 'arche'
      and not (n.j->'strom') ? (g.q || ',' || g.r)
  union all
  select g.id, w.wert, null, 1 + (n.j->'bonus'->>(g.q || ',' || g.r))::float8
    from n, public.gebaeude g, (values ('erzeugt'), ('forschung')) w(wert)
    where g.user_id = p_ort and g.stufe >= 1 and n.j->'bonus' ? (g.q || ',' || g.r)
$$;

create or replace function public._modifikatoren(p_ort uuid)
returns table (gebaeude_id bigint, wert text, rohstoff text, faktor float8)
language sql stable set search_path = '' as $$
  -- Kern: Faktoren aller Module. Neues Modul: eine Zeile ergänzen.
  select * from public._mod_forschung(p_ort)
  union all select * from public._mod_umwelt(p_ort)
  union all select * from public._mod_siedlungen(p_ort)
  union all select * from public._mod_welt(p_ort)
  union all select * from public._mod_netz(p_ort)
$$;

create or replace function public._bilanz_info(p_ort uuid) returns jsonb
language sql stable set search_path = '' as $$
  -- Kern: zusätzliche Felder der Module für die Bilanz. Neues Modul: eine Zeile ergänzen.
  select '{}'::jsonb
    || public._info_umwelt(p_ort)
$$;

create or replace function public._faktor(p_mods jsonb, p_id bigint, p_wert text, p_roh text default null) returns float8
language sql immutable set search_path = '' as $$
  -- Kern: Produkt aller Faktoren, die zu diesem Gebäude, Wert und Rohstoff passen
  select coalesce((p_mods->>(p_id || '|' || p_wert || '|' || coalesce(p_roh, '*')))::float8, 1)
       * case when p_roh is null then 1 else coalesce((p_mods->>(p_id || '|' || p_wert || '|*'))::float8, 1) end
       * coalesce((p_mods->>('*|' || p_wert || '|' || coalesce(p_roh, '*')))::float8, 1)
       * case when p_roh is null then 1 else coalesce((p_mods->>('*|' || p_wert || '|*'))::float8, 1) end
$$;

CREATE OR REPLACE FUNCTION public._bilanz(p_user uuid, p_vorrat jsonb) RETURNS jsonb
    LANGUAGE plpgsql STABLE
    SET search_path TO ''
    AS $$
declare
  res text[] := array(select jsonb_array_elements_text(public._regel('rohstoffe')));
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
  -- Forschungspunkte der Labore
  labore text[] := array(select distinct labor from public.forschung_typen);
  pkt float8[] := '{}'; f_rate float8 := 0; mult float8;
  -- Faktoren der Module (Andockstelle Modifikatoren): Schlüssel 'gebäude|wert|rohstoff', * = alle
  mods jsonb := '{}'; m record; mk text;
  f_arbeitskraft float8; f_auftrag_en float8;
  -- Leistung (manuell gedrosselt) und Aufträge, die Arbeiter und Energie brauchen
  lf float8; w_rest float8; e_rest float8; a record; a_arb float8 := 0; a_en float8 := 0;
  -- Abzüge der Module: fest gebundene Arbeiter und Energie (z. B. Trupps und Transporter unterwegs)
  abzuege jsonb := public._abzuege(p_user); abz jsonb;
  abz_modul jsonb := '{}'; ges_arb float8; ges_en float8;
  -- Stillstehende Gebäude (Faktor 0 auf „alle“, z. B. ohne Strom)
  an float8; ohne bigint[] := '{}';
  -- Laufende Aufträge der Module (Forschung, Erkundung …), die Arbeiter und Energie brauchen: je Modul die ids
  aktiv jsonb := '{}'; pausiert jsonb := '{}';
begin
  for abz in select * from jsonb_array_elements(abzuege) loop
    abz_modul := abz_modul || jsonb_build_object(abz->>'modul', abz);
  end loop;
  for m in select * from public._modifikatoren(p_user) loop
    mk := coalesce(m.gebaeude_id::text, '*') || '|' || m.wert || '|' || coalesce(m.rohstoff, '*');
    mods := mods || jsonb_build_object(mk, coalesce((mods->>mk)::float8, 1) * m.faktor);
  end loop;
  f_arbeitskraft := public._faktor(mods, null, 'arbeitskraft');
  f_auftrag_en := public._faktor(mods, null, 'energie_minus');

  for g in select g2.id, g2.typ, g2.stufe, g2.prioritaet, g2.q, g2.r, g2.leistung, t.braucht_vorkommen
           from public.gebaeude g2
           join public.gebaeude_typen t on t.id = g2.typ
           where g2.user_id = p_user and g2.stufe >= 1 order by g2.id loop
    w := public._werte(g.typ, g.stufe);
    lf := g.leistung / 100.0;   -- manuell gedrosselt: Produktion, Verbrauch, Arbeiter und Energie sinken gleich stark
    -- Faktor 0 auf „alle“ (z. B. ohne Strom): Das Gebäude steht still, nichts wirkt
    an := public._faktor(mods, g.id, 'alle');
    if an = 0 then ohne := ohne || g.id; end if;
    lf := lf * an;
    nb := nb + 1;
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
    for k in 1..nr loop
      erz := erz || case when w->'erzeugt' ? res[k] then (w->'erzeugt'->>res[k])::float8
                    * public._faktor(mods, g.id, 'erzeugt', res[k]) * lf else 0 end;
      ver := ver || case when w->'verbraucht' ? res[k] then (w->'verbraucht'->>res[k])::float8 * lf
                    * public._faktor(mods, g.id, 'verbraucht', res[k]) else 0 end;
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
    'lagerplatz', lager, 'gasplatz', gas, 'versorgung', versorgung, 'leistung', effs,
    'forschung_rate', f_rate, 'ohne_strom', to_jsonb(ohne))
    || public._bilanz_info(p_user);
end $$;

revoke execute on function
  public._mod_forschung(uuid), public._umwelt(uuid), public._mod_umwelt(uuid), public._info_umwelt(uuid),
  public._mod_siedlungen(uuid), public._mod_welt(uuid), public._mod_netz(uuid),
  public._modifikatoren(uuid), public._bilanz_info(uuid), public._faktor(jsonb, bigint, text, text)
  from public, anon, authenticated;
