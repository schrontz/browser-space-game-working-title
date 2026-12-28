-- Modul forschung: Funktionen und ihre Rechte.
-- Aktueller Stand. Bei Änderungen diese Datei anpassen UND eine Migration anlegen;
-- die Prüfung module_pruefen.sh stellt sicher, dass beides dasselbe ergibt.

CREATE FUNCTION public._auftrag_forschung(p_user uuid) RETURNS TABLE(id bigint, start double precision, bedarf jsonb)
    LANGUAGE sql STABLE
    SET search_path TO ''
    AS $$
  -- Laufende Forschungen und ihr Bedarf an Arbeitern und Energie
  select fa.id, fa.start, public._forschung_bedarf(fa.forschung, fa.ziel_stufe)
  from public.forschungsauftraege fa where fa.user_id = p_user and fa.start is not null
$$;

CREATE FUNCTION public._ereignis_forschung(p_user uuid, p_zeit double precision, p_bilanz jsonb) RETURNS double precision
    LANGUAGE sql STABLE
    SET search_path TO ''
    AS $$
  -- Forschung: nächste fertige Forschung (pausierte zählen nicht, ihre Zeit läuft nicht). Forschungen der anderen
  -- Siedlungen wirken auch hier, deshalb hält die Zeitrechnung auch dort an.
  select least(
    (select min(ende) from public.forschungsauftraege where user_id = p_user and ende is not null
       and id <> all(array(select jsonb_array_elements_text(p_bilanz->'forschung_pausiert'))::bigint[])),
    (select min(ende) from public.forschungsauftraege where user_id <> p_user and ende > p_zeit
       and user_id = any(public._siedlungen(public._spieler(p_user)))))
$$;

CREATE FUNCTION public._forschung_abschliessen(p_user uuid, p_zeit double precision) RETURNS void
    LANGUAGE plpgsql
    SET search_path TO ''
    AS $$
declare a record; alt int; ko uuid;
begin
  for a in select * from public.forschungsauftraege
           where user_id = p_user and ende is not null and ende <= p_zeit + 1e-9 order by ende, id loop
    insert into public.forschungen (user_id, forschung, stufe) values (public._spieler(p_user), a.forschung, a.ziel_stufe)
      on conflict (user_id, forschung) do update set stufe = greatest(public.forschungen.stufe, excluded.stufe);
    if a.forschung = 'K1' then
      -- Landvermessung wirkt in der Siedlung mit dem Kolonielabor
      ko := coalesce((select g.user_id from public.gebaeude g where g.typ = 'kolonielabor'
                      and g.user_id = any(public._siedlungen(public._spieler(p_user))) limit 1), p_user);
      select ringe into alt from public.spielstaende where user_id = ko;
      update public.spielstaende set ringe = alt + 1 where user_id = ko;
      perform public._vorkommen_verteilen(ko, alt + 1, alt + 1, (public._regel('vorkommen_pro_ring'))::text::int);
    end if;
    delete from public.forschungsauftraege where id = a.id;
  end loop;
  perform public._forschung_starten(p_user, p_zeit);
end $$;

CREATE FUNCTION public._forschung_bedarf(p_forschung text, p_stufe integer) RETURNS jsonb
    LANGUAGE sql STABLE
    SET search_path TO ''
    AS $$
  select public._regel('forschung_bedarf')->(coalesce(f.baumstufe,
           (select count(*)::int from jsonb_array_elements_text(public._regel('forschung_bedarf_stufen')) s
            where s::int <= greatest(p_stufe, 1))) - 1)
  from public.forschung_typen f where f.id = p_forschung
$$;

CREATE FUNCTION public._forschung_dauer(p_user uuid, p_forschung text, n integer) RETURNS double precision
    LANGUAGE sql STABLE
    SET search_path TO ''
    AS $$
  select ((public._forschung_kosten(f.id, n))->>'dauer')::float8
         * power(0.9, greatest(public._labor_stufe(p_user, f.labor), 1) - 1)
  from public.forschung_typen f where f.id = p_forschung
$$;

CREATE FUNCTION public._forschung_kosten(p_forschung text, n integer) RETURNS jsonb
    LANGUAGE sql STABLE
    SET search_path TO ''
    AS $$
  select case when f.baumstufe is null then
    -- Forschung mit Stufen: Start 50 Punkte, 20 Minuten, 150 Ferrit + 100 Quarzit; ×1,5 je Stufe
    jsonb_build_object(
      'punkte', round(50 * power(1.5, n - 1)),
      'dauer', 1200 * power(1.5, n - 1),
      'kosten', jsonb_build_object('Ferrit', round(150 * power(1.5, n - 1)), 'Quarzit', round(100 * power(1.5, n - 1))))
  else (public._regel('forschung_baumstufen'))->(f.baumstufe - 1) end
  from public.forschung_typen f where f.id = p_forschung
$$;

CREATE FUNCTION public._forschung_laborstufe_noetig(p_user uuid, p_forschung text) RETURNS integer
    LANGUAGE sql STABLE
    SET search_path TO ''
    AS $$
  select case when f.baumstufe is null then public._forschung_naechste(p_user, f.id)
              else (array[1, 3, 6, 10])[f.baumstufe] end
  from public.forschung_typen f where f.id = p_forschung
$$;

CREATE FUNCTION public._forschung_naechste(p_user uuid, p_forschung text) RETURNS integer
    LANGUAGE sql STABLE
    SET search_path TO ''
    AS $$
  select greatest(public._forschung_stufe(p_user, p_forschung),
    coalesce((select max(ziel_stufe) from public.forschungsauftraege where user_id = p_user and forschung = p_forschung), 0)) + 1
$$;

CREATE FUNCTION public._forschung_preis(p_user uuid, p_forschung text, n integer) RETURNS jsonb
    LANGUAGE sql STABLE
    SET search_path TO ''
    AS $$
  -- Was der Spieler für seine nächste Stufe zahlt: die Kosten, mit einem offenen Fund der Stufe Technik um den Rabatt billiger.
  -- Die Dauer bleibt gleich.
  select case when public._technik_rabatt(p_user, p_forschung) is null then k else k || jsonb_build_object('rabatt', r,
      'punkte', round((k->>'punkte')::numeric * (1 - r)),
      'kosten', (select jsonb_object_agg(key, round(value::numeric * (1 - r))) from jsonb_each_text(k->'kosten'))) end
  from (select public._forschung_kosten(p_forschung, n) as k, (public._lore_regel('technik')->>'rabatt')::numeric as r) x
$$;

CREATE FUNCTION public._forschung_sperre(p_user uuid, p_forschung text) RETURNS text
    LANGUAGE sql STABLE
    SET search_path TO ''
    AS $$
  select case
    when not public._lore_forschung_offen(p_user, f.id) then 'Dafür fehlt noch ein Fund aus einer Höhle.'
    when public._forschung_stufe(p_user, f.id) >= f.hoechststufe then 'Höchststufe erreicht.'
    when public._forschung_naechste(p_user, f.id) > f.hoechststufe then 'Ist schon in der Warteliste.'
    when public._labor_stufe(p_user, f.labor) < 1 then 'Braucht ein ' || l.name || '.'
    when public._labor_stufe(p_user, f.labor) < public._forschung_laborstufe_noetig(p_user, f.id) then
      'Braucht ' || l.name || ' Stufe ' || public._forschung_laborstufe_noetig(p_user, f.id) || '.'
    when exists (select 1 from unnest(f.voraussetzungen) v where public._forschung_stufe(p_user, v) < 1) then
      'Erst erforschen: ' || (select string_agg(t.name, ', ') from unnest(f.voraussetzungen) v
                              join public.forschung_typen t on t.id = v where public._forschung_stufe(p_user, v) < 1) || '.'
  end
  from public.forschung_typen f join public.gebaeude_typen l on l.id = f.labor where f.id = p_forschung
$$;

CREATE FUNCTION public._forschung_stand(p_user uuid) RETURNS jsonb
    LANGUAGE sql STABLE
    SET search_path TO ''
    AS $$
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
            public._forschung_preis(p_user, f.id, n.stufe) || jsonb_build_object('stufe', n.stufe,
              'bedarf', public._forschung_bedarf(f.id, n.stufe),
              'dauer', public._forschung_dauer(p_user, f.id, n.stufe)) end,
          'sperre', public._forschung_sperre(p_user, f.id)) order by f.labor, f.reihenfolge)
        from public.forschung_typen f cross join lateral (select public._forschung_naechste(p_user, f.id) as stufe) n
        where public._lore_forschung_offen(p_user, f.id)),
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
$$;

CREATE FUNCTION public._forschung_starten(p_user uuid, p_zeit double precision) RETURNS void
    LANGUAGE plpgsql
    SET search_path TO ''
    AS $$
declare l text; a record; frei jsonb; b jsonb;
begin
  for l in select distinct g.typ from public.gebaeude g
           where g.user_id = p_user and g.stufe >= 1 and g.typ in (select distinct labor from public.forschung_typen) loop
    continue when exists (select 1 from public.forschungsauftraege where user_id = p_user and labor = l and start is not null);
    select * into a from public.forschungsauftraege where user_id = p_user and labor = l and start is null order by id limit 1;
    continue when not found;
    frei := public._bilanz(p_user, (select vorrat from public.spielstaende where user_id = p_user))->'frei';
    b := public._forschung_bedarf(a.forschung, a.ziel_stufe);
    continue when (b->>'arbeiter')::float8 > (frei->>'arbeiter')::float8 + 1e-9
               or (b->>'energie')::float8 * greatest(0, 1 - (public._regel('forschung_bonus'))::text::float8 * public._forschung_stufe(p_user, 'E2'))
                  > (frei->>'energie')::float8 + 1e-9;
    update public.forschungsauftraege
      set start = p_zeit, ende = p_zeit + public._forschung_dauer(p_user, a.forschung, a.ziel_stufe)
      where id = a.id;
  end loop;
end $$;

CREATE FUNCTION public._forschung_stufe(p_user uuid, p_forschung text) RETURNS integer
    LANGUAGE sql STABLE
    SET search_path TO ''
    AS $$
  select coalesce((select stufe from public.forschungen where user_id = public._spieler(p_user) and forschung = p_forschung), 0)
$$;

CREATE FUNCTION public._forschung_vorrat_max(p_user uuid) RETURNS double precision
    LANGUAGE sql STABLE
    SET search_path TO ''
    AS $$
  select greatest(
    coalesce((select sum(300 * power(1.5, g.stufe - 1)) from public.gebaeude g
              where g.user_id = p_user and g.stufe >= 1 and g.typ in (select distinct labor from public.forschung_typen)), 0),
    coalesce((select max(((public._forschung_kosten(f.id, public._forschung_naechste(p_user, f.id)))->>'punkte')::float8)
              from public.forschung_typen f where public._forschung_sperre(p_user, f.id) is null), 0))
$$;

CREATE FUNCTION public._forschungsort(p_spieler uuid) RETURNS uuid
    LANGUAGE sql STABLE
    SET search_path TO ''
    AS $$
  select coalesce((select g.user_id from public.gebaeude g
                   where g.user_id = any(public._siedlungen(p_spieler))
                     and g.typ in (select distinct labor from public.forschung_typen)
                   group by g.user_id order by count(*) desc, (g.user_id <> p_spieler) limit 1), p_spieler)
$$;

CREATE FUNCTION public._labor_stufe(p_user uuid, p_labor text) RETURNS integer
    LANGUAGE sql STABLE
    SET search_path TO ''
    AS $$
  select coalesce((select max(stufe) from public.gebaeude where user_id = p_user and typ = p_labor), 0)
$$;

CREATE FUNCTION public._mod_forschung(p_ort uuid, p_kontext jsonb) RETURNS TABLE(gebaeude_id bigint, wert text, rohstoff text, faktor double precision)
    LANGUAGE sql STABLE
    SET search_path TO ''
    AS $$
  -- W1 Bergbau: Grundrohstoffe +5 % je Stufe; E2: Energiebedarf −5 % je Stufe (auch für Aufträge);
  -- K2: Wohngebäude +5 % Bewohner je Stufe; K3: Treibhaus +5 % Nahrung und −5 % Wasser je Stufe
  with f as (select (public._regel('forschung_bonus'))::text::float8 as fb,
                    public._forschung_stufe(p_ort, 'W1') as w1, public._forschung_stufe(p_ort, 'E2') as e2,
                    public._forschung_stufe(p_ort, 'K2') as k2, public._forschung_stufe(p_ort, 'K3') as k3)
  select null::bigint, 'erzeugt', roh, 1 + fb * w1
    from f, jsonb_array_elements_text(public._regel('vorkommen_rohstoffe')) roh where w1 > 0
  union all select null, 'energie_minus', null, greatest(0, 1 - fb * e2) from f where e2 > 0
  union all select g.id, 'bewohner', null, 1 + fb * k2 from f, public.gebaeude g
    where k2 > 0 and g.user_id = p_ort and g.stufe >= 1 and g.typ = 'wohngebaeude'
  union all select g.id, 'erzeugt', 'Nahrung', 1 + fb * k3 from f, public.gebaeude g
    where k3 > 0 and g.user_id = p_ort and g.stufe >= 1 and g.typ = 'treibhaus'
  union all select g.id, 'verbraucht', 'Wasser', greatest(0, 1 - fb * k3) from f, public.gebaeude g
    where k3 > 0 and g.user_id = p_ort and g.stufe >= 1 and g.typ = 'treibhaus'
$$;

CREATE FUNCTION public._pause_forschung(p_ids bigint[], p_dauer double precision) RETURNS void
    LANGUAGE sql
    SET search_path TO ''
    AS $$
  -- Pausierte Forschungen (zu wenig Arbeiter oder Energie): ihre Zeit läuft nicht weiter
  update public.forschungsauftraege set start = start + p_dauer, ende = ende + p_dauer where id = any(p_ids)
$$;

CREATE FUNCTION public._stand_forschung(p_user uuid) RETURNS jsonb
    LANGUAGE sql STABLE
    SET search_path TO ''
    AS $$
  -- Anzeige: Forschungsbaum und laufende Forschungen
  select jsonb_build_object(
    'forschung', public._forschung_stand(public._forschungsort(public._spieler(p_user))))
  from public.spielstaende s where s.user_id = p_user
$$;

CREATE FUNCTION public.spiel_forschen(p_forschung text) RETURNS jsonb
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO ''
    AS $$
declare u uuid := public._forschungsort(public._spieler(public._ort())); st record; f record; n int; k jsonb; sperre text; wartend int; plaetze int;
begin
  perform public._aktualisieren(u);
  select * into st from public.spielstaende where user_id = u for update;
  select * into f from public.forschung_typen where id = p_forschung;
  if not found then raise exception 'Unbekannte Forschung'; end if;
  sperre := public._forschung_sperre(u, p_forschung);
  if sperre is not null then raise exception '%', sperre; end if;
  n := public._forschung_naechste(u, p_forschung);
  if p_forschung = 'K1' then
    -- Landvermessung bringt einen Ring in der Siedlung mit dem Kolonielabor: passt er in den Kachelvorrat?
    perform public._ring_pruefen(o, public._ringe_geplant(o) + 1)
      from (select coalesce((select g.user_id from public.gebaeude g where g.typ = 'kolonielabor'
              and g.user_id = any(public._siedlungen(public._spieler(u))) limit 1), u) as o) x;
  end if;
  k := public._forschung_preis(u, p_forschung, n);
  if st.forschungspunkte < (k->>'punkte')::float8 then
    raise exception 'Nicht genug Forschungspunkte (% von % da).', floor(st.forschungspunkte), k->>'punkte';
  end if;
  perform public._bezahlen(u, k->'kosten');
  update public.spielstaende set forschungspunkte = forschungspunkte - (k->>'punkte')::float8 where user_id = u;
  insert into public.forschungsauftraege (user_id, forschung, ziel_stufe, labor, kosten, punkte)
    values (u, p_forschung, n, f.labor, k->'kosten', (k->>'punkte')::float8);
  -- Der Rabatt aus einem Fund gilt einmal, beim Abbrechen kommt er zurück
  update public.lore_funde set rabatt_stufe = n where id = public._technik_rabatt(u, p_forschung);
  perform public._forschung_starten(u, st.spielzeit);
  select count(*) into wartend from public.forschungsauftraege where user_id = u and start is null;
  select count(distinct typ) + 1 into plaetze from public.gebaeude where user_id = u and stufe >= 1
    and typ in (select distinct labor from public.forschung_typen);
  if wartend > plaetze then
    raise exception 'Die Forschungs-Warteliste ist voll (% Plätze).', plaetze;
  end if;
  perform public._aktualisieren(public._ort());
  return public._stand(public._ort());
end $$;

CREATE FUNCTION public.spiel_forschung_abbrechen(p_auftrag bigint) RETURNS jsonb
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO ''
    AS $$
declare u uuid := public._forschungsort(public._spieler(public._ort())); st record; a record;
begin
  perform public._aktualisieren(u);
  select * into st from public.spielstaende where user_id = u;
  select * into a from public.forschungsauftraege where id = p_auftrag and user_id = u;
  if not found then raise exception 'Auftrag nicht gefunden'; end if;
  if exists (select 1 from public.forschungsauftraege where user_id = u and forschung = a.forschung and ziel_stufe > a.ziel_stufe) then
    raise exception 'Bitte zuerst die höhere Stufe dieser Forschung abbrechen.';
  end if;
  perform public._gutschreiben(u, a.kosten);
  update public.spielstaende set forschungspunkte = forschungspunkte + a.punkte where user_id = u;
  delete from public.forschungsauftraege where id = a.id;
  update public.lore_funde set rabatt_stufe = null
    where user_id = public._spieler(u) and stufe = 3 and rabatt_stufe = a.ziel_stufe and public._technik_forschung(nummer) = a.forschung;
  perform public._forschung_starten(u, st.spielzeit);
  perform public._aktualisieren(public._ort());
  return public._stand(public._ort());
end $$;

REVOKE ALL ON FUNCTION public._auftrag_forschung(p_user uuid) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._ereignis_forschung(p_user uuid, p_zeit double precision, p_bilanz jsonb) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._forschung_abschliessen(p_user uuid, p_zeit double precision) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._forschung_bedarf(p_forschung text, p_stufe integer) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._forschung_dauer(p_user uuid, p_forschung text, n integer) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._forschung_kosten(p_forschung text, n integer) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._forschung_laborstufe_noetig(p_user uuid, p_forschung text) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._forschung_naechste(p_user uuid, p_forschung text) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._forschung_preis(p_user uuid, p_forschung text, n integer) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._forschung_sperre(p_user uuid, p_forschung text) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._forschung_stand(p_user uuid) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._forschung_starten(p_user uuid, p_zeit double precision) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._forschung_stufe(p_user uuid, p_forschung text) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._forschung_vorrat_max(p_user uuid) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._forschungsort(p_spieler uuid) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._labor_stufe(p_user uuid, p_labor text) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._mod_forschung(p_ort uuid, p_kontext jsonb) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._pause_forschung(p_ids bigint[], p_dauer double precision) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._stand_forschung(p_user uuid) FROM PUBLIC;

REVOKE ALL ON FUNCTION public.spiel_forschen(p_forschung text) FROM PUBLIC;
GRANT ALL ON FUNCTION public.spiel_forschen(p_forschung text) TO authenticated;

REVOKE ALL ON FUNCTION public.spiel_forschung_abbrechen(p_auftrag bigint) FROM PUBLIC;
GRANT ALL ON FUNCTION public.spiel_forschung_abbrechen(p_auftrag bigint) TO authenticated;
