-- Modul erkundung: Funktionen und ihre Rechte.
-- Aktueller Stand. Bei Änderungen diese Datei anpassen UND eine Migration anlegen;
-- die Prüfung module_pruefen.sh stellt sicher, dass beides dasselbe ergibt.

CREATE FUNCTION public._auftrag_erkundung(p_user uuid) RETURNS TABLE(id bigint, start double precision, bedarf jsonb)
    LANGUAGE sql STABLE
    SET search_path TO ''
    AS $$
  -- Laufende Erkundungen und ihr Bedarf an Arbeitern und Energie
  select ea.id, ea.start, public._regel('erkundung_bedarf')
  from public.erkundungen ea where ea.user_id = p_user and ea.start is not null
$$;

CREATE FUNCTION public._ereignis_erkundung(p_user uuid, p_zeit double precision, p_bilanz jsonb) RETURNS double precision
    LANGUAGE sql STABLE
    SET search_path TO ''
    AS $$
  -- Erkundung: nächste fertige Erkundung (pausierte zählen nicht)
  select min(ende) from public.erkundungen where user_id = p_user and ende is not null
    and id <> all(array(select jsonb_array_elements_text(p_bilanz->'erkundung_pausiert'))::bigint[])
$$;

CREATE FUNCTION public._erkundung_abschliessen(p_user uuid, p_zeit double precision) RETURNS void
    LANGUAGE plpgsql
    SET search_path TO ''
    AS $$
declare a record;
begin
  for a in select * from public.erkundungen
           where user_id = p_user and ende is not null and ende <= p_zeit + 1e-9 order by ende, id loop
    insert into public.erkundet (user_id, q, r) values (p_user, a.q, a.r) on conflict do nothing;
    delete from public.erkundungen where id = a.id;
  end loop;
  perform public._erkundung_starten(p_user, p_zeit);
end $$;

CREATE FUNCTION public._erkundung_dauer(p_user uuid, p_q integer, p_r integer) RETURNS double precision
    LANGUAGE sql STABLE
    SET search_path TO ''
    AS $$
  select ((public._regel('erkundung_dauer_start'))::text::float8
          + (public._regel('erkundung_dauer_ring'))::text::float8
            * greatest(0, (abs(p_q) + abs(p_r) + abs(p_q + p_r)) / 2 - (public._regel('erkundung_bekannt_bis'))::text::int - 1))
         * power(0.9, greatest(public._forschung_stufe(p_user, 'K4'), 1) - 1)
$$;

CREATE FUNCTION public._erkundung_kosten(p_q integer, p_r integer) RETURNS jsonb
    LANGUAGE sql STABLE
    SET search_path TO ''
    AS $$
  select jsonb_build_object(
    'kosten', (select jsonb_object_agg(key, round(value::numeric * f.x)) from jsonb_each_text(public._regel('erkundung_kosten'))),
    'punkte', round((public._regel('erkundung_punkte'))::text::numeric * f.x))
  from (select power((public._regel('erkundung_kosten_faktor'))::text::numeric,
          greatest(0, (abs(p_q) + abs(p_r) + abs(p_q + p_r)) / 2 - (public._regel('erkundung_bekannt_bis'))::text::int - 1)) as x) f
$$;

CREATE FUNCTION public._erkundung_starten(p_user uuid, p_zeit double precision) RETURNS void
    LANGUAGE plpgsql
    SET search_path TO ''
    AS $$
declare a record; aktiv int; frei jsonb; b jsonb := public._regel('erkundung_bedarf');
begin
  for a in select * from public.erkundungen where user_id = p_user and start is null order by id loop
    select count(*) into aktiv from public.erkundungen where user_id = p_user and start is not null;
    exit when aktiv >= public._forschung_stufe(p_user, 'K4');
    frei := public._bilanz(p_user, (select vorrat from public.spielstaende where user_id = p_user))->'frei';
    exit when (b->>'arbeiter')::float8 > (frei->>'arbeiter')::float8 + 1e-9
           or (b->>'energie')::float8 * greatest(0, 1 - (public._regel('forschung_bonus'))::text::float8 * public._forschung_stufe(p_user, 'E2'))
              > (frei->>'energie')::float8 + 1e-9;
    update public.erkundungen set start = p_zeit, ende = p_zeit + public._erkundung_dauer(p_user, a.q, a.r)
      where id = a.id;
  end loop;
end $$;

CREATE FUNCTION public._kachel_bekannt(p_user uuid, p_q integer, p_r integer) RETURNS boolean
    LANGUAGE sql STABLE
    SET search_path TO ''
    AS $$
  select (abs(p_q) + abs(p_r) + abs(p_q + p_r)) / 2 <= (public._regel('erkundung_bekannt_bis'))::text::int
      or exists (select 1 from public.erkundet where user_id = p_user and q = p_q and r = p_r)
$$;

CREATE FUNCTION public._pause_erkundung(p_ids bigint[], p_dauer double precision) RETURNS void
    LANGUAGE sql
    SET search_path TO ''
    AS $$
  -- Pausierte Erkundungen (zu wenig Arbeiter oder Energie): ihre Zeit läuft nicht weiter
  update public.erkundungen set start = start + p_dauer, ende = ende + p_dauer where id = any(p_ids)
$$;

CREATE FUNCTION public._stand_erkundung(p_user uuid) RETURNS jsonb
    LANGUAGE sql STABLE
    SET search_path TO ''
    AS $$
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

CREATE FUNCTION public.spiel_erkunden(p_q integer, p_r integer) RETURNS jsonb
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO ''
    AS $$
declare u uuid := public._ort(); fo uuid := public._forschungsort(public._spieler(public._ort())); st record; ek jsonb := public._erkundung_kosten(p_q, p_r);
  k jsonb := ek->'kosten'; pkt float8 := (ek->>'punkte')::float8; wartend int;
begin
  perform public._aktualisieren(u);
  select * into st from public.spielstaende where user_id = u for update;
  if public._forschung_stufe(u, 'K4') < 1 then raise exception 'Erst die Forschung Erkundung erforschen.'; end if;
  if (abs(p_q) + abs(p_r) + abs(p_q + p_r)) / 2 > st.ringe then raise exception 'Diese Kachel liegt noch außerhalb.'; end if;
  if public._kachel_bekannt(u, p_q, p_r) then raise exception 'Diese Kachel ist schon erkundet.'; end if;
  if exists (select 1 from public.erkundungen where user_id = u and q = p_q and r = p_r) then
    raise exception 'Diese Kachel wird schon erkundet.';
  end if;
  perform public._aktualisieren(fo);
  if (select forschungspunkte from public.spielstaende where user_id = fo) < pkt then raise exception 'Nicht genug Forschungspunkte (% nötig).', pkt; end if;
  perform public._bezahlen(u, k);
  update public.spielstaende set forschungspunkte = forschungspunkte - pkt where user_id = fo;
  insert into public.erkundungen (user_id, q, r, kosten, punkte) values (u, p_q, p_r, k, pkt);
  perform public._erkundung_starten(u, st.spielzeit);
  select count(*) into wartend from public.erkundungen where user_id = u and start is null;
  if wartend > (public._regel('erkundung_warteplaetze'))::text::int then
    raise exception 'Die Erkundungsliste ist voll.';
  end if;
  return public._stand(u);
end $$;

CREATE FUNCTION public.spiel_erkundung_abbrechen(p_auftrag bigint) RETURNS jsonb
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO ''
    AS $$
declare u uuid := public._ort(); fo uuid := public._forschungsort(public._spieler(public._ort())); st record; a record;
begin
  perform public._aktualisieren(u);
  select * into st from public.spielstaende where user_id = u;
  select * into a from public.erkundungen where id = p_auftrag and user_id = u;
  if not found then raise exception 'Erkundung nicht gefunden'; end if;
  perform public._gutschreiben(u, a.kosten);
  update public.spielstaende set forschungspunkte = forschungspunkte + a.punkte where user_id = fo;
  delete from public.erkundungen where id = a.id;
  perform public._erkundung_starten(u, st.spielzeit);
  return public._stand(u);
end $$;

REVOKE ALL ON FUNCTION public._auftrag_erkundung(p_user uuid) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._ereignis_erkundung(p_user uuid, p_zeit double precision, p_bilanz jsonb) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._erkundung_abschliessen(p_user uuid, p_zeit double precision) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._erkundung_dauer(p_user uuid, p_q integer, p_r integer) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._erkundung_kosten(p_q integer, p_r integer) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._erkundung_starten(p_user uuid, p_zeit double precision) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._kachel_bekannt(p_user uuid, p_q integer, p_r integer) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._pause_erkundung(p_ids bigint[], p_dauer double precision) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._stand_erkundung(p_user uuid) FROM PUBLIC;

REVOKE ALL ON FUNCTION public.spiel_erkunden(p_q integer, p_r integer) FROM PUBLIC;
GRANT ALL ON FUNCTION public.spiel_erkunden(p_q integer, p_r integer) TO authenticated;

REVOKE ALL ON FUNCTION public.spiel_erkundung_abbrechen(p_auftrag bigint) FROM PUBLIC;
GRANT ALL ON FUNCTION public.spiel_erkundung_abbrechen(p_auftrag bigint) TO authenticated;
