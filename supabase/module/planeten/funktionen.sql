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
  -- Heute bekommt jeder die feste Heimat, später rechnet das Sonnensystem den Steckbrief aus dem Seed aus.
  select h || jsonb_build_object(
    'schwerkraft', (h->>'groesse')::float8 * (h->>'dichte')::float8,
    'temperatur', round((255 * power((h->>'einstrahlung')::float8, 0.25) - 273 + (h->>'treibhaus')::float8)::numeric))
  from public._planet_regel('heimat') h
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
  -- Am Anfang kennt man nur den Startkontinent. Der Satellit (Schritt 3) deckt später die übrigen auf.
  select p_nr = 0
$$;

CREATE FUNCTION public._planet_felder(p_user uuid, p_nr integer) RETURNS jsonb
    LANGUAGE sql STABLE
    SET search_path TO ''
    AS $$
  -- Umriss eines Kontinents als Sechseck-Felder. Beim Startkontinent dieselben Felder wie auf der Kontinentkarte,
  -- mit Gelände nur dort, wo man es kennt.
  select jsonb_agg(jsonb_build_object('x', a.x, 'y', a.y, 'gelaende',
           case when p_nr = 0 and public._kontinent_bekannt(p_user, a.x, a.y)
             then public._kontinent_gelaende(public._kontinent_seed(p_user), a.x, a.y) end) order by a.x, a.y)
  from (select split_part(f, ',', 1)::int x, split_part(f, ',', 2)::int y
        from unnest(case when p_nr = 0 then public._kontinent_felder(p_user)
          else public._kontinent_form(public._seed_ableiten(public._planet_seed(p_user), 'kontinent', p_nr), 2) end) f) a
$$;

CREATE FUNCTION public.spiel_planet() RETURNS jsonb
    LANGUAGE plpgsql STABLE SECURITY DEFINER
    SET search_path TO ''
    AS $$
declare u uuid := auth.uid(); s text := public._planet_seed(auth.uid());
begin
  if s is null then raise exception 'Noch kein Spielstand.'; end if;
  -- Der Browser bekommt nur entdeckte Kontinente, nie den Seed. „bild“ ist eine eigene Zufallszahl nur fürs Aussehen.
  return jsonb_build_object(
    'steckbrief', public._planet_steckbrief(u),
    'bild', floor(public._zufall(s, 'aussehen', 0, 0) * 1000000),
    'anzahl', public._planet_regel('kontinente'),
    'kontinente', (select jsonb_agg(jsonb_build_object('nr', k.nr, 'zone', k.zone, 'groesse', k.groesse, 'radius', k.radius,
          'breite', round(k.breite::numeric, 2), 'laenge', round(k.laenge::numeric, 2), 'start', k.nr = 0,
          'felder', public._planet_felder(u, k.nr),
          'siedlungen', case when k.nr = 0 then (select jsonb_agg(public._ort_lage(o)) from unnest(public._siedlungen(u)) o) else '[]'::jsonb end)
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

REVOKE ALL ON FUNCTION public.spiel_planet() FROM PUBLIC;
GRANT ALL ON FUNCTION public.spiel_planet() TO authenticated;
