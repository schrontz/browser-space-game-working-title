-- Spielstand nachholen: drei Fehler in der Zeitrechnung (Spiel-Check vom 26.12.2026, abgesprochen von Jan und Lutz).
-- 1. Nach langer Abwesenheit mit Transportrouten brach das Laden nach 8 Sekunden ab, und der Spielstand steckte fest.
--    Jetzt wird nach 3 Sekunden Rechenzeit gespeichert, der nächste Aufruf macht dort weiter.
-- 2. Lieferungen an die Hauptsiedlung kamen offline erst am Ende an, weil jede Siedlung für sich gerechnet wurde.
--    Jetzt ist immer die Siedlung dran, deren Uhr am weitesten zurückliegt.
-- 3. Gleichzeitige Anfragen blockierten sich oder schenkten Spielzeit. Jetzt sperrt jeder Spielzug zuerst den Spieler.
-- Erzeugt mit werkzeuge/migration_erzeugen.py, nur _transport_fahrzeit von Hand nach vorne geholt (wird gleich gebraucht).

CREATE OR REPLACE FUNCTION public._transport_fahrzeit(p_von uuid, p_nach uuid)
 RETURNS double precision
 LANGUAGE plpgsql
 STABLE
 SET search_path TO ''
AS $function$
  -- Einfache Fahrt zwischen zwei Siedlungen in Spielsekunden, mindestens ein Feld
declare a int[] := public._ort_lage(p_von); b int[] := public._ort_lage(p_nach);
begin
  return greatest(1, public._feld_abstand(a[1] - b[1], a[2] - b[2])) * (public._kontinent_regel('transport_fahrt_feld'))::text::float8;
end $function$;
revoke execute on function public._transport_fahrzeit(uuid,uuid) from public, anon, authenticated;

CREATE OR REPLACE FUNCTION public._aktualisieren(p_user uuid)
 RETURNS void
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
  -- Kern: vor jedem Spielzug. Rechnet alle Siedlungen des Spielers bis jetzt weiter, p_user auf jeden Fall einmal.
begin
  if p_user is null then raise exception 'Nicht eingeloggt'; end if;
  if public._nachholen(public._spieler(p_user), array[p_user]) > 0 then
    raise exception 'Deine Siedlungen holen noch die Zeit seit deinem letzten Besuch nach. Bitte einen Moment warten.';
  end if;
end $function$;
revoke execute on function public._aktualisieren(uuid) from public, anon, authenticated;

CREATE OR REPLACE FUNCTION public._alle_aktualisieren(p_spieler uuid)
 RETURNS void
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
  -- Kern: wie _aktualisieren, aber jede Siedlung wird auf jeden Fall einmal gerechnet
begin
  if public._nachholen(p_spieler, public._siedlungen(p_spieler)) > 0 then
    raise exception 'Deine Siedlungen holen noch die Zeit seit deinem letzten Besuch nach. Bitte einen Moment warten.';
  end if;
end $function$;
revoke execute on function public._alle_aktualisieren(uuid) from public, anon, authenticated;

CREATE OR REPLACE FUNCTION public._ereignis_forschung(p_user uuid, p_zeit double precision, p_bilanz jsonb)
 RETURNS double precision
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
  -- Forschung: nächste fertige Forschung (pausierte zählen nicht, ihre Zeit läuft nicht). Forschungen der anderen
  -- Siedlungen wirken auch hier, deshalb hält die Zeitrechnung auch dort an.
  select least(
    (select min(ende) from public.forschungsauftraege where user_id = p_user and ende is not null
       and id <> all(array(select jsonb_array_elements_text(p_bilanz->'forschung_pausiert'))::bigint[])),
    (select min(ende) from public.forschungsauftraege where user_id <> p_user and ende > p_zeit
       and user_id = any(public._siedlungen(public._spieler(p_user)))))
$function$;
revoke execute on function public._ereignis_forschung(uuid,double precision,jsonb) from public, anon, authenticated;

CREATE OR REPLACE FUNCTION public._ereignis_logistik(p_user uuid, p_zeit double precision, p_bilanz jsonb)
 RETURNS double precision
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
  -- Logistik: Ankunft hier, Rückkehr hierher, fällige Routen von hier. Dazu die frühestmögliche Ankunft der nächsten Fahrt
  -- einer Route hierher: Dort wartet diese Siedlung, bis die andere so weit gerechnet ist.
  select least(
    (select min(ankunft) from public.transporte where ort_nach = p_user and not geliefert),
    (select min(zurueck) from public.transporte where user_id = p_user and not frei),
    (select min(naechste) from public.routen where user_id = p_user),
    (select min(r.naechste + public._transport_fahrzeit(r.user_id, p_user)) from public.routen r where r.ort_nach = p_user))
$function$;
revoke execute on function public._ereignis_logistik(uuid,double precision,jsonb) from public, anon, authenticated;

CREATE OR REPLACE FUNCTION public._fortschreiben(p_user uuid, p_bis double precision)
 RETURNS void
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
  -- Kern: genau einen Zeitabschnitt weiterrechnen, höchstens bis p_bis. Die Schleife darüber ist _nachholen.
declare
  res text[] := array(select jsonb_array_elements_text(public._regel('rohstoffe')));
  t float8; v jsonb; bil jsonb; cap float8; cap_lager float8; cap_gas float8; tn float8; te float8;
  rate float8; s float8; neu float8; k int;
  fp float8; fmax float8;
begin
  select spielzeit, vorrat, forschungspunkte into t, v, fp from public.spielstaende where user_id = p_user for update;
  bil := public._bilanz(p_user, v);
  cap_lager := (bil->>'lagerplatz')::float8;
  cap_gas := (bil->>'gasplatz')::float8;
  -- Abschnitt endet beim nächsten Ereignis eines Moduls …
  tn := p_bis;
  te := public._naechstes_ereignis(p_user, t, bil);
  if te is not null then tn := least(tn, greatest(te, t)); end if;
  -- … oder wenn ein Lager leer oder voll wird
  for k in 1..array_length(res, 1) loop
    cap := case when public._regel('tank_rohstoffe') ? res[k] then cap_gas else cap_lager end;
    rate := (bil->'raten'->>res[k])::float8 / 3600;
    s := coalesce((v->>res[k])::float8, 0);
    if rate < 0 and s > 1e-6 then tn := least(tn, t + s / -rate); end if;
    if rate > 0 and s < cap - 1e-6 then tn := least(tn, t + (cap - s) / rate); end if;
  end loop;
  if tn < t then tn := t; end if;

  for k in 1..array_length(res, 1) loop
    cap := case when public._regel('tank_rohstoffe') ? res[k] then cap_gas else cap_lager end;
    rate := (bil->'raten'->>res[k])::float8 / 3600;
    s := coalesce((v->>res[k])::float8, 0);
    neu := s + rate * (tn - t);
    if rate > 0 then neu := least(neu, greatest(cap, s)); end if;
    if neu < 1e-6 then neu := 0; end if;
    if abs(neu - cap) < 1e-6 then neu := cap; end if;
    v := v || jsonb_build_object(res[k], neu);
  end loop;

  -- Forschungspunkte: wachsen bis zum Vorrat (ein höherer Stand bleibt, sinkt aber nicht durch das Limit)
  fmax := public._forschung_vorrat_max(p_user);
  if fp < fmax then fp := least(fmax, fp + (bil->>'forschung_rate')::float8 / 3600 * (tn - t)); end if;

  update public.spielstaende set vorrat = v, spielzeit = tn, forschungspunkte = fp where user_id = p_user;
  -- Pausierte Forschungen und Erkundungen (zu wenig Arbeiter oder Energie): ihre Zeit läuft nicht weiter
  if tn > t then
    perform public._auftraege_pausieren(bil, tn - t);
  end if;
  perform public._ereignisse_abschliessen(p_user, tn, p_bis);
end $function$;
revoke execute on function public._fortschreiben(uuid,double precision) from public, anon, authenticated;

CREATE OR REPLACE FUNCTION public._nachholen(p_spieler uuid, p_mindestens uuid[])
 RETURNS double precision
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
  -- Kern: alle Siedlungen eines Spielers gemeinsam bis jetzt weiterrechnen. Gibt zurück, wie viele Spielsekunden noch
  -- fehlen (0 = fertig).
  -- * Zuerst den ganzen Spieler sperren: Gleichzeitige Anfragen warten hier und kommen sich nicht in die Quere.
  -- * Immer ist die Siedlung dran, deren Uhr am weitesten zurückliegt. So passieren Dinge zwischen Siedlungen
  --   (Transporte, Forschung) in der richtigen Reihenfolge.
  -- * Dauert es zu lange (Spielwert rechenzeit_max), hört die Funktion auf. Das Geschaffte bleibt gespeichert, und
  --   echtzeit zeigt, bis wohin gerechnet ist. Der nächste Aufruf macht dort weiter.
  -- Siedlungen in p_mindestens bekommen auch ohne vergangene Zeit einen Abschnitt.
declare
  orte uuid[]; o uuid; st record; ziele jsonb := '{}'; offen uuid[] := p_mindestens; fehlt float8 := 0;
  runde int := 0; anfang float8; schluss timestamptz;
  grenze interval := make_interval(secs => (public._regel('rechenzeit_max'))::text::float8);
begin
  if p_spieler is null then raise exception 'Nicht eingeloggt'; end if;
  perform public._spieler_sperren(p_spieler);
  -- Rechenzeit zählt ab der Sperre. Hat die Anfrage lange darauf gewartet, bleibt weniger (Supabase zählt das Warten mit).
  schluss := least(clock_timestamp() + grenze, statement_timestamp() + 2 * grenze);
  orte := public._siedlungen(p_spieler);

  foreach o in array orte loop
    if o = any(p_mindestens) then  -- beim allerersten Aufruf: Spielstand und Arche anlegen
      insert into public.spielstaende (user_id, vorrat, spieler) values (o, public._regel('startvorrat'), p_spieler)
        on conflict (user_id) do nothing;
      insert into public.gebaeude (user_id, typ, q, r, stufe) values (o, 'arche', 0, 0, 1)
        on conflict (user_id, q, r) do nothing;
    end if;
    select * into st from public.spielstaende where user_id = o for update;
    if not exists (select 1 from public.vorkommen where user_id = o) then
      perform public._vorkommen_verteilen(o, 1, st.ringe, (public._regel('vorkommen_start'))::text::int);
    end if;
    -- now() ist der Beginn der Anfrage. Hat sie auf eine andere gewartet, kann echtzeit schon weiter sein: dann ist nichts vergangen.
    ziele := ziele || jsonb_build_object(o::text,
      st.spielzeit + greatest(0, extract(epoch from (now() - st.echtzeit))::float8) * st.zeitfaktor);
  end loop;

  select sum(spielzeit) into anfang from public.spielstaende where user_id = any(orte);
  loop
    select s.user_id into o from public.spielstaende s
      where s.user_id = any(orte) and (s.spielzeit < (ziele->>s.user_id::text)::float8 or s.user_id = any(offen))
      order by s.spielzeit, array_position(orte, s.user_id) limit 1;
    exit when not found;
    exit when runde > 0 and clock_timestamp() > schluss;
    perform public._fortschreiben(o, (ziele->>o::text)::float8);
    offen := array_remove(offen, o); runde := runde + 1;
  end loop;

  update public.spielstaende s
    set echtzeit = greatest(s.echtzeit, now() - make_interval(secs => greatest(0, (ziele->>s.user_id::text)::float8 - s.spielzeit) / s.zeitfaktor))
    where s.user_id = any(orte);
  select max(greatest(0, (ziele->>s.user_id::text)::float8 - s.spielzeit)) into fehlt
    from public.spielstaende s where s.user_id = any(orte);
  -- Notausgang: Tritt die Rechnung auf der Stelle, überspringt sie die fehlende Zeit, damit der Spielstand nicht feststeckt
  if fehlt > 0 and runde >= 50 and (select sum(spielzeit) from public.spielstaende where user_id = any(orte)) <= anfang then
    raise warning 'Zeitrechnung kommt nicht voran, Spieler %, % Spielsekunden übersprungen', p_spieler, fehlt;
    update public.spielstaende s set spielzeit = greatest(s.spielzeit, (ziele->>s.user_id::text)::float8), echtzeit = greatest(s.echtzeit, now())
      where s.user_id = any(orte);
    return 0;
  end if;
  return fehlt;
end $function$;
revoke execute on function public._nachholen(uuid,uuid[]) from public, anon, authenticated;

CREATE OR REPLACE FUNCTION public._spieler_sperren(p_spieler uuid)
 RETURNS void
 LANGUAGE sql
 SET search_path TO ''
AS $function$
  -- Kern: ein Spielzug je Spieler zur selben Zeit. Gilt bis zum Ende der Anfrage, mehrfaches Sperren schadet nicht.
  -- Immer vor allen anderen Änderungen aufrufen. Später bei mehreren Spielern: in fester Reihenfolge (kleinste ID zuerst).
  select pg_advisory_xact_lock(hashtextextended('spieler ' || p_spieler::text, 0))
$function$;
revoke execute on function public._spieler_sperren(uuid) from public, anon, authenticated;

CREATE OR REPLACE FUNCTION public._transport_starten(p_von uuid, p_nach uuid, p_ladung jsonb, p_zeit double precision, p_route bigint)
 RETURNS text
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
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
end $function$;
revoke execute on function public._transport_starten(uuid,uuid,jsonb,double precision,bigint) from public, anon, authenticated;

CREATE OR REPLACE FUNCTION public.spiel_laden()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
  -- Nach langer Abwesenheit reicht ein Aufruf eventuell nicht: Dann steht im Stand 'aufholen' (fehlende Spielsekunden),
  -- und der Browser lädt gleich weiter.
declare sp uuid := public._spieler(public._ort()); fehlt float8;
begin
  fehlt := public._nachholen(sp, public._siedlungen(sp));
  return public._stand(public._ort()) || case when fehlt > 0 then jsonb_build_object('aufholen', fehlt) else '{}' end;
end $function$;
revoke execute on function public.spiel_laden() from public, anon, authenticated;
grant execute on function public.spiel_laden() to authenticated;

CREATE OR REPLACE FUNCTION public.spiel_neustart()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  if auth.uid() is null then raise exception 'Nicht eingeloggt'; end if;
  perform public._spieler_sperren(auth.uid());
  -- Weitere Siedlungen zuerst (ihre Spielstände), dann die Hauptsiedlung
  delete from public.bauauftraege where user_id in (select id from public.siedlungen where user_id = auth.uid());
  delete from public.forschungsauftraege where user_id in (select id from public.siedlungen where user_id = auth.uid());
  delete from public.erkundungen where user_id in (select id from public.siedlungen where user_id = auth.uid());
  delete from public.erkundet where user_id in (select id from public.siedlungen where user_id = auth.uid());
  delete from public.vorkommen where user_id in (select id from public.siedlungen where user_id = auth.uid());
  delete from public.gebaeude where user_id in (select id from public.siedlungen where user_id = auth.uid());
  delete from public.orte where user_id in (select id from public.siedlungen where user_id = auth.uid());
  delete from public.spielstaende where user_id in (select id from public.siedlungen where user_id = auth.uid());
  delete from public.bauauftraege where user_id = auth.uid();
  delete from public.forschungsauftraege where user_id = auth.uid();
  delete from public.forschungen where user_id = auth.uid();
  delete from public.erkundungen where user_id = auth.uid();
  delete from public.erkundet where user_id = auth.uid();
  delete from public.vorkommen where user_id = auth.uid();
  delete from public.gebaeude where user_id = auth.uid();
  delete from public.spielstaende where user_id = auth.uid();
  return public.spiel_laden();
end $function$;
revoke execute on function public.spiel_neustart() from public, anon, authenticated;
grant execute on function public.spiel_neustart() to authenticated;

CREATE OR REPLACE FUNCTION public.spiel_route(p_nach uuid, p_rohstoff text, p_menge double precision, p_stunden double precision)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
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
end $function$;

CREATE OR REPLACE FUNCTION public.spiel_siedlung_waehlen(p_ort uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare sp uuid := auth.uid();
begin
  if sp is null then raise exception 'Nicht eingeloggt'; end if;
  perform public._spieler_sperren(sp);  -- vor dem Schreiben, sonst blockieren sich gleichzeitige Anfragen
  if not (p_ort = any(public._siedlungen(sp))) then raise exception 'Diese Siedlung gibt es nicht.'; end if;
  insert into public.spieler_wahl (user_id, ort) values (sp, p_ort) on conflict (user_id) do update set ort = excluded.ort;
  perform public._alle_aktualisieren(sp);
  return public._stand(p_ort);
end $function$;

insert into public.regeln (bereich, name, modul, wert, beschreibung) values
  ('kontinent', 'routen_max', 'logistik', '20', 'feste Routen je Siedlung (Schutz vor Überlast, keine Spielregel)')
  on conflict (bereich, name) do update
  set modul = excluded.modul, wert = excluded.wert, beschreibung = excluded.beschreibung;

insert into public.regeln (bereich, name, modul, wert, beschreibung) values
  ('spiel', 'rechenzeit_max', 'kern', '3', 'Sekunden Rechenzeit je Anfrage, danach wird der Zwischenstand gespeichert (Supabase bricht nach 8 ab)')
  on conflict (bereich, name) do update
  set modul = excluded.modul, wert = excluded.wert, beschreibung = excluded.beschreibung;
