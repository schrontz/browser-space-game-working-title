-- Sonnensystem (docs/sonnensystem.md): Sonne, Umlaufbahnen und Planeten aus dem Seed, Umlaufzeiten nach Jans Zeitkonzept,
-- kein Umlauf länger als 3 Monate. Nur ansehen: Raumfahrt und Besiedeln kommen später. Bestehende Spielstände bleiben, wie sie
-- sind; ihr System wird beim ersten Öffnen angelegt.
-- Erzeugt mit werkzeuge/migration_erzeugen.py aus den Modul-Dateien, Tabellen von Hand ergänzt.

-- Die Funktionen rufen sich gegenseitig auf, deshalb erst beim Ausführen prüfen
set check_function_bodies = off;

alter table public.regeln drop constraint regeln_bereich_check;
alter table public.regeln add constraint regeln_bereich_check
  check (bereich = any (array['spiel'::text, 'kontinent'::text, 'netz'::text, 'planet'::text, 'sonnensystem'::text]));

-- Ein Sonnensystem gehört keinem Spieler fest: Heute hat jeder sein eigenes, später können sich mehrere eins teilen.
-- Sonne, Bahnen und Planeten stehen nicht hier, sie werden aus dem Seed berechnet.
CREATE TABLE public.sonnensysteme (
    id bigint NOT NULL,
    seed text NOT NULL,
    generator_version integer DEFAULT 1 NOT NULL
);

ALTER TABLE public.sonnensysteme ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.sonnensysteme_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);

-- In welchem Sonnensystem der Heimatplanet eines Spielers liegt
CREATE TABLE public.system_spieler (
    user_id uuid NOT NULL,
    system_id bigint NOT NULL
);

ALTER TABLE ONLY public.sonnensysteme
    ADD CONSTRAINT sonnensysteme_pkey PRIMARY KEY (id);

ALTER TABLE ONLY public.system_spieler
    ADD CONSTRAINT system_spieler_pkey PRIMARY KEY (user_id);

ALTER TABLE ONLY public.system_spieler
    ADD CONSTRAINT system_spieler_system_id_fkey FOREIGN KEY (system_id) REFERENCES public.sonnensysteme(id);

ALTER TABLE ONLY public.system_spieler
    ADD CONSTRAINT system_spieler_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.spielstaende(user_id) ON DELETE CASCADE;

CREATE INDEX system_spieler_system_id_idx ON public.system_spieler USING btree (system_id);

ALTER TABLE public.sonnensysteme ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.system_spieler ENABLE ROW LEVEL SECURITY;

CREATE OR REPLACE FUNCTION public._planet_steckbrief(p_user uuid)
 RETURNS jsonb
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
  -- Einzige Stelle, die andere Module nach dem Planeten fragen (docs/planeten-steckbrief.md).
  -- Hier die feste Heimat, für alle gleich. Die übrigen Planeten rechnet das Modul sonnensystem aus dem Seed aus.
  select public._planet_werte(public._planet_regel('heimat'))
$function$;
revoke execute on function public._planet_steckbrief(uuid) from public, anon, authenticated;

CREATE OR REPLACE FUNCTION public._planet_werte(p_steckbrief jsonb)
 RETURNS jsonb
 LANGUAGE sql
 IMMUTABLE
 SET search_path TO ''
AS $function$
  -- Ergänzt die beiden ausgerechneten Werte eines Steckbriefs: Schwerkraft und mittlere Temperatur in °C
  select p_steckbrief || jsonb_build_object(
    'schwerkraft', (p_steckbrief->>'groesse')::float8 * (p_steckbrief->>'dichte')::float8,
    'temperatur', round((255 * power((p_steckbrief->>'einstrahlung')::float8, 0.25) - 273 + (p_steckbrief->>'treibhaus')::float8)::numeric))
$function$;
revoke execute on function public._planet_werte(jsonb) from public, anon, authenticated;

CREATE OR REPLACE FUNCTION public._stand_module(p_user uuid)
 RETURNS jsonb
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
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
    || public._stand_planeten(p_user)
    || public._stand_sonnensystem(p_user)
$function$;
revoke execute on function public._stand_module(uuid) from public, anon, authenticated;

CREATE OR REPLACE FUNCTION public._stand_sonnensystem(p_user uuid)
 RETURNS jsonb
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
  select jsonb_build_object('sonnensystem', jsonb_build_object('sichtbar', public._system_sichtbar(p_user)))
$function$;
revoke execute on function public._stand_sonnensystem(uuid) from public, anon, authenticated;

CREATE OR REPLACE FUNCTION public._system_erzeugen(p_seed text)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE
 SET search_path TO ''
AS $function$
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
end $function$;
revoke execute on function public._system_erzeugen(text) from public, anon, authenticated;

CREATE OR REPLACE FUNCTION public._system_regel(p_name text)
 RETURNS jsonb
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
  select wert from public.regeln where bereich = 'sonnensystem' and name = p_name
$function$;
revoke execute on function public._system_regel(text) from public, anon, authenticated;

CREATE OR REPLACE FUNCTION public._system_seed(p_user uuid)
 RETURNS text
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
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
end $function$;
revoke execute on function public._system_seed(uuid) from public, anon, authenticated;

CREATE OR REPLACE FUNCTION public._system_sichtbar(p_user uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
  -- Das Sonnensystem sieht man, sobald der eigene Satellit in der Umlaufbahn ist
  select exists (select 1 from public.satelliten where user_id = public._spieler(p_user) and zeit is not null)
$function$;
revoke execute on function public._system_sichtbar(uuid) from public, anon, authenticated;

CREATE OR REPLACE FUNCTION public._system_umlauf(p_abstand double precision)
 RETURNS double precision
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
  -- Dauer eines Umlaufs in Sekunden Spielzeit; Abstand in Heimatabständen (docs/sonnensystem.md, „Umlaufzeiten“)
  select (u->>'jahr')::float8 * power(least(p_abstand, (u->>'grenze')::float8), (u->>'innen')::float8)
         * power(greatest(p_abstand / (u->>'grenze')::float8, 1), (u->>'aussen')::float8)
  from public._system_regel('umlauf') u
$function$;
revoke execute on function public._system_umlauf(double precision) from public, anon, authenticated;

CREATE OR REPLACE FUNCTION public._system_wurf(p_seed text, p_versuch integer)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE
 SET search_path TO ''
AS $function$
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
end $function$;
revoke execute on function public._system_wurf(text,integer) from public, anon, authenticated;

CREATE OR REPLACE FUNCTION public._system_zwischen(p_seed text, p_zweck text, p_nr integer, p_versuch integer, p_spanne jsonb)
 RETURNS double precision
 LANGUAGE sql
 IMMUTABLE
 SET search_path TO ''
AS $function$
  -- Zufallszahl aus dem Seed zwischen den beiden Werten von p_spanne [von, bis]
  select (p_spanne->>0)::float8 + public._zufall(p_seed, p_zweck, p_nr, p_versuch) * ((p_spanne->>1)::float8 - (p_spanne->>0)::float8)
$function$;
revoke execute on function public._system_zwischen(text,text,integer,integer,jsonb) from public, anon, authenticated;

CREATE OR REPLACE FUNCTION public.spiel_sonnensystem()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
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
end $function$;
revoke execute on function public.spiel_sonnensystem() from public, anon, authenticated;
grant execute on function public.spiel_sonnensystem() to authenticated;

insert into public.regeln (bereich, name, modul, wert, beschreibung) values
  ('sonnensystem', 'abstand_max', 'sonnensystem', '30', '❓ kein Planet liegt weiter außen (Heimatabstände, bei uns: Neptun)')
  on conflict (bereich, name) do update
  set modul = excluded.modul, wert = excluded.wert, beschreibung = excluded.beschreibung;

insert into public.regeln (bereich, name, modul, wert, beschreibung) values
  ('sonnensystem', 'bauplaene', 'sonnensystem', '{"Eiswelt": {"luft": "giftig", "druck": [0.01, 2], "dichte": [0.25, 0.45], "waerme": [0.1, 0.8], "wasser": [0, 0], "groesse": [0.3, 1.2], "material": "Eis", "treibhaus": [0, 15]}, "Gasriese": {"luft": "giftig", "druck": [1, 1], "dichte": [0.12, 0.3], "waerme": [1, 3], "wasser": [0, 0], "groesse": [3.5, 12], "material": "Gas", "treibhaus": [0, 0]}, "Lavawelt": {"luft": "keine", "druck": [0, 0], "dichte": [0.8, 1.2], "waerme": [3, 8], "wasser": [0, 0], "groesse": [0.4, 1.5], "material": "Gestein", "treibhaus": [0, 0]}, "Ozeanwelt": {"luft": "giftig", "druck": [0.6, 2.8], "dichte": [0.7, 1], "waerme": [0.7, 1.4], "wasser": [91, 100], "groesse": [0.8, 1.5], "material": "Gestein", "temperatur": [5, 25]}, "Wüstenwelt": {"luft": "giftig", "druck": [0.006, 0.4], "dichte": [0.65, 1], "waerme": [0.2, 0.8], "wasser": [0, 3], "groesse": [0.4, 1.1], "material": "Gestein", "treibhaus": [2, 20]}, "Zwergplanet": {"luft": "keine", "druck": [0, 0], "dichte": [0.3, 0.6], "waerme": [0.05, 0.2], "wasser": [0, 0], "groesse": [0.05, 0.19], "material": "Gestein", "treibhaus": [0, 0]}, "Gesteinswelt": {"luft": "keine", "druck": [0, 0], "dichte": [0.7, 1.1], "waerme": [0.1, 0.6], "wasser": [0, 0], "groesse": [0.3, 0.9], "material": "Gestein", "treibhaus": [0, 0]}, "Treibhauswelt": {"luft": "giftig", "druck": [15, 95], "dichte": [0.8, 1.1], "waerme": [0.6, 1.5], "wasser": [0, 0], "groesse": [0.7, 1.3], "material": "Gestein", "treibhaus": [150, 480]}}', '❓ Grundwerte je Typ, von bis (docs/planeten-steckbrief.md). „temperatur“ statt „treibhaus“: Der Treibhauseffekt wird passend dazu ausgerechnet')
  on conflict (bereich, name) do update
  set modul = excluded.modul, wert = excluded.wert, beschreibung = excluded.beschreibung;

insert into public.regeln (bereich, name, modul, wert, beschreibung) values
  ('sonnensystem', 'glut_einstrahlung', 'sonnensystem', '[220, 500]', '❓ Einstrahlung eines Planeten in der Glutzone')
  on conflict (bereich, name) do update
  set modul = excluded.modul, wert = excluded.wert, beschreibung = excluded.beschreibung;

insert into public.regeln (bereich, name, modul, wert, beschreibung) values
  ('sonnensystem', 'hitze_max', 'sonnensystem', '690', '❓ Treibhauseffekt wird begrenzt, damit ein Planet außerhalb der Glutzone nicht zur Lavawelt wird (die beginnt bei 700 °C)')
  on conflict (bereich, name) do update
  set modul = excluded.modul, wert = excluded.wert, beschreibung = excluded.beschreibung;

insert into public.regeln (bereich, name, modul, wert, beschreibung) values
  ('sonnensystem', 'luecke', 'sonnensystem', '1.35', '❓ zwischen dem ersten und zweiten Planeten hinter der Heimat ist so viel mehr Platz (Asteroidengürtel)')
  on conflict (bereich, name) do update
  set modul = excluded.modul, wert = excluded.wert, beschreibung = excluded.beschreibung;

insert into public.regeln (bereich, name, modul, wert, beschreibung) values
  ('sonnensystem', 'sonnen', 'sonnensystem', '[{"glut": 0, "name": "Roter Zwerg", "farbe": "#ff5a45", "innen": [1, 3], "start": false, "riesen": 1, "schritt": [1.25, 1.6], "planeten": [4, 6], "leuchtkraft": [0.005, 0.05]}, {"glut": 0.25, "name": "Oranger Zwerg", "farbe": "#ff9a4a", "innen": [1, 2], "start": true, "riesen": 2, "schritt": [1.4, 2], "planeten": [5, 7], "leuchtkraft": [0.15, 0.5]}, {"glut": 0.25, "name": "Gelbe Sonne", "farbe": "#ffd94a", "innen": [1, 3], "start": true, "riesen": 3, "schritt": [1.4, 2], "planeten": [6, 8], "leuchtkraft": [0.7, 1.4]}, {"glut": 0.25, "name": "Gelbweiße Sonne", "farbe": "#fff3c4", "innen": [1, 2], "start": true, "riesen": 3, "schritt": [1.5, 2.1], "planeten": [5, 7], "leuchtkraft": [1.8, 4]}]', '❓ Sonnen nach echtem Vorbild. start: kommt als Startsonne vor; leuchtkraft: unsere Sonne = 1; planeten: Anzahl von bis; innen: davon näher als die Heimat; schritt: jede Bahn liegt so vielmal weiter außen; riesen: Gasriesen höchstens; glut: Chance, dass der innerste Planet in der Glutzone liegt')
  on conflict (bereich, name) do update
  set modul = excluded.modul, wert = excluded.wert, beschreibung = excluded.beschreibung;

insert into public.regeln (bereich, name, modul, wert, beschreibung) values
  ('sonnensystem', 'start_bedingung', 'sonnensystem', '{"arten": 5, "typen": ["Gasriese", "Eiswelt", "Wüstenwelt"], "versuche": 300}', '❓ Jedes Startsystem hat mindestens diese Typen und so viele verschiedene Arten (mit der Heimat). Passt ein Wurf nicht, gilt der nächste aus demselben Seed')
  on conflict (bereich, name) do update
  set modul = excluded.modul, wert = excluded.wert, beschreibung = excluded.beschreibung;

insert into public.regeln (bereich, name, modul, wert, beschreibung) values
  ('sonnensystem', 'typ_max', 'sonnensystem', '{"sonst": 2, "Gasriese": 3}', '❓ so oft kommt ein Planetentyp höchstens vor')
  on conflict (bereich, name) do update
  set modul = excluded.modul, wert = excluded.wert, beschreibung = excluded.beschreibung;

insert into public.regeln (bereich, name, modul, wert, beschreibung) values
  ('sonnensystem', 'umlauf', 'sonnensystem', '{"jahr": 1209600, "innen": 1.5, "aussen": 0.3, "grenze": 2}', 'Umlaufzeit: Heimatjahr in Sekunden (14 Tage) mal Abstand hoch „innen“ (Keplers Gesetz). Ab dem Abstand „grenze“ wächst sie nur noch mit „aussen“, damit kein Umlauf länger als 3 Monate dauert (Wunsch von Lutz, 24.12.2026)')
  on conflict (bereich, name) do update
  set modul = excluded.modul, wert = excluded.wert, beschreibung = excluded.beschreibung;

insert into public.regeln (bereich, name, modul, wert, beschreibung) values
  ('sonnensystem', 'zonen', 'sonnensystem', '[{"ab": 200, "name": "Glutzone", "typen": {"Lavawelt": 100}}, {"ab": 1.1, "name": "Heiße Zone", "typen": {"Wüstenwelt": 20, "Gesteinswelt": 45, "Treibhauswelt": 35}}, {"ab": 0.35, "name": "Lebenszone", "typen": {"Ozeanwelt": 25, "Wüstenwelt": 50, "Gesteinswelt": 25}}, {"ab": 0.14, "name": "Kühle Zone", "typen": {"Wüstenwelt": 40, "Zwergplanet": 30, "Gesteinswelt": 30}}, {"ab": 0.005, "name": "Eiszone", "typen": {"Eiswelt": 25, "Gasriese": 65, "Zwergplanet": 10}}, {"ab": 0, "name": "Randzone", "typen": {"Eiswelt": 35, "Gasriese": 40, "Zwergplanet": 25}}]', '❓ Zonen von innen nach außen: ab dieser Einstrahlung (Heimat = 1), dazu die Chancen der Planetentypen')
  on conflict (bereich, name) do update
  set modul = excluded.modul, wert = excluded.wert, beschreibung = excluded.beschreibung;
