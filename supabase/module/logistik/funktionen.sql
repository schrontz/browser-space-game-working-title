-- Modul logistik: Funktionen und ihre Rechte.
-- Aktueller Stand. Bei Änderungen diese Datei anpassen UND eine Migration anlegen;
-- die Prüfung module_pruefen.sh stellt sicher, dass beides dasselbe ergibt.

CREATE FUNCTION public._abzug_logistik(p_user uuid) RETURNS jsonb
    LANGUAGE sql STABLE
    SET search_path TO ''
    AS $$
  -- Transporter unterwegs: binden Arbeiter und Energie der Startsiedlung
  select jsonb_build_object('modul', 'logistik',
    'arbeiter', n * (public._kontinent_regel('transport_arbeiter'))::text::float8,
    'energie', n * (public._kontinent_regel('transport_energie'))::text::float8)
  from (select count(*)::float8 as n from public.transporte tr where tr.user_id = p_user and not tr.frei) x
$$;

CREATE FUNCTION public._ereignis_logistik(p_user uuid, p_zeit double precision, p_bilanz jsonb) RETURNS double precision
    LANGUAGE sql STABLE
    SET search_path TO ''
    AS $$
  -- Logistik: Ankunft hier, Rückkehr hierher, fällige Routen von hier. Dazu die frühestmögliche Ankunft der nächsten Fahrt
  -- einer Route hierher: Dort wartet diese Siedlung, bis die andere so weit gerechnet ist.
  select least(
    (select min(ankunft) from public.transporte where ort_nach = p_user and not geliefert),
    (select min(zurueck) from public.transporte where user_id = p_user and not frei),
    (select min(naechste) from public.routen where user_id = p_user),
    (select min(r.naechste + public._transport_fahrzeit(r.user_id, p_user)) from public.routen r where r.ort_nach = p_user))
$$;

CREATE FUNCTION public._logistik_stand(p_ort uuid) RETURNS jsonb
    LANGUAGE sql STABLE
    SET search_path TO ''
    AS $$
  select jsonb_build_object(
    'stufe', public._logistik_stufe(p_ort),
    'ladung_max', public._transport_ladung_max(p_ort),
    'fahrt_feld', public._kontinent_regel('transport_fahrt_feld'),
    'arbeiter', public._kontinent_regel('transport_arbeiter'),
    'energie', public._kontinent_regel('transport_energie'),
    'unterwegs', coalesce((select jsonb_agg(jsonb_build_object('id', t.id, 'von', t.user_id, 'nach', t.ort_nach, 'ladung', t.ladung,
        'start', t.start, 'ankunft', t.ankunft, 'zurueck', t.zurueck, 'geliefert', t.geliefert, 'route', t.route_id) order by t.ankunft)
      from public.transporte t where (t.user_id = p_ort and not t.frei) or (t.ort_nach = p_ort and not t.geliefert)), '[]'),
    'routen', coalesce((select jsonb_agg(jsonb_build_object('id', r.id, 'nach', r.ort_nach, 'rohstoff', r.rohstoff, 'menge', r.menge,
        'intervall', r.intervall, 'naechste', r.naechste, 'meldung', r.meldung) order by r.id)
      from public.routen r where r.user_id = p_ort), '[]'))
$$;

CREATE FUNCTION public._logistik_stufe(p_ort uuid) RETURNS integer
    LANGUAGE sql STABLE
    SET search_path TO ''
    AS $$
  select coalesce(max(stufe), 0) from public.gebaeude where user_id = p_ort and typ = 'logistikzentrum'
$$;

CREATE FUNCTION public._stand_logistik(p_user uuid) RETURNS jsonb
    LANGUAGE sql STABLE
    SET search_path TO ''
    AS $$
  -- Anzeige: Transporte und Routen
  select jsonb_build_object(
    'logistik', public._logistik_stand(p_user))
  from public.spielstaende s where s.user_id = p_user
$$;

CREATE FUNCTION public._transport_fahrzeit(p_von uuid, p_nach uuid) RETURNS double precision
    LANGUAGE plpgsql STABLE
    SET search_path TO ''
    AS $$
  -- Einfache Fahrt zwischen zwei Siedlungen in Spielsekunden, mindestens ein Feld
declare a int[] := public._ort_lage(p_von); b int[] := public._ort_lage(p_nach);
begin
  return greatest(1, public._feld_abstand(a[1] - b[1], a[2] - b[2])) * (public._kontinent_regel('transport_fahrt_feld'))::text::float8;
end $$;

CREATE FUNCTION public._transport_ladung_max(p_ort uuid) RETURNS double precision
    LANGUAGE sql STABLE
    SET search_path TO ''
    AS $$
  select case when public._logistik_stufe(p_ort) < 1 then 0
    else (public._kontinent_regel('transport_ladung'))::text::float8 * power(1.32, public._logistik_stufe(p_ort) - 1) end
$$;

CREATE FUNCTION public._transport_starten(p_von uuid, p_nach uuid, p_ladung jsonb, p_zeit double precision, p_route bigint) RETURNS text
    LANGUAGE plpgsql
    SET search_path TO ''
    AS $$
declare v jsonb; fr jsonb; d float8; kv record; summe float8 := 0;
begin
  if p_von = p_nach then return 'Start und Ziel sind dieselbe Siedlung.'; end if;
  if public._spieler(p_von) <> public._spieler(p_nach) then return 'Diese Siedlung gehört dir nicht.'; end if;
  if public._ort_nr(p_von) <> public._ort_nr(p_nach) then return 'Transporter fahren nur über Land, nicht zu anderen Kontinenten.'; end if;
  if public._logistik_stufe(p_von) < 1 then return 'Die Startsiedlung braucht ein Logistikzentrum.'; end if;
  if (select count(*) from public.transporte where user_id = p_von and not frei) >= public._logistik_stufe(p_von) then
    return 'Kein Transporter frei.';
  end if;
  for kv in select key, value::float8 as m from jsonb_each_text(p_ladung) loop
    if not (public._regel('rohstoffe') ? kv.key) then return 'Unbekannter Rohstoff.'; end if;
    if kv.m <= 0 then return 'Die Menge muss größer als 0 sein.'; end if;
    summe := summe + kv.m;
  end loop;
  if summe > public._transport_ladung_max(p_von) + 1e-9 then
    return 'Ein Transporter fasst höchstens ' || round(public._transport_ladung_max(p_von)) || '.';
  end if;
  select vorrat into v from public.spielstaende where user_id = p_von;
  fr := public._bilanz(p_von, v)->'frei';
  if (fr->>'arbeiter')::float8 + 1e-9 < (public._kontinent_regel('transport_arbeiter'))::text::float8
     or (fr->>'energie')::float8 + 1e-9 < (public._kontinent_regel('transport_energie'))::text::float8 then
    return 'Zu wenig freie Arbeiter oder Energie (' || public._kontinent_regel('transport_arbeiter')::text || ' Arbeiter und '
      || public._kontinent_regel('transport_energie')::text || ' Energie nötig).';
  end if;
  for kv in select key, value::float8 as m from jsonb_each_text(p_ladung) loop
    if coalesce((v->>kv.key)::float8, 0) + 1e-6 < kv.m then return 'Nicht genug ' || kv.key || ' im Lager.'; end if;
  end loop;
  perform public._bezahlen(p_von, p_ladung);
  d := public._transport_fahrzeit(p_von, p_nach);
  insert into public.transporte (user_id, ort_nach, ladung, start, ankunft, zurueck, route_id)
    values (p_von, p_nach, p_ladung, p_zeit, p_zeit + d, p_zeit + 2 * d, p_route);
  return null;
end $$;

CREATE FUNCTION public._transporte_abschliessen(p_ort uuid, p_zeit double precision) RETURNS void
    LANGUAGE plpgsql
    SET search_path TO ''
    AS $$
declare t record; ro record; grund text;
begin
  for t in select * from public.transporte where ort_nach = p_ort and not geliefert and ankunft <= p_zeit + 1e-9 order by ankunft, id loop
    perform public._gutschreiben(p_ort, t.ladung);
    update public.transporte set geliefert = true where id = t.id;
  end loop;
  update public.transporte set frei = true where user_id = p_ort and not frei and zurueck <= p_zeit + 1e-9;
  delete from public.transporte where user_id = p_ort and frei and geliefert;
  for ro in select * from public.routen where user_id = p_ort and naechste <= p_zeit + 1e-9 order by naechste, id loop
    grund := public._transport_starten(p_ort, ro.ort_nach, jsonb_build_object(ro.rohstoff, ro.menge), ro.naechste, ro.id);
    update public.routen set naechste = ro.naechste + ro.intervall,
      meldung = case when grund is null then null else 'Letzte Fahrt fiel aus: ' || grund end where id = ro.id;
  end loop;
end $$;

CREATE FUNCTION public.spiel_liefern(p_nach uuid, p_rohstoff text, p_menge double precision) RETURNS jsonb
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO ''
    AS $$
declare u uuid := public._ort(); st record; grund text;
begin
  perform public._alle_aktualisieren(public._spieler(u));
  select * into st from public.spielstaende where user_id = u for update;
  grund := public._transport_starten(u, p_nach, jsonb_build_object(p_rohstoff, p_menge), st.spielzeit, null);
  if grund is not null then raise exception '%', grund; end if;
  return public._stand(u);
end $$;

CREATE FUNCTION public.spiel_route(p_nach uuid, p_rohstoff text, p_menge double precision, p_stunden double precision) RETURNS jsonb
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO ''
    AS $$
declare u uuid := public._ort(); st record;
begin
  perform public._alle_aktualisieren(public._spieler(u));
  select * into st from public.spielstaende where user_id = u for update;
  if not (p_nach = any(public._siedlungen(public._spieler(u)))) or p_nach = u then raise exception 'Ungültiges Ziel.'; end if;
  if public._ort_nr(p_nach) <> public._ort_nr(u) then raise exception 'Transporter fahren nur über Land, nicht zu anderen Kontinenten.'; end if;
  if not (public._regel('rohstoffe') ? p_rohstoff) then raise exception 'Unbekannter Rohstoff.'; end if;
  if p_menge <= 0 or p_menge > public._transport_ladung_max(u) + 1e-9 then
    raise exception 'Menge zwischen 1 und % (so viel fasst ein Transporter).', round(public._transport_ladung_max(u));
  end if;
  if p_stunden < 1 then raise exception 'Höchstens eine Fahrt pro Stunde.'; end if;
  if (select count(*) from public.routen where user_id = u) >= (public._kontinent_regel('routen_max'))::text::int then
    raise exception 'Mehr als % Routen je Siedlung gehen nicht.', public._kontinent_regel('routen_max');
  end if;
  insert into public.routen (user_id, ort_nach, rohstoff, menge, intervall, naechste)
    values (u, p_nach, p_rohstoff, p_menge, p_stunden * 3600, st.spielzeit);
  perform public._transporte_abschliessen(u, st.spielzeit);
  return public._stand(u);
end $$;

CREATE FUNCTION public.spiel_route_loeschen(p_route bigint) RETURNS jsonb
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO ''
    AS $$
declare u uuid := public._ort();
begin
  perform public._alle_aktualisieren(public._spieler(u));
  delete from public.routen where id = p_route and user_id = u;
  return public._stand(u);
end $$;

REVOKE ALL ON FUNCTION public._abzug_logistik(p_user uuid) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._ereignis_logistik(p_user uuid, p_zeit double precision, p_bilanz jsonb) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._logistik_stand(p_ort uuid) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._logistik_stufe(p_ort uuid) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._stand_logistik(p_user uuid) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._transport_fahrzeit(p_von uuid, p_nach uuid) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._transport_ladung_max(p_ort uuid) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._transport_starten(p_von uuid, p_nach uuid, p_ladung jsonb, p_zeit double precision, p_route bigint) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._transporte_abschliessen(p_ort uuid, p_zeit double precision) FROM PUBLIC;

GRANT ALL ON FUNCTION public.spiel_liefern(p_nach uuid, p_rohstoff text, p_menge double precision) TO authenticated;

GRANT ALL ON FUNCTION public.spiel_route(p_nach uuid, p_rohstoff text, p_menge double precision, p_stunden double precision) TO authenticated;

GRANT ALL ON FUNCTION public.spiel_route_loeschen(p_route bigint) TO authenticated;
