-- Modul gebaeude: Funktionen und ihre Rechte.
-- Aktueller Stand. Bei Änderungen diese Datei anpassen UND eine Migration anlegen;
-- die Prüfung module_pruefen.sh stellt sicher, dass beides dasselbe ergibt.

CREATE FUNCTION public._auftraege_abschliessen(p_user uuid, p_zeit double precision) RETURNS void
    LANGUAGE plpgsql
    SET search_path TO ''
    AS $$
declare a record; alt int; neu int;
begin
  for a in select b.*, g.typ from public.bauauftraege b join public.gebaeude g on g.id = b.gebaeude_id
           where b.user_id = p_user and b.bau_ende is not null and b.bau_ende <= p_zeit + 1e-9
           order by b.bau_ende, b.id loop
    update public.gebaeude set stufe = a.ziel_stufe where id = a.gebaeude_id;
    if a.typ = 'arche' then
      select ringe into alt from public.spielstaende where user_id = p_user;
      neu := a.ziel_stufe + 2 + public._k1_ringe(p_user);
      if neu > alt then
        update public.spielstaende set ringe = neu where user_id = p_user;
        perform public._vorkommen_verteilen(p_user, alt + 1, neu,
          (public._regel('vorkommen_pro_ring'))::text::int * (neu - alt));
      end if;
    end if;
    delete from public.bauauftraege where id = a.id;
  end loop;
  perform public._auftraege_starten(p_user, p_zeit);
end $$;

CREATE FUNCTION public._auftraege_starten(p_user uuid, p_zeit double precision) RETURNS void
    LANGUAGE plpgsql
    SET search_path TO ''
    AS $$
declare a record; aktiv int;
begin
  for a in select * from public.bauauftraege where user_id = p_user and bau_ende is null order by id loop
    select count(*) into aktiv from public.bauauftraege where user_id = p_user and bau_ende is not null;
    exit when aktiv >= (public._regel('auftraege_gleichzeitig'))::text::int;
    if not exists (select 1 from public.bauauftraege b
                   where b.gebaeude_id = a.gebaeude_id and b.bau_ende is not null) then
      update public.bauauftraege set bau_start = p_zeit, bau_ende = p_zeit + public._bauzeit(a.ziel_stufe)
        where id = a.id;
    end if;
  end loop;
end $$;

CREATE FUNCTION public._ereignis_gebaeude(p_user uuid, p_zeit double precision, p_bilanz jsonb) RETURNS double precision
    LANGUAGE sql STABLE
    SET search_path TO ''
    AS $$
  -- Gebäude: nächster fertiger Bauauftrag
  select min(bau_ende) from public.bauauftraege where user_id = p_user and bau_ende is not null
$$;

CREATE FUNCTION public._freigeschaltet(p_user uuid, p_typ text) RETURNS boolean
    LANGUAGE sql STABLE
    SET search_path TO ''
    AS $$
  select (t.freischaltung is null or exists (
      select 1 from public.gebaeude g
      where g.user_id = p_user and g.typ = t.freischaltung->>'typ' and g.stufe >= (t.freischaltung->>'stufe')::int))
    and (t.forschung is null or public._forschung_stufe(p_user, t.forschung) >= 1)
  from public.gebaeude_typen t where t.id = p_typ
$$;

CREATE FUNCTION public._naechste_stufe(p_gebaeude bigint) RETURNS integer
    LANGUAGE sql STABLE
    SET search_path TO ''
    AS $$
  select greatest(g.stufe, coalesce(max(b.ziel_stufe), 0)) + 1
  from public.gebaeude g left join public.bauauftraege b on b.gebaeude_id = g.id
  where g.id = p_gebaeude group by g.stufe
$$;

CREATE FUNCTION public._platz_in_bauliste(p_user uuid) RETURNS void
    LANGUAGE plpgsql
    SET search_path TO ''
    AS $$
begin
  if (select count(*) from public.bauauftraege where user_id = p_user)
     >= (public._regel('auftraege_gleichzeitig'))::text::int + (public._regel('auftraege_warteplaetze'))::text::int then
    raise exception 'Die Bauliste ist voll (2 laufende und 5 wartende Aufträge).';
  end if;
end $$;

CREATE FUNCTION public._ring_pruefen(p_ort uuid, p_neue_ringe integer) RETURNS void
    LANGUAGE plpgsql STABLE
    SET search_path TO ''
    AS $$
declare alt int := public._ringe_geplant(p_ort); frei int;
begin
  if p_neue_ringe <= alt then return; end if;
  frei := (public._kontinent_regel('kacheln_max'))::text::int - public._kacheln_genutzt(public._spieler(p_ort));
  if public._kacheln_bei(p_neue_ringe) - public._kacheln_bei(alt) > frei then
    raise exception 'Der Kachelvorrat des Kontinents reicht nicht (noch % Kacheln frei, % nötig).',
      frei, public._kacheln_bei(p_neue_ringe) - public._kacheln_bei(alt);
  end if;
  if p_neue_ringe > (public._kontinent_regel('ringe_max'))::text::int then
    raise exception 'Eine Siedlung hat höchstens % Ringe.', public._kontinent_regel('ringe_max');
  end if;
end $$;

CREATE FUNCTION public._ringe_geplant(p_ort uuid) RETURNS integer
    LANGUAGE sql STABLE
    SET search_path TO ''
    AS $$
  select greatest(
    (select ringe from public.spielstaende where user_id = p_ort),
    coalesce((select max(b.ziel_stufe) from public.bauauftraege b join public.gebaeude g on g.id = b.gebaeude_id
              where b.user_id = p_ort and g.typ = 'arche'), 0) + 2 + public._k1_ringe(p_ort))
$$;

CREATE FUNCTION public.spiel_abbrechen(p_auftrag bigint) RETURNS jsonb
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO ''
    AS $$
declare u uuid := public._ort(); st record; a record;
begin
  perform public._aktualisieren(u);
  select * into st from public.spielstaende where user_id = u;
  select * into a from public.bauauftraege where id = p_auftrag and user_id = u;
  if not found then raise exception 'Auftrag nicht gefunden'; end if;
  if exists (select 1 from public.bauauftraege where gebaeude_id = a.gebaeude_id and ziel_stufe > a.ziel_stufe) then
    raise exception 'Bitte zuerst den späteren Ausbau dieses Gebäudes abbrechen.';
  end if;
  perform public._gutschreiben(u, a.kosten);
  delete from public.bauauftraege where id = a.id;
  delete from public.gebaeude where id = a.gebaeude_id and stufe = 0
    and not exists (select 1 from public.bauauftraege where gebaeude_id = a.gebaeude_id);
  perform public._auftraege_starten(u, st.spielzeit);
  return public._stand(u);
end $$;

CREATE FUNCTION public.spiel_abreissen(p_gebaeude bigint) RETURNS jsonb
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO ''
    AS $$
declare u uuid := public._ort(); g record;
begin
  perform public._aktualisieren(u);
  select * into g from public.gebaeude where id = p_gebaeude and user_id = u;
  if not found then raise exception 'Gebäude nicht gefunden'; end if;
  if g.typ = 'arche' then raise exception 'Die Arche kann man nicht abreißen.'; end if;
  if exists (select 1 from public.bauauftraege where gebaeude_id = g.id) then
    raise exception 'Bitte zuerst die Bauaufträge für dieses Gebäude abbrechen.';
  end if;
  perform public._gutschreiben(u, (
    select jsonb_object_agg(key, round(value::numeric * (public._regel('abriss_erstattung'))::text::numeric))
    from jsonb_each_text(public._kosten(g.typ, g.stufe))));
  delete from public.gebaeude where id = g.id;
  return public._stand(u);
end $$;

CREATE FUNCTION public.spiel_ausbauen(p_gebaeude bigint) RETURNS jsonb
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO ''
    AS $$
declare u uuid := public._ort(); st record; g record; n int; k jsonb;
begin
  perform public._aktualisieren(u);
  select * into st from public.spielstaende where user_id = u;
  select g2.*, t.hoechststufe into g from public.gebaeude g2 join public.gebaeude_typen t on t.id = g2.typ
    where g2.id = p_gebaeude and g2.user_id = u;
  if not found then raise exception 'Gebäude nicht gefunden'; end if;
  n := public._naechste_stufe(p_gebaeude);
  if n > g.hoechststufe then raise exception 'Höchststufe erreicht'; end if;
  if g.typ = 'arche' then perform public._ring_pruefen(u, n + 2 + public._k1_ringe(u)); end if;
  perform public._platz_in_bauliste(u);
  k := public._kosten(g.typ, n);
  perform public._bezahlen(u, k);
  insert into public.bauauftraege (user_id, gebaeude_id, ziel_stufe, kosten) values (u, p_gebaeude, n, k);
  perform public._auftraege_starten(u, st.spielzeit);
  return public._stand(u);
end $$;

CREATE FUNCTION public.spiel_bauen(p_typ text, p_q integer, p_r integer) RETURNS jsonb
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO ''
    AS $$
declare u uuid := public._ort(); st record; gid bigint; k jsonb;
begin
  perform public._aktualisieren(u);
  select * into st from public.spielstaende where user_id = u;
  if not exists (select 1 from public.gebaeude_typen where id = p_typ and baubar) then
    raise exception 'Unbekanntes Gebäude';
  end if;
  if exists (select 1 from public.gebaeude_typen t where t.id = p_typ and t.einmalig)
     and exists (select 1 from public.gebaeude where user_id = any(public._siedlungen(public._spieler(u))) and typ = p_typ) then
    raise exception 'Dieses Gebäude gibt es nur einmal. Baue es lieber aus.';
  end if;
  if not public._freigeschaltet(u, p_typ) then
    raise exception 'Dieses Gebäude ist noch nicht freigeschaltet.';
  end if;
  if exists (select 1 from public.gebaeude_typen t where t.id = p_typ and t.braucht_vorkommen is not null)
     and not public._kachel_bekannt(u, p_q, p_r) then
    raise exception 'Diese Kachel ist noch nicht erkundet.';
  end if;
  if exists (select 1 from public.gebaeude_typen t where t.id = p_typ and t.braucht_vorkommen is not null
             and not exists (select 1 from public.vorkommen v where v.user_id = u and v.q = p_q and v.r = p_r
                             and v.rohstoff = t.braucht_vorkommen)) then
    raise exception 'Dieses Gebäude geht nur auf einem passenden Vorkommen-Feld.';
  end if;
  if (abs(p_q) + abs(p_r) + abs(p_q + p_r)) / 2 > st.ringe then
    raise exception 'Diese Kachel ist noch nicht bebaubar';
  end if;
  if exists (select 1 from public.gebaeude where user_id = u and q = p_q and r = p_r) then
    raise exception 'Kachel ist schon belegt';
  end if;
  if exists (select 1 from public.netz x where x.user_id = u and x.q = p_q and x.r = p_r and x.weg > 0) then
    raise exception 'Hier liegt ein Weg. Reiß ihn zuerst ab.';
  end if;
  perform public._platz_in_bauliste(u);
  k := public._kosten(p_typ, 1);
  perform public._bezahlen(u, k);
  insert into public.gebaeude (user_id, typ, q, r, stufe) values (u, p_typ, p_q, p_r, 0) returning id into gid;
  insert into public.bauauftraege (user_id, gebaeude_id, ziel_stufe, kosten) values (u, gid, 1, k);
  perform public._auftraege_starten(u, st.spielzeit);
  return public._stand(u);
end $$;

CREATE FUNCTION public.spiel_leistung(p_gebaeude bigint, p_leistung integer) RETURNS jsonb
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO ''
    AS $$
declare u uuid := public._ort(); st record;
begin
  perform public._aktualisieren(u);
  if not (public._regel('leistung_stufen') @> to_jsonb(p_leistung)) then raise exception 'Leistung muss 0, 25, 50, 75 oder 100 sein'; end if;
  update public.gebaeude set leistung = p_leistung where id = p_gebaeude and user_id = u;
  select * into st from public.spielstaende where user_id = u;
  perform public._forschung_starten(u, st.spielzeit);
  perform public._erkundung_starten(u, st.spielzeit);
  return public._stand(u);
end $$;

CREATE FUNCTION public.spiel_prioritaet(p_gebaeude bigint, p_prioritaet integer) RETURNS jsonb
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO ''
    AS $$
declare u uuid := public._ort();
begin
  perform public._aktualisieren(u);
  if p_prioritaet not between 1 and 3 then raise exception 'Priorität muss 1, 2 oder 3 sein'; end if;
  update public.gebaeude set prioritaet = p_prioritaet where id = p_gebaeude and user_id = u;
  return public._stand(u);
end $$;

CREATE FUNCTION public.spiel_umziehen(p_gebaeude bigint, p_q integer, p_r integer) RETURNS jsonb
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO ''
    AS $$
declare u uuid := public._ort(); st record; g record;
begin
  perform public._aktualisieren(u);
  select * into st from public.spielstaende where user_id = u;
  select g2.*, t.braucht_vorkommen into g from public.gebaeude g2 join public.gebaeude_typen t on t.id = g2.typ
    where g2.id = p_gebaeude and g2.user_id = u;
  if not found then raise exception 'Gebäude nicht gefunden'; end if;
  if g.typ = 'arche' then raise exception 'Die Arche kann nicht umziehen.'; end if;
  if g.stufe < 1 then raise exception 'Das Gebäude ist noch nicht fertig.'; end if;
  if exists (select 1 from public.bauauftraege where gebaeude_id = g.id) then
    raise exception 'Bitte zuerst die Bauaufträge für dieses Gebäude abbrechen.';
  end if;
  if (abs(p_q) + abs(p_r) + abs(p_q + p_r)) / 2 > st.ringe then
    raise exception 'Diese Kachel ist noch nicht bebaubar';
  end if;
  if exists (select 1 from public.gebaeude where user_id = u and q = p_q and r = p_r) then
    raise exception 'Kachel ist schon belegt';
  end if;
  if exists (select 1 from public.netz x where x.user_id = u and x.q = p_q and x.r = p_r and x.weg > 0) then
    raise exception 'Hier liegt ein Weg. Reiß ihn zuerst ab.';
  end if;
  if g.braucht_vorkommen is not null and not exists (
       select 1 from public.vorkommen v where v.user_id = u and v.q = p_q and v.r = p_r and v.rohstoff = g.braucht_vorkommen) then
    raise exception 'Dieses Gebäude geht nur auf ein %-Feld.', g.braucht_vorkommen;
  end if;
  perform public._bezahlen(u, (
    select jsonb_object_agg(key, round(value::numeric * (public._regel('umzug_kosten'))::text::numeric))
    from jsonb_each_text(public._kosten(g.typ, g.stufe))));
  update public.gebaeude set q = p_q, r = p_r where id = g.id;
  return public._stand(u);
end $$;

REVOKE ALL ON FUNCTION public._auftraege_abschliessen(p_user uuid, p_zeit double precision) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._auftraege_starten(p_user uuid, p_zeit double precision) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._ereignis_gebaeude(p_user uuid, p_zeit double precision, p_bilanz jsonb) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._freigeschaltet(p_user uuid, p_typ text) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._naechste_stufe(p_gebaeude bigint) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._platz_in_bauliste(p_user uuid) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._ring_pruefen(p_ort uuid, p_neue_ringe integer) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._ringe_geplant(p_ort uuid) FROM PUBLIC;

REVOKE ALL ON FUNCTION public.spiel_abbrechen(p_auftrag bigint) FROM PUBLIC;
GRANT ALL ON FUNCTION public.spiel_abbrechen(p_auftrag bigint) TO authenticated;

REVOKE ALL ON FUNCTION public.spiel_abreissen(p_gebaeude bigint) FROM PUBLIC;
GRANT ALL ON FUNCTION public.spiel_abreissen(p_gebaeude bigint) TO authenticated;

REVOKE ALL ON FUNCTION public.spiel_ausbauen(p_gebaeude bigint) FROM PUBLIC;
GRANT ALL ON FUNCTION public.spiel_ausbauen(p_gebaeude bigint) TO authenticated;

REVOKE ALL ON FUNCTION public.spiel_bauen(p_typ text, p_q integer, p_r integer) FROM PUBLIC;
GRANT ALL ON FUNCTION public.spiel_bauen(p_typ text, p_q integer, p_r integer) TO authenticated;

GRANT ALL ON FUNCTION public.spiel_leistung(p_gebaeude bigint, p_leistung integer) TO authenticated;

REVOKE ALL ON FUNCTION public.spiel_prioritaet(p_gebaeude bigint, p_prioritaet integer) FROM PUBLIC;
GRANT ALL ON FUNCTION public.spiel_prioritaet(p_gebaeude bigint, p_prioritaet integer) TO authenticated;

REVOKE ALL ON FUNCTION public.spiel_umziehen(p_gebaeude bigint, p_q integer, p_r integer) FROM PUBLIC;
GRANT ALL ON FUNCTION public.spiel_umziehen(p_gebaeude bigint, p_q integer, p_r integer) TO authenticated;
