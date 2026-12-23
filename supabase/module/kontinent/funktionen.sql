-- Modul kontinent: Funktionen und ihre Rechte.
-- Aktueller Stand. Bei Änderungen diese Datei anpassen UND eine Migration anlegen;
-- die Prüfung module_pruefen.sh stellt sicher, dass beides dasselbe ergibt.

CREATE FUNCTION public._expedition_stand(p_user uuid) RETURNS jsonb
    LANGUAGE sql STABLE
    SET search_path TO ''
    AS $$
  select jsonb_build_object(
    'zentrum', public._zentrum_stufe(p_user),
    'trupps_max', least(5, public._zentrum_stufe(p_user) * (public._kontinent_regel('trupps_je_stufe'))::text::int),
    'trupp_kosten', public._kontinent_regel('trupp_kosten'),
    'trupp_ausbildung', public._kontinent_regel('trupp_ausbildung'),
    'hoehle_verlust', public._kontinent_regel('hoehle_verlust'),
    'hoehle_menge', jsonb_build_array(public._kontinent_regel('hoehle_menge_min'), public._kontinent_regel('hoehle_menge_max')),
    'kapsel_frei', public._forschung_stufe(p_user, 'K5') >= 1,
    'kapsel_kosten', public._kapsel_kosten(public._spieler(p_user)),
    'kapsel_bauzeit', public._kontinent_regel('kapsel_bauzeit'),
    'siedlungen_max', public._kontinent_regel('siedlungen_max'),
    'kapseln', coalesce((select jsonb_agg(jsonb_build_object('id', k.id, 'fertig', k.fertig, 'x', k.x, 'y', k.y,
        'start', k.start, 'ende', k.ende) order by k.id) from public.kapseln k where k.user_id = public._spieler(p_user)), '[]'),
    'trupps', coalesce((select jsonb_agg(jsonb_build_object('id', t.id, 'fertig', t.fertig,
        'unterwegs', exists (select 1 from public.expeditionen e where e.trupp_id = t.id and not e.abgeschlossen))
        order by t.id) from public.trupps t where t.user_id = public._spieler(p_user)), '[]'),
    'reisen', coalesce((select jsonb_agg(jsonb_build_object('id', e.id, 'x', e.x, 'y', e.y, 'start', e.start, 'ende', e.ende,
          'trupp_id', e.trupp_id, 'ankunft', public._reise_ankunft(e.start, e.x, e.y), 'entscheidung', e.entscheidung,
          -- Höhle erst zeigen, wenn der Trupp angekommen ist (der Seed bleibt auf dem Server)
          'hoehle', st.spielzeit + 1e-9 >= public._reise_ankunft(e.start, e.x, e.y)
                    and public._kontinent_hoehle(public._kontinent_seed(p_user), e.x, e.y) is not null)
        order by e.ende) from public.expeditionen e, public.spielstaende st
        where e.user_id = public._spieler(p_user) and not e.abgeschlossen
          and st.user_id = public._expeditionsort(public._spieler(p_user))), '[]'),
    'berichte', coalesce((select jsonb_agg(b) from (
        select jsonb_build_object('id', e.id, 'x', e.x, 'y', e.y, 'ende', e.ende, 'ergebnis', e.ergebnis, 'bericht', e.bericht) b
        from public.expeditionen e where e.user_id = public._spieler(p_user) and e.abgeschlossen order by e.ende desc, e.id desc limit 5) x), '[]'))
$$;

CREATE FUNCTION public._expeditionen_abschliessen(p_user uuid, p_zeit double precision) RETURNS void
    LANGUAGE plpgsql
    SET search_path TO ''
    AS $$
declare e record; s text := public._kontinent_seed(p_user); gel text; h jsonb; txt text;
begin
  -- Reisen laufen in der Zeit der Siedlung mit dem Expeditionszentrum
  if p_user <> public._expeditionsort(public._spieler(p_user)) then return; end if;
  for e in select * from public.expeditionen where user_id = public._spieler(p_user) and not abgeschlossen and ende <= p_zeit + 1e-9
           order by ende, id loop
    gel := public._kontinent_gelaende(s, e.x, e.y);
    h := public._kontinent_hoehle(s, e.x, e.y);
    if e.ergebnis = 'verloren' then
      delete from public.trupps where id = e.trupp_id;
      txt := case when e.entscheidung = 'untersuchen'
        then 'Der Trupp ist bei der Untersuchung der Höhle verschüttet worden. Das Feld bleibt im Nebel.'
        else 'Der Trupp ist nicht zurückgekehrt (Bodeneinbruch). Das Feld bleibt im Nebel.' end;
    else
      insert into public.kontinent_erkundet (user_id, x, y) values (public._spieler(p_user), e.x, e.y) on conflict do nothing;
      txt := case when e.ergebnis = 'spaet' then 'Der Trupp wurde aufgehalten und kam später zurück. ' else '' end
             || 'Feld erkundet: ' || gel || '.';
      if h is not null and e.entscheidung = 'untersuchen' then
        perform public._gutschreiben(p_user, jsonb_build_object(h->>'rohstoff', (h->>'menge')::float8));
        txt := txt || ' Höhle untersucht: ' || replace(to_char((h->>'menge')::numeric, 'FM999,999'), ',', '.') || ' ' || (h->>'rohstoff') || ' mitgebracht.';
      elsif h is not null then
        txt := txt || ' Eine Höhle wurde nicht untersucht.';
      end if;
      if public._siedlungsplatz(s, e.x, e.y) then txt := txt || ' Hier ist Platz für eine Siedlung.'; end if;
    end if;
    update public.expeditionen set abgeschlossen = true, bericht = txt where id = e.id;
  end loop;
end $$;

CREATE FUNCTION public._expeditionsort(p_spieler uuid) RETURNS uuid
    LANGUAGE sql STABLE
    SET search_path TO ''
    AS $$
  select coalesce((select g.user_id from public.gebaeude g
                   where g.user_id = any(public._siedlungen(p_spieler)) and g.typ = 'expeditionszentrum'
                   order by g.stufe desc limit 1), p_spieler)
$$;

CREATE FUNCTION public._k1_ringe(p_ort uuid) RETURNS integer
    LANGUAGE sql STABLE
    SET search_path TO ''
    AS $$
  select case when exists (select 1 from public.gebaeude g where g.user_id = p_ort and g.typ = 'kolonielabor')
    then least(public._forschung_stufe(p_ort, 'K1'), 2) else 0 end
$$;

CREATE FUNCTION public._kontinent_bekannt(p_user uuid, p_x integer, p_y integer) RETURNS boolean
    LANGUAGE sql STABLE
    SET search_path TO ''
    AS $$
  select public._feld_abstand(p_x, p_y) <= (public._kontinent_regel('bekannt_radius'))::text::int
      or exists (select 1 from public.kontinent_erkundet k where k.user_id = public._spieler(p_user) and k.x = p_x and k.y = p_y)
$$;

CREATE FUNCTION public._kontinent_felder(p_spieler uuid) RETURNS text[]
    LANGUAGE sql STABLE
    SET search_path TO ''
    AS $$
  select array(select distinct k from (
    select unnest(public._kontinent_form(public._kontinent_seed(p_spieler),
      (select o.generator_version from public.orte o where o.user_id = public._spieler(p_spieler)))) k
    union all select e.x || ',' || e.y from public.kontinent_erkundet e where e.user_id = public._spieler(p_spieler)
    union all select s.x || ',' || s.y from public.siedlungen s where s.user_id = public._spieler(p_spieler)
    union all select k.x || ',' || k.y from public.kapseln k where k.user_id = public._spieler(p_spieler) and k.x is not null
    union all select x.x || ',' || x.y from public.expeditionen x where x.user_id = public._spieler(p_spieler) and not x.abgeschlossen) z)
$$;

CREATE FUNCTION public._kontinent_form(p_seed text, p_version integer) RETURNS text[]
    LANGUAGE plpgsql IMMUTABLE
    SET search_path TO ''
    AS $$
declare
  rad int; win float8; str float8; s float8; a float8; b float8; x int; y int;
  px float8; py float8; u float8; v float8; m float8; rausch float8;
  drin text[] := '{}'; ergebnis text[]; rand text[]; neu text[];
begin
  if coalesce(p_version, 1) < 2 then
    rad := (public._kontinent_regel('radius'))::text::int;
    return array(select a2.x || ',' || b2.y from generate_series(-rad, rad) a2(x), generate_series(-rad, rad) b2(y)
                 where public._feld_abstand(a2.x, b2.y) <= rad);
  end if;
  rad := (public._kontinent_regel('form_radius'))::text::int;
  win := pi() * public._zufall(p_seed, 'form_winkel', 0, 0);
  str := (public._kontinent_regel('form_streckung_min'))::text::float8 + public._zufall(p_seed, 'form_streckung', 0, 0)
         * ((public._kontinent_regel('form_streckung_max'))::text::float8 - (public._kontinent_regel('form_streckung_min'))::text::float8);
  -- Ellipse mit der Fläche von etwa form_felder Feldern (ein Feld = 3·√3/2 Flächeneinheiten)
  s := sqrt((public._kontinent_regel('form_felder'))::text::float8 * 3 * sqrt(3) / 2 / pi());
  a := s * sqrt(str); b := s / sqrt(str);
  for x in -rad..rad loop
    for y in -rad..rad loop
      continue when public._feld_abstand(x, y) > rad;
      px := sqrt(3) * (x + y / 2.0); py := 1.5 * y;
      u := px * cos(win) + py * sin(win); v := -px * sin(win) + py * cos(win);
      m := sqrt((u / a) ^ 2 + (v / b) ^ 2);
      -- Küste: geglätteter Zufall (eigenes Feld doppelt, sechs Nachbarn einfach), um 0,5
      select (2 * public._zufall(p_seed, 'form', x, y) + sum(public._zufall(p_seed, 'form', x + d.dx, y + d.dy))) / 8
        into rausch from (values (1,0),(-1,0),(0,1),(0,-1),(1,-1),(-1,1)) d(dx, dy);
      if public._feld_abstand(x, y) <= 1 or m + (public._kontinent_regel('form_kueste'))::text::float8 * (rausch - 0.5) <= 1 then
        drin := drin || (x || ',' || y);
      end if;
    end loop;
  end loop;
  -- Nur was mit der Mitte zusammenhängt (keine Inseln)
  ergebnis := array['0,0']; rand := ergebnis;
  loop
    neu := array(select distinct (split_part(r, ',', 1)::int + d.dx) || ',' || (split_part(r, ',', 2)::int + d.dy)
                 from unnest(rand) r, (values (1,0),(-1,0),(0,1),(0,-1),(1,-1),(-1,1)) d(dx, dy));
    neu := array(select n from unnest(neu) n where n = any(drin) and not n = any(ergebnis));
    exit when cardinality(neu) = 0;
    ergebnis := ergebnis || neu; rand := neu;
  end loop;
  return ergebnis;
end $$;

CREATE FUNCTION public._kontinent_gelaende(p_seed text, p_x integer, p_y integer) RETURNS text
    LANGUAGE sql IMMUTABLE
    SET search_path TO ''
    AS $$
  select case when p_x = 0 and p_y = 0 then 'Ebene' else (
    select g->>'name' from jsonb_array_elements(public._kontinent_regel('gelaende')) g
    where (g->>'bis')::float8 > (
      -- Mittelwert liegt eng um 0,5; gestreckt (× 2,5), damit alle Geländearten vorkommen
      select least(1, greatest(0, 0.5 + 2.5 * ((2 * public._zufall(p_seed, 'gelaende', p_x, p_y)
              + sum(public._zufall(p_seed, 'gelaende', p_x + d.dx, p_y + d.dy))) / 8 - 0.5)))
      from (values (1,0),(-1,0),(0,1),(0,-1),(1,-1),(-1,1)) d(dx, dy))
    order by (g->>'bis')::float8 limit 1) end
$$;

CREATE FUNCTION public._kontinent_hoehle(p_seed text, p_x integer, p_y integer) RETURNS jsonb
    LANGUAGE sql IMMUTABLE
    SET search_path TO ''
    AS $$
  select case when (p_x <> 0 or p_y <> 0)
      and public._kontinent_gelaende(p_seed, p_x, p_y) <> 'See'
      and public._zufall(p_seed, 'hoehle', p_x, p_y) < (public._kontinent_regel('hoehle_anteil'))::text::float8
    then jsonb_build_object(
      'rohstoff', public._kontinent_regel('hoehle_rohstoffe')->>floor(public._zufall(p_seed, 'hoehle_rohstoff', p_x, p_y)
                    * jsonb_array_length(public._kontinent_regel('hoehle_rohstoffe')))::int,
      'menge', round(((public._kontinent_regel('hoehle_menge_min'))::text::numeric
                 + public._zufall(p_seed, 'hoehle_menge', p_x, p_y)::numeric
                 * ((public._kontinent_regel('hoehle_menge_max'))::text::numeric - (public._kontinent_regel('hoehle_menge_min'))::text::numeric)) / 100) * 100)
  end
$$;

CREATE FUNCTION public._kontinent_lage(p_seed text, p_x integer, p_y integer) RETURNS text
    LANGUAGE sql IMMUTABLE
    SET search_path TO ''
    AS $$
  select case when (p_x <> 0 or p_y <> 0)
      and public._zufall(p_seed, 'lage', p_x, p_y) < (public._kontinent_regel('lage_anteil'))::text::float8
    then public._kontinent_regel('lage_rohstoffe')->>floor(public._zufall(p_seed, 'lage_rohstoff', p_x, p_y)
           * jsonb_array_length(public._kontinent_regel('lage_rohstoffe')))::int end
$$;

CREATE FUNCTION public._kontinent_regel(p_name text) RETURNS jsonb
    LANGUAGE sql IMMUTABLE
    SET search_path TO ''
    AS $$
  select case p_name
    when 'radius' then '4'::jsonb          -- 4 Ringe um die Hauptsiedlung = 61 Felder
    -- Form (generator_version 2)
    when 'form_radius' then '8'::jsonb               -- größter Abstand von der Mitte
    when 'form_felder' then '75'::jsonb              -- ❓ ungefähre Zahl der Felder
    when 'form_streckung_min' then '1.5'::jsonb      -- ❓ Länge zu Breite
    when 'form_streckung_max' then '2.5'::jsonb
    when 'form_kueste' then '1.6'::jsonb             -- wie zerklüftet die Küste ist
    when 'bekannt_radius' then '1'::jsonb  -- am Anfang bekannt: eigenes Feld und direkte Nachbarn
    -- Gelände nach geglättetem Zufallswert (0 bis 1), von unten nach oben. ❓ Vorschlag von Claude
    when 'gelaende' then '[
      {"name":"See","bis":0.18},
      {"name":"Ebene","bis":0.45},
      {"name":"Wald","bis":0.65},
      {"name":"Hügel","bis":0.82},
      {"name":"Gebirge","bis":1.01}]'::jsonb
    -- Trupps
    when 'trupp_kosten' then '{"Ferrit":300,"Stahl":100}'::jsonb
    when 'trupp_ausbildung' then '1200'::jsonb        -- 20 Minuten Spielzeit; ❓ einer nach dem anderen
    when 'trupps_je_stufe' then '1'::jsonb
    -- Reisen: je Feld Entfernung (hin und zurück zusammen)
    when 'reise_dauer_feld' then '3600'::jsonb        -- 1 Stunde
    when 'reise_versorgung_feld' then '{"Nahrung":100,"Wasser":100}'::jsonb
    when 'reise_arbeiter' then '5'::jsonb             -- fehlen in der Siedlung, solange der Trupp unterwegs ist
    -- Risiko
    when 'risiko_spaet' then '0.15'::jsonb            -- kommt später zurück
    when 'spaet_faktor' then '1.5'::jsonb             -- ❓ dann dauert die Reise 50 % länger
    when 'risiko_verlust_nah' then '0.02'::jsonb      -- Nachbarfeld
    when 'risiko_verlust_weit' then '0.04'::jsonb     -- äußerster Ring
    -- Höhlen
    when 'hoehle_anteil' then '0.25'::jsonb           -- ❓ etwa jedes vierte Feld (nicht auf See)
    when 'hoehle_verlust' then '0.08'::jsonb          -- ersetzt das normale Risiko der Reise
    when 'hoehle_menge_min' then '500'::jsonb
    when 'hoehle_menge_max' then '1500'::jsonb
    when 'hoehle_rohstoffe' then '["Ferrit","Quarzit","Gestein","Kohle"]'::jsonb  -- ❓
    -- Siedlungen
    when 'siedlungen_max' then '4'::jsonb
    when 'kacheln_max' then '610'::jsonb              -- alle freigeschalteten Ringe aller Siedlungen zusammen
    when 'ringe_max' then '10'::jsonb                 -- Arche höchstens 8 Ringe, mit Landvermessung 10
    when 'kapsel_kosten' then '{"Ferrit":5000,"Gestein":3000,"Stahl":500}'::jsonb  -- jede weitere das Doppelte
    when 'kapsel_bauzeit' then '14400'::jsonb         -- 4 Stunden; ❓ eine nach der anderen
    when 'kapsel_reise_feld' then '3600'::jsonb       -- 1 Stunde pro Feld
    -- Transporte
    when 'transport_ladung' then '1000'::jsonb        -- Stufe 1, +32 % je Stufe
    when 'transport_fahrt_feld' then '1800'::jsonb    -- 30 Minuten pro Feld
    when 'transport_arbeiter' then '10'::jsonb        -- unterwegs gebunden (Lutz)
    when 'transport_energie' then '20'::jsonb         -- ❓ unterwegs gebunden
    -- Schwerpunkte
    when 'schwerpunkte' then '{
      "Bergbau": ["ferritmine","quarzitbohrer","steinbruch","kohlemine","gasfoerderung","oelbohrturm","seltene_erden_mine"],
      "Industrie": ["stahlwerk","betonmischwerk","glashuette","kunststoffwerk","siliziumschmelze"],
      "Landwirtschaft": ["treibhaus","wasserpumpe"]}'::jsonb   -- ❓ Zuordnung der Gebäude
    when 'schwerpunkt_bonus' then '0.2'::jsonb
    when 'schwerpunkt_ringe_max' then '5'::jsonb
    when 'schwerpunkt_wechsel_kosten' then '{"Ferrit":5000,"Stahl":500}'::jsonb
    when 'schwerpunkt_wechsel_zeit' then '43200'::jsonb   -- 12 Stunden ohne Bonus
    -- Reiche Lagen
    when 'lage_anteil' then '0.2'::jsonb               -- ❓ etwa jedes fünfte Feld
    when 'lage_rohstoffe' then '["Öl","Gas","Seltene Erden"]'::jsonb
    when 'lage_bonus' then '0.5'::jsonb                -- ❓ +50 % Förderung dieses Rohstoffs
    when 'siedlungsplatz_anteil' then '0.5'::jsonb    -- ❓ etwa jedes zweite Feld mit Ebene, Wald oder Hügel
  end
$$;

CREATE FUNCTION public._kontinent_seed(p_user uuid) RETURNS text
    LANGUAGE sql STABLE
    SET search_path TO ''
    AS $$
  select public._seed_ableiten(o.seed, 'kontinent', 0, 0) from public.orte o where o.user_id = public._spieler(p_user)
$$;

CREATE FUNCTION public._reise(p_x integer, p_y integer) RETURNS jsonb
    LANGUAGE sql IMMUTABLE
    SET search_path TO ''
    AS $$
  select jsonb_build_object(
    'entfernung', d,
    'dauer', d * (public._kontinent_regel('reise_dauer_feld'))::text::float8,
    'kosten', (select jsonb_object_agg(key, value::numeric * d) from jsonb_each_text(public._kontinent_regel('reise_versorgung_feld'))),
    'arbeiter', public._kontinent_regel('reise_arbeiter'),
    'spaet', public._kontinent_regel('risiko_spaet'),
    'verlust', round((nah + (weit - nah) * (d - 1) / greatest(1, rad - 1))::numeric, 4))
  from (select public._feld_abstand(p_x, p_y) as d,
               (public._kontinent_regel('risiko_verlust_nah'))::text::float8 as nah,
               (public._kontinent_regel('risiko_verlust_weit'))::text::float8 as weit,
               (public._kontinent_regel('form_radius'))::text::int as rad) w
$$;

CREATE FUNCTION public._reise_ankunft(p_start double precision, p_x integer, p_y integer) RETURNS double precision
    LANGUAGE sql IMMUTABLE
    SET search_path TO ''
    AS $$ select p_start + (public._reise(p_x, p_y)->>'dauer')::float8 / 2 $$;

CREATE FUNCTION public._zentrum_stufe(p_user uuid) RETURNS integer
    LANGUAGE sql STABLE
    SET search_path TO ''
    AS $$
  select coalesce(max(stufe), 0) from public.gebaeude where user_id = any(public._siedlungen(public._spieler(p_user))) and typ = 'expeditionszentrum'
$$;

CREATE FUNCTION public.spiel_expedition(p_x integer, p_y integer) RETURNS jsonb
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO ''
    AS $$
declare u uuid := public._expeditionsort(public._spieler(public._ort())); st record; rs jsonb := public._reise(p_x, p_y); tid bigint; z float8; erg text;
  frei float8;
begin
  perform public._aktualisieren(u);
  select * into st from public.spielstaende where user_id = u for update;
  if not ((p_x || ',' || p_y) = any(public._kontinent_felder(u))) then raise exception 'Dieses Feld gibt es nicht.'; end if;
  if public._kontinent_bekannt(u, p_x, p_y) then raise exception 'Dieses Feld ist schon erkundet.'; end if;
  if not exists (select 1 from (values (1,0),(-1,0),(0,1),(0,-1),(1,-1),(-1,1)) d(dx, dy)
                 where public._kontinent_bekannt(u, p_x + d.dx, p_y + d.dy)) then
    raise exception 'Trupps erreichen nur Felder, die an erkundetes Gebiet grenzen.';
  end if;
  if exists (select 1 from public.expeditionen where user_id = public._spieler(u) and x = p_x and y = p_y and not abgeschlossen) then
    raise exception 'Zu diesem Feld ist schon ein Trupp unterwegs.';
  end if;
  select t.id into tid from public.trupps t where t.user_id = public._spieler(u) and t.fertig <= st.spielzeit + 1e-9
    and not exists (select 1 from public.expeditionen e where e.trupp_id = t.id and not e.abgeschlossen)
    order by t.id limit 1;
  if tid is null then raise exception 'Kein Trupp bereit.'; end if;
  -- ❓ Der Trupp startet nur, wenn genug Arbeitskräfte frei sind
  frei := (public._bilanz(u, st.vorrat)->'frei'->>'arbeiter')::float8;
  if frei + 1e-9 < (rs->>'arbeiter')::float8 then
    raise exception 'Zu wenig freie Arbeitskräfte (% nötig, % frei).', rs->>'arbeiter', floor(frei);
  end if;
  perform public._bezahlen(u, rs->'kosten');
  -- Ergebnis auswürfeln (kein Teil der Welt, darum kein Seed)
  z := random();
  erg := case when z < (rs->>'verlust')::float8 then 'verloren'
              when z < (rs->>'verlust')::float8 + (rs->>'spaet')::float8 then 'spaet' else 'gut' end;
  insert into public.expeditionen (user_id, trupp_id, x, y, start, ende, ergebnis, kosten)
    values (public._spieler(u), tid, p_x, p_y, st.spielzeit,
            st.spielzeit + (rs->>'dauer')::float8
              * case when erg = 'spaet' then (public._kontinent_regel('spaet_faktor'))::text::float8 else 1 end,
            erg, rs->'kosten');
  perform public._aktualisieren(public._ort());
  return public._stand(public._ort());
end $$;

CREATE FUNCTION public.spiel_hoehle(p_reise bigint, p_untersuchen boolean) RETURNS jsonb
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO ''
    AS $$
declare u uuid := public._expeditionsort(public._spieler(public._ort())); st record; e record;
begin
  perform public._aktualisieren(u);
  select * into st from public.spielstaende where user_id = u;
  select * into e from public.expeditionen where id = p_reise and user_id = public._spieler(u) and not abgeschlossen for update;
  if not found then raise exception 'Diese Reise gibt es nicht mehr.'; end if;
  if e.entscheidung is not null then raise exception 'Das ist schon entschieden.'; end if;
  if st.spielzeit + 1e-9 < public._reise_ankunft(e.start, e.x, e.y)
     or public._kontinent_hoehle(public._kontinent_seed(u), e.x, e.y) is null then
    raise exception 'Hier gibt es keine Höhle.';
  end if;
  if p_untersuchen then
    -- Das Risiko der Höhle ersetzt das normale Risiko der Reise (eine Verspätung bleibt)
    update public.expeditionen set entscheidung = 'untersuchen',
      ergebnis = case when random() < (public._kontinent_regel('hoehle_verlust'))::text::float8 then 'verloren'
                      when ergebnis = 'spaet' then 'spaet' else 'gut' end
      where id = e.id;
  else
    update public.expeditionen set entscheidung = 'weiterziehen' where id = e.id;
  end if;
  perform public._aktualisieren(public._ort());
  return public._stand(public._ort());
end $$;

CREATE FUNCTION public.spiel_kontinent() RETURNS jsonb
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO ''
    AS $$
declare u uuid := auth.uid();  /* Spieler: der Kontinent gehört ihm */ s text; rad int := (public._kontinent_regel('form_radius'))::text::int; fe text[];
begin
  perform public._alle_aktualisieren(u);
  insert into public.orte (user_id) values (u) on conflict (user_id) do nothing;
  s := public._kontinent_seed(u);
  fe := public._kontinent_felder(u);
  return jsonb_build_object(
    'radius', rad,
    'felder', (select jsonb_agg(jsonb_build_object('x', a.x, 'y', b.y, 'bekannt', k.bekannt,
                 'gelaende', case when k.bekannt then public._kontinent_gelaende(s, a.x, b.y) end,
                 'siedlung', (select coalesce((select si.name from public.siedlungen si where si.id = o), 'Hauptsiedlung')
                   from unnest(public._siedlungen(u)) o where public._ort_lage(o) = array[a.x, b.y] limit 1),
                 'ort', (select o from unnest(public._siedlungen(u)) o where public._ort_lage(o) = array[a.x, b.y] limit 1),
                 'platz', k.bekannt and public._gruenden_sperre(u, a.x, b.y) is null,
                 'reich', case when k.bekannt then public._kontinent_lage(s, a.x, b.y) end,
                 -- erreichbar: im Nebel und grenzt an ein bekanntes Feld
                 'reise', case when not k.bekannt and exists (
                     select 1 from (values (1,0),(-1,0),(0,1),(0,-1),(1,-1),(-1,1)) d(dx, dy)
                     where public._kontinent_bekannt(u, a.x + d.dx, b.y + d.dy)) then public._reise(a.x, b.y) end)
                 order by a.x, b.y)
               from generate_series(-rad, rad) a(x), generate_series(-rad, rad) b(y)
               cross join lateral (select public._kontinent_bekannt(u, a.x, b.y) as bekannt) k
               where (a.x || ',' || b.y) = any(fe)));
end $$;

CREATE FUNCTION public.spiel_trupp_ausbilden() RETURNS jsonb
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO ''
    AS $$
declare u uuid := public._expeditionsort(public._spieler(public._ort())); st record; k jsonb := public._kontinent_regel('trupp_kosten'); ab float8;
begin
  perform public._aktualisieren(u);
  select * into st from public.spielstaende where user_id = u for update;
  if public._zentrum_stufe(u) < 1 then raise exception 'Erst ein Expeditionszentrum bauen.'; end if;
  if (select count(*) from public.trupps where user_id = public._spieler(u))
     >= least(5, public._zentrum_stufe(u) * (public._kontinent_regel('trupps_je_stufe'))::text::int) then
    raise exception 'Mehr Trupps gehen erst mit einer höheren Stufe des Expeditionszentrums.';
  end if;
  perform public._bezahlen(u, k);
  select greatest(st.spielzeit, coalesce(max(fertig), 0)) into ab from public.trupps where user_id = public._spieler(u);
  insert into public.trupps (user_id, fertig, kosten)
    values (public._spieler(u), ab + (public._kontinent_regel('trupp_ausbildung'))::text::float8, k);
  perform public._aktualisieren(public._ort());
  return public._stand(public._ort());
end $$;

REVOKE ALL ON FUNCTION public._expedition_stand(p_user uuid) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._expeditionen_abschliessen(p_user uuid, p_zeit double precision) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._expeditionsort(p_spieler uuid) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._k1_ringe(p_ort uuid) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._kontinent_bekannt(p_user uuid, p_x integer, p_y integer) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._kontinent_felder(p_spieler uuid) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._kontinent_form(p_seed text, p_version integer) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._kontinent_gelaende(p_seed text, p_x integer, p_y integer) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._kontinent_hoehle(p_seed text, p_x integer, p_y integer) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._kontinent_lage(p_seed text, p_x integer, p_y integer) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._kontinent_regel(p_name text) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._kontinent_seed(p_user uuid) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._reise(p_x integer, p_y integer) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._reise_ankunft(p_start double precision, p_x integer, p_y integer) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._zentrum_stufe(p_user uuid) FROM PUBLIC;

GRANT ALL ON FUNCTION public.spiel_expedition(p_x integer, p_y integer) TO authenticated;

GRANT ALL ON FUNCTION public.spiel_hoehle(p_reise bigint, p_untersuchen boolean) TO authenticated;

GRANT ALL ON FUNCTION public.spiel_kontinent() TO authenticated;

GRANT ALL ON FUNCTION public.spiel_trupp_ausbilden() TO authenticated;
