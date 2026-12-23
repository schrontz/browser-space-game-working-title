-- Andockstelle „Anzeige“ (#48, Schritt 4d)
-- _stand liefert dem Browser alles in einem großen JSON. Bisher stand jeder Abschnitt direkt in _stand. Jetzt liefert
-- jedes Modul seinen Teil über _stand_<modul>, und die Sammel-Funktion _stand_module fügt alle zusammen (eine Zeile
-- je Modul). Das JSON für den Browser bleibt Feld für Feld gleich.

create or replace function public._stand_gebaeude(p_user uuid) returns jsonb
language sql stable set search_path = '' as $$
  -- Anzeige: Gebäude, Bauaufträge, Bauliste und ihre Spielwerte
  select jsonb_build_object(
    'leistung_stufen', public._regel('leistung_stufen'),
    'bauliste_plaetze', jsonb_build_object(
    'gleichzeitig', public._regel('auftraege_gleichzeitig'), 'warteplaetze', public._regel('auftraege_warteplaetze')),
    'abriss_erstattung', public._regel('abriss_erstattung'),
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

create or replace function public._stand_welt(p_user uuid) returns jsonb
language sql stable set search_path = '' as $$
  -- Anzeige: Vorkommen und Rohstoffgehalt der Kacheln
  select jsonb_build_object(
    'vorkommen_bonus', public._regel('vorkommen_bonus'),
    'gehalt_rohstoffe', public._regel('gehalt_rohstoffe'),
    'gehalt_stufen', public._regel('gehalt_stufen'),
    -- Gehalt nur für bekannte Kacheln; unerkundete zeigen nur den Rohstoff, den eine Mine dort abbaut,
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
    'vorkommen', coalesce((
    select jsonb_agg(jsonb_build_object('q', v.q, 'r', v.r, 'rohstoff', v.rohstoff))
    from public.vorkommen v where v.user_id = p_user
      and (public._kachel_bekannt(p_user, v.q, v.r) or exists (select 1 from public.gebaeude g
           join public.gebaeude_typen t on t.id = g.typ
           where g.user_id = p_user and g.q = v.q and g.r = v.r and t.braucht_vorkommen = v.rohstoff))), '[]'))
  from public.spielstaende s where s.user_id = p_user
$$;

create or replace function public._stand_forschung(p_user uuid) returns jsonb
language sql stable set search_path = '' as $$
  -- Anzeige: Forschungsbaum und laufende Forschungen
  select jsonb_build_object(
    'forschung', public._forschung_stand(public._forschungsort(public._spieler(p_user))))
  from public.spielstaende s where s.user_id = p_user
$$;

create or replace function public._stand_erkundung(p_user uuid) returns jsonb
language sql stable set search_path = '' as $$
  -- Anzeige: Erkundung der Kacheln
  select jsonb_build_object(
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
      from public.erkundungen e where e.user_id = p_user), '[]')))
  from public.spielstaende s where s.user_id = p_user
$$;

create or replace function public._stand_kontinent(p_user uuid) returns jsonb
language sql stable set search_path = '' as $$
  -- Anzeige: Kontinent, Trupps und Expeditionen
  select jsonb_build_object(
    'expedition', public._expedition_stand(p_user))
  from public.spielstaende s where s.user_id = p_user
$$;

create or replace function public._stand_siedlungen(p_user uuid) returns jsonb
language sql stable set search_path = '' as $$
  -- Anzeige: Siedlungen des Spielers, Schwerpunkt und gemeinsamer Kachelvorrat
  select jsonb_build_object(
    -- Siedlungen des Spielers und gemeinsamer Kachelvorrat,
    'siedlung', p_user,
    'siedlungen', (select jsonb_agg(jsonb_build_object('id', o, 'x', (public._ort_lage(o))[1], 'y', (public._ort_lage(o))[2],
      'name', coalesce((select name from public.siedlungen where id = o), 'Hauptsiedlung'),
      'ringe', (select ringe from public.spielstaende where user_id = o)) order by i)
    from unnest(public._siedlungen(public._spieler(p_user))) with ordinality u(o, i)),
    'schwerpunkt', public._schwerpunkt_stand(p_user),
    'kacheln', jsonb_build_object('genutzt', public._kacheln_genutzt(public._spieler(p_user)),
    'max', public._kontinent_regel('kacheln_max')))
  from public.spielstaende s where s.user_id = p_user
$$;

create or replace function public._stand_logistik(p_user uuid) returns jsonb
language sql stable set search_path = '' as $$
  -- Anzeige: Transporte und Routen
  select jsonb_build_object(
    'logistik', public._logistik_stand(p_user))
  from public.spielstaende s where s.user_id = p_user
$$;

create or replace function public._stand_netz(p_user uuid) returns jsonb
language sql stable set search_path = '' as $$
  -- Anzeige: Stromtrassen und Wege
  select jsonb_build_object(
    'netz', public._netz_stand(p_user))
  from public.spielstaende s where s.user_id = p_user
$$;

create or replace function public._stand_module(p_user uuid) returns jsonb
language sql stable set search_path = '' as $$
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
$$;

CREATE OR REPLACE FUNCTION public._stand(p_user uuid) RETURNS jsonb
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

revoke execute on function
  public._stand_gebaeude(uuid), public._stand_welt(uuid), public._stand_forschung(uuid), public._stand_erkundung(uuid), public._stand_kontinent(uuid), public._stand_siedlungen(uuid), public._stand_logistik(uuid), public._stand_netz(uuid),
  public._stand_module(uuid)
  from public, anon, authenticated;
