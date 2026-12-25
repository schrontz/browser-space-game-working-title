-- Modul sonnensystem: Funktionen und ihre Rechte.
-- Aktueller Stand. Bei Änderungen diese Datei anpassen UND eine Migration anlegen;
-- die Prüfung module_pruefen.sh stellt sicher, dass beides dasselbe ergibt.

CREATE FUNCTION public._system_regel(p_name text) RETURNS jsonb
    LANGUAGE sql STABLE
    SET search_path TO ''
    AS $$
  select wert from public.regeln where bereich = 'sonnensystem' and name = p_name
$$;

CREATE FUNCTION public._system_zwischen(p_seed text, p_zweck text, p_nr integer, p_versuch integer, p_spanne jsonb) RETURNS double precision
    LANGUAGE sql IMMUTABLE
    SET search_path TO ''
    AS $$
  -- Zufallszahl aus dem Seed zwischen den beiden Werten von p_spanne [von, bis]
  select (p_spanne->>0)::float8 + public._zufall(p_seed, p_zweck, p_nr, p_versuch) * ((p_spanne->>1)::float8 - (p_spanne->>0)::float8)
$$;

CREATE FUNCTION public._system_umlauf(p_abstand double precision) RETURNS double precision
    LANGUAGE sql STABLE
    SET search_path TO ''
    AS $$
  -- Dauer eines Umlaufs in Sekunden Spielzeit; Abstand in Heimatabständen (docs/sonnensystem.md, „Umlaufzeiten“)
  select (u->>'jahr')::float8 * power(least(p_abstand, (u->>'grenze')::float8), (u->>'innen')::float8)
         * power(greatest(p_abstand / (u->>'grenze')::float8, 1), (u->>'aussen')::float8)
  from public._system_regel('umlauf') u
$$;

CREATE FUNCTION public._system_wurf(p_seed text, p_versuch integer) RETURNS jsonb
    LANGUAGE plpgsql STABLE
    SET search_path TO ''
    AS $$
declare
  heimat jsonb := public._planet_regel('heimat'); zonen jsonb := public._system_regel('zonen');
  plaene jsonb := public._system_regel('bauplaene'); typ_max jsonb := public._system_regel('typ_max');
  hitze float8 := (public._system_regel('hitze_max'))::text::float8;
  sonne jsonb; anzahl int; innen int; abstaende float8[] := '{1}'; anzahl_typ jsonb := '{}'; planeten jsonb := '[]';
  i int; d float8; licht float8; zone jsonb; typ text; plan jsonb; basis float8; warm float8; brief jsonb;
begin
  -- Ein Wurf: Sonne, Bahnen und Planeten eines Startsystems. Gleicher Seed und Versuch = gleiches System.
  select x into sonne from (
    select x, row_number() over (order by n) as nr, count(*) over () as alle
    from jsonb_array_elements(public._system_regel('sonnen')) with ordinality e(x, n) where (x->>'start')::boolean) s
  where nr = 1 + floor(public._zufall(p_seed, 'sonne', 0, 0) * alle);   -- die Sonne bleibt bei jedem Versuch dieselbe
  anzahl := (sonne->'planeten'->>0)::int + floor(public._zufall(p_seed, 'anzahl', 0, p_versuch)
            * ((sonne->'planeten'->>1)::int - (sonne->'planeten'->>0)::int + 1))::int;
  innen := (sonne->'innen'->>0)::int + floor(public._zufall(p_seed, 'innen', 0, p_versuch)
           * ((sonne->'innen'->>1)::int - (sonne->'innen'->>0)::int + 1))::int;

  -- Bahnen: von der Heimat (Abstand 1) nach innen und nach außen
  for i in 1..innen loop
    abstaende := (abstaende[1] / public._system_zwischen(p_seed, 'bahn_innen', i, p_versuch, sonne->'schritt')) || abstaende;
  end loop;
  if public._zufall(p_seed, 'glut', 0, p_versuch) < (sonne->>'glut')::float8 then
    abstaende[1] := 1 / sqrt(public._system_zwischen(p_seed, 'glut', 1, p_versuch, public._system_regel('glut_einstrahlung')));
  end if;
  for i in 1..anzahl - innen - 1 loop
    abstaende := abstaende || (abstaende[cardinality(abstaende)] * public._system_zwischen(p_seed, 'bahn_aussen', i, p_versuch, sonne->'schritt')
                 * case when i = 2 then (public._system_regel('luecke'))::text::float8 else 1 end);
  end loop;

  for i in 1..cardinality(abstaende) loop
    d := abstaende[i]; licht := 1 / (d * d);
    select x into zone from jsonb_array_elements(zonen) with ordinality e(x, n) where licht >= (x->>'ab')::float8 order by n limit 1;
    if i = innen + 1 then
      brief := heimat;
      typ := heimat->>'typ';
    else
      -- Typ nach den Chancen der Zone; was schon oft genug da ist, fällt weg. Bleibt nichts übrig, ist es ein Zwergplanet.
      select t.name into typ from (
        select key as name, sum(value::float8) over (order by key) as bis, sum(value::float8) over () as summe
        from jsonb_each_text(zone->'typen')
        where coalesce((anzahl_typ->>key)::int, 0) < case when key = 'Gasriese'
          then least((typ_max->>'Gasriese')::int, (sonne->>'riesen')::int) else (typ_max->>'sonst')::int end) t
      where public._zufall(p_seed, 'typ', i, p_versuch) * t.summe < t.bis order by t.bis limit 1;
      typ := coalesce(typ, 'Zwergplanet');
      plan := plaene->typ;
      basis := 255 * power(licht, 0.25) - 273;
      warm := case when plan ? 'temperatur' then public._system_zwischen(p_seed, 'temperatur', i, p_versuch, plan->'temperatur') - basis
              else public._system_zwischen(p_seed, 'treibhaus', i, p_versuch, plan->'treibhaus') end;
      if typ <> 'Lavawelt' then warm := least(warm, greatest(0, hitze - basis)); end if;
      brief := jsonb_build_object('typ', typ, 'material', plan->>'material', 'luft', plan->>'luft', 'treibhaus', round(warm::numeric, 1),
          'einstrahlung', round(licht::numeric, 4))
        || (select jsonb_object_agg(w, round(public._system_zwischen(p_seed, w, i, p_versuch, plan->w)::numeric, 3))
            from unnest(array['groesse', 'dichte', 'druck', 'wasser', 'waerme']) w);
    end if;
    anzahl_typ := anzahl_typ || jsonb_build_object(typ, coalesce((anzahl_typ->>typ)::int, 0) + 1);
    planeten := planeten || jsonb_build_object('nr', i, 'heimat', i = innen + 1, 'abstand', round(d::numeric, 4), 'zone', zone->>'name',
      'steckbrief', public._planet_werte(brief));
  end loop;
  return jsonb_build_object(
    'sonne', jsonb_build_object('name', sonne->>'name', 'farbe', sonne->>'farbe',
      'leuchtkraft', round(public._system_zwischen(p_seed, 'leuchtkraft', 0, 0, sonne->'leuchtkraft')::numeric, 2)),
    'planeten', planeten);
end $$;

CREATE FUNCTION public._system_erzeugen(p_seed text) RETURNS jsonb
    LANGUAGE plpgsql STABLE
    SET search_path TO ''
    AS $$
declare b jsonb := public._system_regel('start_bedingung'); grenze float8 := (public._system_regel('abstand_max'))::text::float8; w jsonb; v int;
begin
  -- Startsystem: der erste Wurf aus dem Seed, der alle Bedingungen erfüllt (im Schnitt 3 bis 5 Versuche)
  for v in 0..(b->>'versuche')::int loop
    w := public._system_wurf(p_seed, v);
    exit when (w->'planeten'->-1->>'abstand')::float8 <= grenze
      and (select count(distinct p->'steckbrief'->>'typ') >= (b->>'arten')::int
                  and array_agg(p->'steckbrief'->>'typ') @> array(select jsonb_array_elements_text(b->'typen'))
           from jsonb_array_elements(w->'planeten') p);
  end loop;
  return w;
end $$;

CREATE FUNCTION public._system_seed(p_user uuid) RETURNS text
    LANGUAGE plpgsql
    SET search_path TO ''
    AS $$
declare sp uuid := public._spieler(p_user); s text; neu bigint;
begin
  -- Seed des Systems, in dem die Heimat liegt. Beim ersten Mal wird das System angelegt, auch für ältere Spielstände.
  select y.seed into s from public.system_spieler x join public.sonnensysteme y on y.id = x.system_id where x.user_id = sp;
  if found then return s; end if;
  -- Zwei Aufrufe gleichzeitig: der zweite wartet hier und findet dann das System des ersten
  perform 1 from public.spielstaende where user_id = sp for update;
  select y.seed into s from public.system_spieler x join public.sonnensysteme y on y.id = x.system_id where x.user_id = sp;
  if found then return s; end if;
  select public._seed_ableiten(o.seed, 'sonnensystem', 0, 0) into s from public.orte o where o.user_id = sp;
  if s is null then raise exception 'Noch kein Spielstand.'; end if;
  insert into public.sonnensysteme (seed) values (s) returning id into neu;
  insert into public.system_spieler (user_id, system_id) values (sp, neu);
  return s;
end $$;

CREATE FUNCTION public._system_sichtbar(p_user uuid) RETURNS boolean
    LANGUAGE sql STABLE
    SET search_path TO ''
    AS $$
  -- Das Sonnensystem sieht man, sobald der eigene Satellit in der Umlaufbahn ist
  select exists (select 1 from public.satelliten where user_id = public._spieler(p_user) and zeit is not null)
$$;

CREATE FUNCTION public._stand_sonnensystem(p_user uuid) RETURNS jsonb
    LANGUAGE sql STABLE
    SET search_path TO ''
    AS $$
  select jsonb_build_object('sonnensystem', jsonb_build_object('sichtbar', public._system_sichtbar(p_user)))
$$;

CREATE FUNCTION public.spiel_sonnensystem() RETURNS jsonb
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO ''
    AS $$
declare u uuid := auth.uid(); s text; w jsonb;
begin
  if not public._system_sichtbar(u) then raise exception 'Erst einen Satelliten in die Umlaufbahn bringen.'; end if;
  s := public._system_seed(u);
  w := public._system_erzeugen(s);
  -- Der Browser bekommt nie den Seed. Wo ein Planet steht, rechnet er aus: start (Grad bei Spielzeit 0) und umlauf (Sekunden).
  -- „bild“ ist eine eigene Zufallszahl nur fürs Aussehen.
  return w || jsonb_build_object('planeten', (
    select jsonb_agg(p || jsonb_build_object(
        'umlauf', round(public._system_umlauf((p->>'abstand')::float8)::numeric),
        'start', round((360 * public._zufall(s, 'startstellung', (p->>'nr')::int, 0))::numeric, 2),
        'bild', floor(public._zufall(s, 'aussehen', (p->>'nr')::int, 0) * 1000000)) order by (p->>'nr')::int)
    from jsonb_array_elements(w->'planeten') p));
end $$;

REVOKE ALL ON FUNCTION public._stand_sonnensystem(p_user uuid) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._system_erzeugen(p_seed text) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._system_regel(p_name text) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._system_seed(p_user uuid) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._system_sichtbar(p_user uuid) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._system_umlauf(p_abstand double precision) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._system_wurf(p_seed text, p_versuch integer) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._system_zwischen(p_seed text, p_zweck text, p_nr integer, p_versuch integer, p_spanne jsonb) FROM PUBLIC;

REVOKE ALL ON FUNCTION public.spiel_sonnensystem() FROM PUBLIC;
GRANT ALL ON FUNCTION public.spiel_sonnensystem() TO authenticated;
