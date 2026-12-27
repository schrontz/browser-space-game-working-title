-- Zwischenspeicher für die Bilanz: Das Nachholen und Laden wird schneller, am Spiel ändert sich nichts
-- (vorgeschlagen am 27.12.2026, abgesprochen von Jan und Lutz).
-- Stromnetz, Umwelt, Boni und Forschungslimit wurden in jedem Zeitabschnitt neu gerechnet, obwohl sich meist nichts
-- geändert hat. Jetzt liegen sie je Siedlung in bilanz_basis, zusammen mit einem Fingerabdruck von allem, wovon sie
-- abhängen (_basis_abdruck). Passt der nicht mehr, wird neu gerechnet.
-- Die Tabelle darf jederzeit geleert werden. Funktionen erzeugt mit werkzeuge/migration_erzeugen.py.

create table public.bilanz_basis (
  ort uuid not null constraint bilanz_basis_pkey primary key,
  abdruck text not null,
  basis jsonb not null,
  constraint bilanz_basis_ort_fkey foreign key (ort) references public.spielstaende(user_id) on delete cascade
);
alter table public.bilanz_basis enable row level security;
revoke all on table public.bilanz_basis from anon, authenticated;

CREATE OR REPLACE FUNCTION public._basis(p_ort uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE
 SET search_path TO ''
AS $function$
  -- Kern: teure Zwischenwerte der Siedlung, wenn möglich aus dem Zwischenspeicher. Er zählt nur, wenn sein Fingerabdruck
  -- noch passt; sonst wird neu gerechnet. Gespeichert wird in _basis_merken.
declare neu text := public._basis_abdruck(p_ort); b jsonb;
begin
  select basis into b from public.bilanz_basis where ort = p_ort and abdruck = neu;
  return coalesce(b, public._basis_rechnen(p_ort));
end $function$;
revoke execute on function public._basis(uuid) from public, anon, authenticated;

CREATE OR REPLACE FUNCTION public._basis_abdruck(p_ort uuid)
 RETURNS text
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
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
    -- Spielwerte, Typen und die Funktionen selbst: Eine Migration macht alle Zwischenstände ungültig
    (select md5(string_agg(r::text, ';' order by r.bereich, r.name)) from public.regeln r),
    (select md5(string_agg(t::text, ';' order by t.id)) from public.gebaeude_typen t),
    (select md5(string_agg(t::text, ';' order by t.id)) from public.forschung_typen t),
    (select md5(string_agg(p.oid || ':' || p.xmin, ';' order by p.oid)) from pg_catalog.pg_proc p
       where p.pronamespace = 'public'::regnamespace))::text)
$function$;
revoke execute on function public._basis_abdruck(uuid) from public, anon, authenticated;

CREATE OR REPLACE FUNCTION public._basis_merken(p_ort uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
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
end $function$;
revoke execute on function public._basis_merken(uuid) from public, anon, authenticated;

CREATE OR REPLACE FUNCTION public._basis_rechnen(p_ort uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE
 SET search_path TO ''
AS $function$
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
end $function$;
revoke execute on function public._basis_rechnen(uuid) from public, anon, authenticated;

CREATE OR REPLACE FUNCTION public._bilanz(p_user uuid, p_vorrat jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE
 SET search_path TO ''
AS $function$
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
end $function$;
revoke execute on function public._bilanz(uuid,jsonb) from public, anon, authenticated;

CREATE OR REPLACE FUNCTION public._forschung_stand(p_user uuid)
 RETURNS jsonb
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
  select jsonb_build_object(
      'punkte', (select s.forschungspunkte from public.spielstaende s where s.user_id = p_user),
      'vorrat_max', public._basis(p_user)->'vorrat_max',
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
          'baumstufe', f.baumstufe,
          'naechste', case when n.stufe <= f.hoechststufe then
            public._forschung_kosten(f.id, n.stufe) || jsonb_build_object('stufe', n.stufe,
              'bedarf', public._forschung_bedarf(f.id, n.stufe),
              'dauer', public._forschung_dauer(p_user, f.id, n.stufe)) end,
          'sperre', public._forschung_sperre(p_user, f.id)) order by f.labor, f.reihenfolge)
        from public.forschung_typen f cross join lateral (select public._forschung_naechste(p_user, f.id) as stufe) n),
      'auftraege', coalesce((select jsonb_agg(jsonb_build_object(
          'id', a.id, 'forschung', a.forschung, 'name', f.name, 'ziel_stufe', a.ziel_stufe, 'labor', a.labor,
          'start', a.start, 'ende', a.ende, 'kosten', a.kosten, 'punkte', a.punkte,
          'dauer', public._forschung_dauer(p_user, a.forschung, a.ziel_stufe),
          'bedarf', public._forschung_bedarf(a.forschung, a.ziel_stufe),
          'abbrechbar', a.ziel_stufe = (select max(a2.ziel_stufe) from public.forschungsauftraege a2
                                        where a2.user_id = p_user and a2.forschung = a.forschung))
          order by (a.start is null), a.ende, a.id)
        from public.forschungsauftraege a join public.forschung_typen f on f.id = a.forschung
        where a.user_id = p_user), '[]'))
$function$;
revoke execute on function public._forschung_stand(uuid) from public, anon, authenticated;

CREATE OR REPLACE FUNCTION public._fortschreiben(p_user uuid, p_bis double precision)
 RETURNS void
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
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
end $function$;
revoke execute on function public._fortschreiben(uuid,double precision) from public, anon, authenticated;

CREATE OR REPLACE FUNCTION public._netz_stand(p_user uuid)
 RETURNS jsonb
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
  select (public._basis(p_user)->'kontext'->'netz') || jsonb_build_object(
    'trasse', (select jsonb_agg(s || jsonb_build_object('frei', s->>'forschung' is null or public._forschung_stufe(p_user, s->>'forschung') >= 1,
                 'forschung_name', (select f.name from public.forschung_typen f where f.id = s->>'forschung')) order by i)
               from jsonb_array_elements(public._netz_regel('trasse')) with ordinality e(s, i)),
    'weg', (select jsonb_agg(s || jsonb_build_object('frei', s->>'forschung' is null or public._forschung_stufe(p_user, s->>'forschung') >= 1,
                 'forschung_name', (select f.name from public.forschung_typen f where f.id = s->>'forschung')) order by i)
               from jsonb_array_elements(public._netz_regel('weg')) with ordinality e(s, i)),
    'ab_arche_stufe', public._netz_regel('strom_ab_arche_stufe'),
    'quelle_reichweite', public._netz_regel('quelle_reichweite'), 'umspannwerk_plus_stufe', public._netz_regel('umspannwerk_plus_stufe'),
    'felder_max', public._netz_regel('felder_max'),
    'erstattung', public._regel('abriss_erstattung'))
$function$;
revoke execute on function public._netz_stand(uuid) from public, anon, authenticated;

CREATE OR REPLACE FUNCTION public._zahlen(p_liste jsonb)
 RETURNS double precision[]
 LANGUAGE sql
 IMMUTABLE
 SET search_path TO ''
AS $function$
  -- Kern: Liste aus dem Zwischenspeicher als Feld von Zahlen
  select array(select x::float8 from jsonb_array_elements_text(p_liste) with ordinality e(x, nr) order by nr)
$function$;
revoke execute on function public._zahlen(jsonb) from public, anon, authenticated;
