-- Modul planeten: Funktionen und ihre Rechte.
-- Aktueller Stand. Bei Änderungen diese Datei anpassen UND eine Migration anlegen;
-- die Prüfung module_pruefen.sh stellt sicher, dass beides dasselbe ergibt.

CREATE FUNCTION public._planet_regel(p_name text) RETURNS jsonb
    LANGUAGE sql STABLE
    SET search_path TO ''
    AS $$
  select wert from public.regeln where bereich = 'planet' and name = p_name
$$;

CREATE FUNCTION public._planet_seed(p_user uuid) RETURNS text
    LANGUAGE sql STABLE
    SET search_path TO ''
    AS $$
  select public._seed_ableiten(o.seed, 'planet', 0, 0) from public.orte o where o.user_id = public._spieler(p_user)
$$;

CREATE FUNCTION public._planet_steckbrief(p_user uuid) RETURNS jsonb
    LANGUAGE sql STABLE
    SET search_path TO ''
    AS $$
  -- Einzige Stelle, die andere Module nach dem Planeten fragen (docs/planeten-steckbrief.md).
  -- Hier die feste Heimat, für alle gleich. Die übrigen Planeten rechnet das Modul sonnensystem aus dem Seed aus.
  select public._planet_werte(public._planet_regel('heimat'))
$$;

CREATE FUNCTION public._planet_werte(p_steckbrief jsonb) RETURNS jsonb
    LANGUAGE sql IMMUTABLE
    SET search_path TO ''
    AS $$
  -- Ergänzt die beiden ausgerechneten Werte eines Steckbriefs: Schwerkraft und mittlere Temperatur in °C
  select p_steckbrief || jsonb_build_object(
    'schwerkraft', (p_steckbrief->>'groesse')::float8 * (p_steckbrief->>'dichte')::float8,
    'temperatur', round((255 * power((p_steckbrief->>'einstrahlung')::float8, 0.25) - 273 + (p_steckbrief->>'treibhaus')::float8)::numeric))
$$;

CREATE FUNCTION public._planet_abstand(p_breite1 double precision, p_laenge1 double precision, p_breite2 double precision, p_laenge2 double precision) RETURNS double precision
    LANGUAGE sql IMMUTABLE
    SET search_path TO ''
    AS $$
  -- Winkel zwischen zwei Punkten auf der Kugel in Grad
  select degrees(acos(least(1, greatest(-1,
    sin(radians(p_breite1)) * sin(radians(p_breite2))
    + cos(radians(p_breite1)) * cos(radians(p_breite2)) * cos(radians(p_laenge1 - p_laenge2))))))
$$;

CREATE FUNCTION public._planet_kontinente(p_seed text) RETURNS TABLE(nr integer, zone text, groesse text, radius double precision, breite double precision, laenge double precision)
    LANGUAGE plpgsql STABLE
    SET search_path TO ''
    AS $$
declare
  zonen jsonb := public._planet_regel('zonen'); groessen jsonb := public._planet_regel('groessen');
  rand float8 := (public._planet_regel('abstand_min'))::text::float8;
  start_zone text := public._planet_regel('start_zone')->>0;
  offen text[]; namen text[]; z jsonb; i int; v int; b float8; l float8; luft float8; beste float8;
  br float8[] := '{}'; la float8[] := '{}'; ra float8[] := '{}';
begin
  -- Nr. 0 ist der Startkontinent. Danach kommt jede übrige Zone einmal vor, der Rest wird aus dem Seed gewählt.
  offen := array(select x->>'name' from jsonb_array_elements(zonen) with ordinality e(x, n)
                 where x->>'name' <> start_zone order by public._zufall(p_seed, 'zone_reihe', n::int, 0), n);
  namen := array(select k from jsonb_object_keys(groessen) k order by k);
  for i in 0..(public._planet_regel('kontinente'))::text::int - 1 loop
    nr := i;
    zone := case when i = 0 then start_zone when i <= cardinality(offen) then offen[i]
      else zonen->floor(public._zufall(p_seed, 'zone', i, 0) * jsonb_array_length(zonen))::int->>'name' end;
    groesse := case when i = 0 then 'groß' else namen[1 + floor(public._zufall(p_seed, 'groesse', i, 0) * cardinality(namen))::int] end;
    radius := (groessen->>groesse)::float8;
    select x into z from jsonb_array_elements(zonen) x where x->>'name' = zone;
    -- Mehrere Versuche aus dem Seed: der erste Platz mit genug Meer ringsum gilt, sonst der mit dem meisten
    beste := null;
    for v in 0..199 loop
      b := ((z->>'von')::float8 + public._zufall(p_seed, 'breite', i, v) * ((z->>'bis')::float8 - (z->>'von')::float8))
           * case when public._zufall(p_seed, 'halbkugel', i, v) < 0.5 then -1 else 1 end;
      l := 360 * public._zufall(p_seed, 'laenge', i, v) - 180;
      select min(public._planet_abstand(b, l, br[k], la[k]) - ra[k] - radius) into luft from generate_subscripts(br, 1) k;
      if beste is null or luft > beste then beste := luft; breite := b; laenge := l; end if;
      exit when luft is null or luft >= rand;
    end loop;
    br := br || breite; la := la || laenge; ra := ra || radius;
    return next;
  end loop;
end $$;

CREATE FUNCTION public._planet_entdeckt(p_user uuid, p_nr integer) RETURNS boolean
    LANGUAGE sql STABLE
    SET search_path TO ''
    AS $$
  -- Am Anfang kennt man nur den Startkontinent, die übrigen deckt der Satellit nacheinander auf
  select coalesce(p_nr = 0 or exists (select 1 from public.planet_funde f join public.satelliten s on s.user_id = f.user_id
                                      where f.user_id = public._spieler(p_user) and f.nr = p_nr and s.fortschritt + 1e-9 >= f.ab), false)
$$;

CREATE FUNCTION public._planet_felder(p_user uuid, p_nr integer) RETURNS jsonb
    LANGUAGE sql STABLE
    SET search_path TO ''
    AS $$
  -- Umriss eines Kontinents als Sechseck-Felder, dieselben wie auf der Kontinentkarte,
  -- mit Gelände nur dort, wo man es kennt.
  select jsonb_agg(jsonb_build_object('x', a.x, 'y', a.y, 'gelaende',
           case when public._kontinent_bekannt(p_user, a.x, a.y, p_nr)
             then public._kontinent_gelaende(public._kontinent_seed(p_user, p_nr), a.x, a.y) end) order by a.x, a.y)
  from (select split_part(f, ',', 1)::int x, split_part(f, ',', 2)::int y
        from unnest(public._kontinent_felder(p_user, p_nr)) f) a
$$;

CREATE FUNCTION public._ereignis_planeten(p_user uuid, p_zeit double precision, p_bilanz jsonb) RETURNS double precision
    LANGUAGE sql STABLE
    SET search_path TO ''
    AS $$
  -- Raumfahrt: Satellit fertig gebaut oder Landefähre angekommen (in der Zeit der Siedlung mit der Startrampe)
  select least((select fertig from public.satelliten where user_id = sp and zeit is null),
               (select min(flug_ende) from public.trupps where user_id = sp and flug_ende is not null))
  from (select public._spieler(p_user) as sp) x where p_user = public._rampe_ort(sp)
$$;

CREATE FUNCTION public._faehre_dauer(p_spieler uuid) RETURNS double precision
    LANGUAGE sql STABLE
    SET search_path TO ''
    AS $$
  -- Startvorbereitung und Flug zusammen; jede Stufe der Startrampe macht es 10 % schneller
  select (public._planet_regel('faehre_dauer'))::text::float8 * public._rampe_tempo(p_spieler)
$$;

CREATE FUNCTION public._faehre_starten(p_spieler uuid) RETURNS void
    LANGUAGE plpgsql
    SET search_path TO ''
    AS $$
begin
  -- Voraussetzungen und Kosten einer Landefähre, gleich für Trupps und Siedlerkapseln
  if public._forschung_stufe(p_spieler, 'R4') < 1 then raise exception 'Erst die Forschung Landefähre erforschen.'; end if;
  if public._rampe_stufe(p_spieler) < 1 then raise exception 'Erst eine Startrampe bauen.'; end if;
  perform public._bezahlen(public._rampe_ort(p_spieler), public._raumfahrt_kosten(p_spieler, 'faehre_kosten'));
end $$;

CREATE FUNCTION public._planet_groesse(p_user uuid, p_nr integer) RETURNS text
    LANGUAGE sql STABLE
    SET search_path TO ''
    AS $$
  select case when p_nr = 0 then 'groß' else (select f.groesse from public.planet_funde f where f.user_id = public._spieler(p_user) and f.nr = p_nr) end
$$;

CREATE FUNCTION public._planet_kapazitaet(p_spieler uuid, p_nr integer) RETURNS jsonb
    LANGUAGE sql STABLE
    SET search_path TO ''
    AS $$
  -- Höchstzahl an Siedlungen und Kachelvorrat eines Kontinents
  select case when p_nr = 0 then jsonb_build_object('siedlungen', public._kontinent_regel('siedlungen_max'), 'kacheln', public._kontinent_regel('kacheln_max'))
    else public._planet_regel('kapazitaet')->public._planet_groesse(p_spieler, p_nr) end
$$;

CREATE FUNCTION public._planet_siedlungen_max(p_spieler uuid) RETURNS integer
    LANGUAGE sql STABLE
    SET search_path TO ''
    AS $$
  -- Gesamtkontingent des Planeten: das des Startkontinents und eine Siedlung je entdecktem weiteren Kontinent
  select (public._kontinent_regel('siedlungen_max'))::text::int
       + (select count(*) from public.planet_funde f where f.user_id = p_spieler and public._planet_entdeckt(p_spieler, f.nr))::int
$$;

CREATE FUNCTION public._planet_zone(p_user uuid, p_nr integer) RETURNS text
    LANGUAGE sql STABLE
    SET search_path TO ''
    AS $$
  -- Zone eines anderen Kontinents. Beim Startkontinent leer: Dort bleibt alles, wie es ist
  select f.zone from public.planet_funde f where f.user_id = public._spieler(p_user) and f.nr = p_nr
$$;

CREATE FUNCTION public._planeten_abschliessen(p_user uuid, p_zeit double precision) RETURNS void
    LANGUAGE plpgsql
    SET search_path TO ''
    AS $$
declare sp uuid := public._spieler(p_user); s record; t record;
begin
  if p_user <> public._rampe_ort(sp) then return; end if;
  select * into s from public.satelliten where user_id = sp;
  if found then
    if s.zeit is null and s.fertig <= p_zeit + 1e-9 then
      -- Satellit startet: Ab jetzt steht fest, wann er welchen Kontinent findet (von Süd nach Nord, Mitte des Kontinents)
      s.zeit := s.fertig;
      insert into public.planet_funde (user_id, nr, zone, groesse, ab)
        select sp, k.nr, k.zone, k.groesse, (k.breite + 90) / 180
        from public._planet_kontinente(public._planet_seed(sp)) k where k.nr > 0 on conflict do nothing;
    end if;
    if s.zeit is not null and s.fortschritt < 1 then
      update public.satelliten set zeit = greatest(p_zeit, s.zeit),
        fortschritt = least(1, s.fortschritt + greatest(0, p_zeit - s.zeit) / public._satellit_dauer(sp)) where user_id = sp;
    end if;
  end if;
  for t in select * from public.trupps where user_id = sp and flug_ende <= p_zeit + 1e-9 loop
    -- Gelandet: Der Landeplatz ist die Mitte des Kontinents, seine Umgebung ist bekannt
    insert into public.kontinent_erkundet (user_id, nr, x, y)
      select sp, t.nr, d.dx, d.dy from (values (0,0),(1,0),(-1,0),(0,1),(0,-1),(1,-1),(-1,1)) d(dx, dy) on conflict do nothing;
    update public.trupps set flug_start = null, flug_ende = null where id = t.id;
  end loop;
end $$;

CREATE FUNCTION public._rampe_ort(p_spieler uuid) RETURNS uuid
    LANGUAGE sql STABLE
    SET search_path TO ''
    AS $$
  -- Siedlung mit der Startrampe (ohne Startrampe die Hauptsiedlung)
  select coalesce((select g.user_id from public.gebaeude g
                   where g.user_id = any(public._siedlungen(p_spieler)) and g.typ = 'startrampe' limit 1), p_spieler)
$$;

CREATE FUNCTION public._rampe_stufe(p_spieler uuid) RETURNS integer
    LANGUAGE sql STABLE
    SET search_path TO ''
    AS $$
  select coalesce(max(stufe), 0) from public.gebaeude where user_id = any(public._siedlungen(p_spieler)) and typ = 'startrampe'
$$;

CREATE FUNCTION public._rampe_tempo(p_spieler uuid) RETURNS double precision
    LANGUAGE sql STABLE
    SET search_path TO ''
    AS $$
  select power(1 - (public._planet_regel('rampe_bonus'))::text::float8, greatest(public._rampe_stufe(p_spieler), 1) - 1)
$$;

CREATE FUNCTION public._raumfahrt_kosten(p_spieler uuid, p_regel text) RETURNS jsonb
    LANGUAGE sql STABLE
    SET search_path TO ''
    AS $$
  -- Kosten von Satellit oder Fähre; Triebwerke (R6) sparen Treibstoff
  select jsonb_object_agg(key, case when key = 'Treibstoff'
    then round(value::numeric * greatest(0, 1 - (public._planet_regel('triebwerke_bonus'))::text::numeric * public._forschung_stufe(p_spieler, 'R6')))
    else value::numeric end)
  from jsonb_each_text(public._planet_regel(p_regel))
$$;

CREATE FUNCTION public._satellit_dauer(p_spieler uuid) RETURNS double precision
    LANGUAGE sql STABLE
    SET search_path TO ''
    AS $$
  -- So lange braucht der Satellit für den ganzen Planeten; Fernerkundung (R5) macht ihn schneller
  select (public._planet_regel('satellit_dauer'))::text::float8
         * power(1 - (public._planet_regel('fernerkundung_bonus'))::text::float8, public._forschung_stufe(p_spieler, 'R5'))
$$;

CREATE FUNCTION public._stand_planeten(p_user uuid) RETURNS jsonb
    LANGUAGE sql STABLE
    SET search_path TO ''
    AS $$
  -- Anzeige: Startrampe, Satellit, Landefähre und entdeckte Kontinente
  select jsonb_build_object('raumfahrt', jsonb_build_object(
    'rampe', public._rampe_stufe(sp), 'rampe_ort', public._rampe_ort(sp),
    'satellit_frei', public._forschung_stufe(sp, 'R3') >= 1, 'faehre_frei', public._forschung_stufe(sp, 'R4') >= 1,
    'satellit_kosten', public._raumfahrt_kosten(sp, 'satellit_kosten'),
    'satellit_bauzeit', (public._planet_regel('satellit_bauzeit'))::text::float8 * public._rampe_tempo(sp),
    'satellit_dauer', public._satellit_dauer(sp),
    'faehre_kosten', public._raumfahrt_kosten(sp, 'faehre_kosten'), 'faehre_dauer', public._faehre_dauer(sp),
    'satellit', (select jsonb_build_object('fertig', s.fertig, 'gestartet', s.zeit is not null, 'fortschritt', s.fortschritt)
                 from public.satelliten s where s.user_id = sp),
    'kontinente', coalesce((select jsonb_agg(jsonb_build_object('nr', f.nr, 'zone', f.zone, 'groesse', f.groesse,
        'gelandet', public._kontinent_bekannt(sp, 0, 0, f.nr)) order by f.nr)
      from public.planet_funde f where f.user_id = sp and public._planet_entdeckt(sp, f.nr)), '[]')))
  from (select public._spieler(p_user) as sp) x
$$;

CREATE FUNCTION public.spiel_faehre(p_nr integer) RETURNS jsonb
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO ''
    AS $$
declare sp uuid := auth.uid(); zeit float8; tid bigint;
begin
  -- Landefähre: bringt einen bereiten Trupp vom Startkontinent auf einen entdeckten Kontinent, dort bleibt er
  perform public._alle_aktualisieren(sp);
  select spielzeit into zeit from public.spielstaende where user_id = public._rampe_ort(sp) for update;
  if p_nr is null or p_nr < 1 or not public._planet_entdeckt(sp, p_nr) then raise exception 'Dieser Kontinent ist noch nicht entdeckt.'; end if;
  select t.id into tid from public.trupps t where t.user_id = sp and t.nr = 0 and t.fertig <= zeit + 1e-9 and t.flug_ende is null
    and not exists (select 1 from public.expeditionen e where e.trupp_id = t.id and not e.abgeschlossen) order by t.id limit 1;
  if tid is null then raise exception 'Kein Trupp auf dem Startkontinent bereit.'; end if;
  perform public._faehre_starten(sp);
  update public.trupps set nr = p_nr, flug_start = zeit, flug_ende = zeit + public._faehre_dauer(sp) where id = tid;
  return public._stand(public._ort());
end $$;

CREATE FUNCTION public.spiel_satellit() RETURNS jsonb
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO ''
    AS $$
declare sp uuid := auth.uid(); zeit float8;
begin
  -- Satellit bauen; er startet von selbst, sobald er fertig ist. Einer genügt für den ganzen Planeten.
  perform public._alle_aktualisieren(sp);
  select spielzeit into zeit from public.spielstaende where user_id = public._rampe_ort(sp) for update;
  if public._forschung_stufe(sp, 'R3') < 1 then raise exception 'Erst die Forschung Satellitentechnik erforschen.'; end if;
  if public._rampe_stufe(sp) < 1 then raise exception 'Erst eine Startrampe bauen.'; end if;
  if exists (select 1 from public.satelliten where user_id = sp) then raise exception 'Du hast schon einen Satelliten.'; end if;
  perform public._bezahlen(public._rampe_ort(sp), public._raumfahrt_kosten(sp, 'satellit_kosten'));
  insert into public.satelliten (user_id, fertig)
    values (sp, zeit + (public._planet_regel('satellit_bauzeit'))::text::float8 * public._rampe_tempo(sp));
  return public._stand(public._ort());
end $$;

CREATE FUNCTION public.spiel_planet() RETURNS jsonb
    LANGUAGE plpgsql STABLE SECURITY DEFINER
    SET search_path TO ''
    AS $$
declare u uuid := auth.uid(); s text := public._planet_seed(auth.uid()); f float8;
begin
  if s is null then raise exception 'Noch kein Spielstand.'; end if;
  -- Der Browser bekommt nur entdeckte Kontinente, nie den Seed. „bild“ ist eine eigene Zufallszahl nur fürs Aussehen.
  -- Der Satellit tastet den Planeten von Süd nach Nord ab. wolkenfrei_bis (Breite) liegt um den größten Radius dahinter,
  -- damit nie ein Kontinent offen daliegt, den der Server noch nicht verraten hat.
  select fortschritt into f from public.satelliten where user_id = u and zeit is not null;
  return jsonb_build_object(
    'satellit_breite', case when f < 1 then round((180 * f - 90)::numeric, 1) end,
    'wolkenfrei_bis', case when f >= 1 then 90
      else greatest(-90, round((180 * f - 90 - (select max(value::float8) from jsonb_each_text(public._planet_regel('groessen'))))::numeric)) end,
    'steckbrief', public._planet_steckbrief(u),
    'bild', floor(public._zufall(s, 'aussehen', 0, 0) * 1000000),
    'anzahl', public._planet_regel('kontinente'),
    'kontinente', (select jsonb_agg(jsonb_build_object('nr', k.nr, 'zone', k.zone, 'groesse', k.groesse, 'radius', k.radius,
          'breite', round(k.breite::numeric, 2), 'laenge', round(k.laenge::numeric, 2), 'start', k.nr = 0,
          'felder', public._planet_felder(u, k.nr),
          'siedlungen', coalesce((select jsonb_agg(public._ort_lage(o)) from unnest(public._siedlungen(u)) o where public._ort_nr(o) = k.nr), '[]'))
        order by k.nr)
      from public._planet_kontinente(s) k where public._planet_entdeckt(u, k.nr)));
end $$;

REVOKE ALL ON FUNCTION public._planet_abstand(p_breite1 double precision, p_laenge1 double precision, p_breite2 double precision, p_laenge2 double precision) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._planet_entdeckt(p_user uuid, p_nr integer) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._planet_felder(p_user uuid, p_nr integer) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._planet_kontinente(p_seed text) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._planet_regel(p_name text) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._planet_seed(p_user uuid) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._planet_steckbrief(p_user uuid) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._planet_werte(p_steckbrief jsonb) FROM PUBLIC;

REVOKE ALL ON FUNCTION public.spiel_planet() FROM PUBLIC;
GRANT ALL ON FUNCTION public.spiel_planet() TO authenticated;

REVOKE ALL ON FUNCTION public._ereignis_planeten(p_user uuid, p_zeit double precision, p_bilanz jsonb) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._faehre_dauer(p_spieler uuid) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._faehre_starten(p_spieler uuid) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._planet_groesse(p_user uuid, p_nr integer) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._planet_kapazitaet(p_spieler uuid, p_nr integer) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._planet_siedlungen_max(p_spieler uuid) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._planet_zone(p_user uuid, p_nr integer) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._planeten_abschliessen(p_user uuid, p_zeit double precision) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._rampe_ort(p_spieler uuid) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._rampe_stufe(p_spieler uuid) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._rampe_tempo(p_spieler uuid) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._raumfahrt_kosten(p_spieler uuid, p_regel text) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._satellit_dauer(p_spieler uuid) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._stand_planeten(p_user uuid) FROM PUBLIC;

REVOKE ALL ON FUNCTION public.spiel_faehre(p_nr integer) FROM PUBLIC;
GRANT ALL ON FUNCTION public.spiel_faehre(p_nr integer) TO authenticated;

REVOKE ALL ON FUNCTION public.spiel_satellit() FROM PUBLIC;
GRANT ALL ON FUNCTION public.spiel_satellit() TO authenticated;
