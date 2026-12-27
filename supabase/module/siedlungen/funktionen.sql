-- Modul siedlungen: Funktionen und ihre Rechte.
-- Aktueller Stand. Bei Änderungen diese Datei anpassen UND eine Migration anlegen;
-- die Prüfung module_pruefen.sh stellt sicher, dass beides dasselbe ergibt.

CREATE FUNCTION public._ereignis_siedlungen(p_user uuid, p_zeit double precision, p_bilanz jsonb) RETURNS double precision
    LANGUAGE sql STABLE
    SET search_path TO ''
    AS $$
  -- Siedlungen: Ende einer Schwerpunkt-Umstellung und nächste fertige Siedlerkapsel
  select least(
    (select schwerpunkt_ab from public.spielstaende where user_id = p_user and schwerpunkt_ab > p_zeit),
    (select min(ende) from public.kapseln where user_id = public._spieler(p_user) and ende is not null
       and p_user = public._expeditionsort(public._spieler(p_user))))
$$;

CREATE FUNCTION public._gruenden_sperre(p_spieler uuid, p_x integer, p_y integer, p_nr integer DEFAULT 0) RETURNS text
    LANGUAGE sql STABLE
    SET search_path TO ''
    AS $$
  select case
    when not public._kontinent_bekannt(p_spieler, p_x, p_y, p_nr) then 'Das Feld ist noch nicht erkundet.'
    -- Der Landeplatz eines anderen Kontinents ist immer ein Siedlungsplatz
    when not (p_nr > 0 and p_x = 0 and p_y = 0) and not public._siedlungsplatz(public._kontinent_seed(p_spieler, p_nr), p_x, p_y) then 'Hier ist kein Platz für eine Siedlung.'
    when exists (select 1 from unnest(public._siedlungen(p_spieler)) o
                 where public._ort_nr(o) = p_nr and public._feld_abstand(p_x - (public._ort_lage(o))[1], p_y - (public._ort_lage(o))[2]) < 2)
      then 'Zu nah an einer Siedlung (mindestens ein Feld Abstand).'
    when exists (select 1 from public.kapseln k where k.user_id = p_spieler and k.nr = p_nr and k.x = p_x and k.y = p_y)
      then 'Dorthin ist schon eine Kapsel unterwegs.'
  end
$$;

CREATE FUNCTION public._kacheln_genutzt(p_spieler uuid, p_nr integer DEFAULT 0) RETURNS integer
    LANGUAGE sql STABLE
    SET search_path TO ''
    AS $$
  select coalesce((select sum(public._kacheln_bei(public._ringe_geplant(o))) from unnest(public._siedlungen(p_spieler)) o
                   where public._ort_nr(o) = p_nr and exists (select 1 from public.spielstaende s where s.user_id = o)), 0)::int
       + (select count(*) from public.kapseln k where k.user_id = p_spieler and k.nr = p_nr and k.ende is not null)::int
         * public._kacheln_bei(3)
$$;

CREATE FUNCTION public._kapsel_kosten(p_spieler uuid) RETURNS jsonb
    LANGUAGE sql STABLE
    SET search_path TO ''
    AS $$
  select jsonb_object_agg(key, value::numeric * power(2, n))
  from jsonb_each_text(public._kontinent_regel('kapsel_kosten')),
       (select (select count(*) from public.siedlungen where user_id = p_spieler)
             + (select count(*) from public.kapseln where user_id = p_spieler) as n) z
$$;

CREATE FUNCTION public._kapseln_abschliessen(p_user uuid, p_zeit double precision, p_bis double precision) RETURNS void
    LANGUAGE plpgsql
    SET search_path TO ''
    AS $$
declare k record; sp uuid := public._spieler(p_user); neu uuid; nr int; st record;
begin
  if p_user <> public._expeditionsort(sp) then return; end if;
  select * into st from public.spielstaende where user_id = p_user;
  for k in select * from public.kapseln where user_id = sp and ende is not null and ende <= p_zeit + 1e-9 order by ende, id loop
    nr := (select count(*) from public.siedlungen where user_id = sp) + 2;
    insert into public.siedlungen (user_id, nr, x, y, name) values (sp, k.nr, k.x, k.y, 'Siedlung ' || nr) returning id into neu;
    -- Uhr der neuen Siedlung läuft ab jetzt gleich mit den anderen
    insert into public.spielstaende (user_id, vorrat, spieler, spielzeit, echtzeit, zeitfaktor)
      values (neu, public._regel('startvorrat'), sp, p_bis, now(), st.zeitfaktor);
    insert into public.orte (user_id, seed, generator_version)
      select neu, public._seed_ableiten(case when k.nr = 0 then o.seed else public._kontinent_seed(sp, k.nr) end, 'siedlung', k.x, k.y), o.generator_version from public.orte o where o.user_id = sp;
    insert into public.gebaeude (user_id, typ, q, r, stufe) values (neu, 'arche', 0, 0, 1);
    perform public._vorkommen_verteilen(neu, 1, 3, (public._regel('vorkommen_start'))::text::int);
    -- Die Umgebung der neuen Siedlung ist bekannt
    insert into public.kontinent_erkundet (user_id, nr, x, y)
      select sp, k.nr, k.x + d.dx, k.y + d.dy from (values (0,0),(1,0),(-1,0),(0,1),(0,-1),(1,-1),(-1,1)) d(dx, dy)
      where ((k.x + d.dx) || ',' || (k.y + d.dy)) = any(public._kontinent_felder(sp, k.nr))
      on conflict do nothing;
    delete from public.kapseln where id = k.id;
  end loop;
end $$;

CREATE FUNCTION public._mod_siedlungen(p_ort uuid, p_kontext jsonb) RETURNS TABLE(gebaeude_id bigint, wert text, rohstoff text, faktor double precision)
    LANGUAGE sql STABLE
    SET search_path TO ''
    AS $$
  -- Schwerpunkt: Gebäude des Schwerpunkts produzieren mehr; reiche Lage: ein Rohstoff wird stärker gefördert
  select g.id, 'erzeugt', null::text, 1 + (public._kontinent_regel('schwerpunkt_bonus'))::text::float8
    from public.gebaeude g where g.user_id = p_ort and g.stufe >= 1
      and coalesce(public._kontinent_regel('schwerpunkte')->public._schwerpunkt_aktiv(p_ort), '[]') ? g.typ
  union all
  select null, 'erzeugt', public._ort_reich(p_ort), 1 + (public._kontinent_regel('lage_bonus'))::text::float8
    where public._ort_reich(p_ort) is not null
$$;

CREATE FUNCTION public._ort_lage(p_ort uuid) RETURNS integer[]
    LANGUAGE sql STABLE
    SET search_path TO ''
    AS $$
  select coalesce((select array[s.x, s.y] from public.siedlungen s where s.id = p_ort), array[0, 0])
$$;

CREATE FUNCTION public._ort_nr(p_ort uuid) RETURNS integer
    LANGUAGE sql STABLE
    SET search_path TO ''
    AS $$
  -- Kontinent, auf dem die Siedlung liegt (0 = Startkontinent)
  select coalesce((select s.nr from public.siedlungen s where s.id = p_ort), 0)
$$;

CREATE FUNCTION public._ort_reich(p_ort uuid) RETURNS text
    LANGUAGE sql STABLE
    SET search_path TO ''
    AS $$
  select public._kontinent_lage(public._kontinent_seed(p_ort, public._ort_nr(p_ort)), (public._ort_lage(p_ort))[1], (public._ort_lage(p_ort))[2],
    public._planet_zone(p_ort, public._ort_nr(p_ort)))
$$;

CREATE FUNCTION public._schwerpunkt_aktiv(p_ort uuid) RETURNS text
    LANGUAGE sql STABLE
    SET search_path TO ''
    AS $$
  select s.schwerpunkt from public.spielstaende s
  where s.user_id = p_ort and s.schwerpunkt is not null and coalesce(s.schwerpunkt_ab, 0) <= s.spielzeit + 1e-9
    and s.ringe <= (public._kontinent_regel('schwerpunkt_ringe_max'))::text::int
$$;

CREATE FUNCTION public._schwerpunkt_stand(p_ort uuid) RETURNS jsonb
    LANGUAGE sql STABLE
    SET search_path TO ''
    AS $$
  select jsonb_build_object(
    'wahl', s.schwerpunkt, 'ab', s.schwerpunkt_ab, 'aktiv', public._schwerpunkt_aktiv(p_ort),
    'arten', public._kontinent_regel('schwerpunkte'), 'bonus', public._kontinent_regel('schwerpunkt_bonus'),
    'ringe_max', public._kontinent_regel('schwerpunkt_ringe_max'),
    'wechsel_kosten', public._kontinent_regel('schwerpunkt_wechsel_kosten'),
    'wechsel_zeit', public._kontinent_regel('schwerpunkt_wechsel_zeit'),
    'reich', public._ort_reich(p_ort), 'reich_bonus', public._kontinent_regel('lage_bonus'))
  from public.spielstaende s where s.user_id = p_ort
$$;

CREATE FUNCTION public._siedlungen(p_spieler uuid) RETURNS uuid[]
    LANGUAGE sql STABLE
    SET search_path TO ''
    AS $$
  select array[p_spieler] || coalesce(array(select s.id from public.siedlungen s where s.user_id = p_spieler order by s.id), '{}')
$$;

CREATE FUNCTION public._siedlungsplatz(p_seed text, p_x integer, p_y integer) RETURNS boolean
    LANGUAGE sql STABLE
    SET search_path TO ''
    AS $$
  select (p_x <> 0 or p_y <> 0)
     and public._kontinent_gelaende(p_seed, p_x, p_y) in ('Ebene', 'Wald', 'Hügel')
     and public._zufall(p_seed, 'siedlungsplatz', p_x, p_y) < (public._kontinent_regel('siedlungsplatz_anteil'))::text::float8
$$;

CREATE FUNCTION public._stand_siedlungen(p_user uuid) RETURNS jsonb
    LANGUAGE sql STABLE
    SET search_path TO ''
    AS $$
  -- Anzeige: Siedlungen des Spielers, Schwerpunkt und gemeinsamer Kachelvorrat
  select jsonb_build_object(
    'siedlung', p_user,
    'siedlungen', (select jsonb_agg(jsonb_build_object('id', o, 'nr', public._ort_nr(o), 'x', (public._ort_lage(o))[1], 'y', (public._ort_lage(o))[2],
      'name', coalesce((select name from public.siedlungen where id = o), 'Hauptsiedlung'),
      'ringe', (select ringe from public.spielstaende where user_id = o)) order by i)
    from unnest(public._siedlungen(public._spieler(p_user))) with ordinality u(o, i)),
    'schwerpunkt', public._schwerpunkt_stand(p_user),
    'kacheln', jsonb_build_object('genutzt', public._kacheln_genutzt(public._spieler(p_user), public._ort_nr(p_user)),
                                  'max', public._planet_kapazitaet(public._spieler(p_user), public._ort_nr(p_user))->'kacheln'))
  from public.spielstaende s where s.user_id = p_user
$$;

CREATE FUNCTION public.spiel_kapsel_bauen() RETURNS jsonb
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO ''
    AS $$
declare sp uuid := auth.uid(); u uuid; st record; k jsonb; ab float8;
begin
  perform public._alle_aktualisieren(sp);
  u := public._expeditionsort(sp);
  select * into st from public.spielstaende where user_id = u for update;
  if public._forschung_stufe(sp, 'K5') < 1 then raise exception 'Erst die Forschung Siedlerkapsel erforschen.'; end if;
  if public._zentrum_stufe(sp) < 1 then raise exception 'Erst ein Expeditionszentrum bauen.'; end if;
  if (select count(*) from public.siedlungen where user_id = sp) + 1 + (select count(*) from public.kapseln where user_id = sp)
     >= public._planet_siedlungen_max(sp) then
    raise exception 'Mehr als % Siedlungen gehen nicht.', public._planet_siedlungen_max(sp);
  end if;
  k := public._kapsel_kosten(sp);
  perform public._bezahlen(u, k);
  select greatest(st.spielzeit, coalesce(max(fertig), 0)) into ab from public.kapseln where user_id = sp;
  insert into public.kapseln (user_id, fertig, kosten) values (sp, ab + (public._kontinent_regel('kapsel_bauzeit'))::text::float8, k);
  return public._stand(public._ort());
end $$;

CREATE FUNCTION public.spiel_kapsel_senden(p_x integer, p_y integer, p_nr integer DEFAULT 0) RETURNS jsonb
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO ''
    AS $$
declare sp uuid := auth.uid(); u uuid; st record; kid bigint; sperre text; lage int[]; platz jsonb;
begin
  perform public._alle_aktualisieren(sp);
  u := public._expeditionsort(sp);
  select * into st from public.spielstaende where user_id = u for update;
  if not public._planet_entdeckt(sp, p_nr) then raise exception 'Dieser Kontinent ist noch nicht entdeckt.'; end if;
  sperre := public._gruenden_sperre(sp, p_x, p_y, p_nr);
  if sperre is not null then raise exception '%', sperre; end if;
  platz := public._planet_kapazitaet(sp, p_nr);
  if (select count(*) from unnest(public._siedlungen(sp)) o where public._ort_nr(o) = p_nr)
     + (select count(*) from public.kapseln where user_id = sp and nr = p_nr and ende is not null) >= (platz->>'siedlungen')::int then
    raise exception 'Auf diesen Kontinent passen höchstens % Siedlungen.', platz->>'siedlungen';
  end if;
  if public._kacheln_genutzt(sp, p_nr) + public._kacheln_bei(3) > (platz->>'kacheln')::int then
    raise exception 'Der Kachelvorrat des Kontinents reicht nicht für eine neue Siedlung.';
  end if;
  select id into kid from public.kapseln where user_id = sp and ende is null and fertig <= st.spielzeit + 1e-9 order by id limit 1;
  if kid is null then raise exception 'Keine Siedlerkapsel bereit.'; end if;
  if p_nr > 0 then
    -- Auf einen anderen Kontinent bringt eine Landefähre die Kapsel
    perform public._faehre_starten(sp);
    update public.kapseln set nr = p_nr, x = p_x, y = p_y, start = st.spielzeit, ende = st.spielzeit + public._faehre_dauer(sp) where id = kid;
    return public._stand(public._ort());
  end if;
  lage := public._ort_lage(u);
  update public.kapseln set x = p_x, y = p_y, start = st.spielzeit,
    ende = st.spielzeit + public._feld_abstand(p_x - lage[1], p_y - lage[2]) * (public._kontinent_regel('kapsel_reise_feld'))::text::float8
    where id = kid;
  return public._stand(public._ort());
end $$;

CREATE FUNCTION public.spiel_schwerpunkt(p_art text) RETURNS jsonb
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO ''
    AS $$
declare u uuid := public._ort(); st record;
begin
  perform public._alle_aktualisieren(public._spieler(u));
  select * into st from public.spielstaende where user_id = u for update;
  if not (public._kontinent_regel('schwerpunkte') ? p_art) then raise exception 'Unbekannter Schwerpunkt.'; end if;
  if st.schwerpunkt = p_art then raise exception 'Diesen Schwerpunkt hat die Siedlung schon.'; end if;
  if st.ringe > (public._kontinent_regel('schwerpunkt_ringe_max'))::text::int then
    raise exception 'Schwerpunkte gibt es nur für Siedlungen mit höchstens % Ringen.', public._kontinent_regel('schwerpunkt_ringe_max');
  end if;
  if st.schwerpunkt is null then
    update public.spielstaende set schwerpunkt = p_art, schwerpunkt_ab = st.spielzeit where user_id = u;
  else
    perform public._bezahlen(u, public._kontinent_regel('schwerpunkt_wechsel_kosten'));
    update public.spielstaende set schwerpunkt = p_art,
      schwerpunkt_ab = st.spielzeit + (public._kontinent_regel('schwerpunkt_wechsel_zeit'))::text::float8 where user_id = u;
  end if;
  return public._stand(u);
end $$;

CREATE FUNCTION public.spiel_siedlung_waehlen(p_ort uuid) RETURNS jsonb
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO ''
    AS $$
declare sp uuid := auth.uid();
begin
  if sp is null then raise exception 'Nicht eingeloggt'; end if;
  perform public._spieler_sperren(sp);  -- vor dem Schreiben, sonst blockieren sich gleichzeitige Anfragen
  if not (p_ort = any(public._siedlungen(sp))) then raise exception 'Diese Siedlung gibt es nicht.'; end if;
  insert into public.spieler_wahl (user_id, ort) values (sp, p_ort) on conflict (user_id) do update set ort = excluded.ort;
  perform public._alle_aktualisieren(sp);
  return public._stand(p_ort);
end $$;

REVOKE ALL ON FUNCTION public._ereignis_siedlungen(p_user uuid, p_zeit double precision, p_bilanz jsonb) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._gruenden_sperre(p_spieler uuid, p_x integer, p_y integer, p_nr integer) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._kacheln_genutzt(p_spieler uuid, p_nr integer) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._kapsel_kosten(p_spieler uuid) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._kapseln_abschliessen(p_user uuid, p_zeit double precision, p_bis double precision) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._mod_siedlungen(p_ort uuid, p_kontext jsonb) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._ort_lage(p_ort uuid) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._ort_nr(p_ort uuid) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._ort_reich(p_ort uuid) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._schwerpunkt_aktiv(p_ort uuid) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._schwerpunkt_stand(p_ort uuid) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._siedlungen(p_spieler uuid) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._siedlungsplatz(p_seed text, p_x integer, p_y integer) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._stand_siedlungen(p_user uuid) FROM PUBLIC;

GRANT ALL ON FUNCTION public.spiel_kapsel_bauen() TO authenticated;

REVOKE ALL ON FUNCTION public.spiel_kapsel_senden(p_x integer, p_y integer, p_nr integer) FROM PUBLIC;
GRANT ALL ON FUNCTION public.spiel_kapsel_senden(p_x integer, p_y integer, p_nr integer) TO authenticated;

GRANT ALL ON FUNCTION public.spiel_schwerpunkt(p_art text) TO authenticated;

GRANT ALL ON FUNCTION public.spiel_siedlung_waehlen(p_ort uuid) TO authenticated;
