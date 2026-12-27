-- Modul netz: Funktionen und ihre Rechte.
-- Aktueller Stand. Bei Änderungen diese Datei anpassen UND eine Migration anlegen;
-- die Prüfung module_pruefen.sh stellt sicher, dass beides dasselbe ergibt.

CREATE FUNCTION public._kontext_netz(p_ort uuid, p_kontext jsonb) RETURNS jsonb
    LANGUAGE sql STABLE
    SET search_path TO ''
    AS $$
  -- Stromnetz und Wege der Siedlung (braucht _mod_netz und die Umwelt)
  select public._netz(p_ort)
$$;

CREATE FUNCTION public._mod_netz(p_ort uuid, p_kontext jsonb) RETURNS TABLE(gebaeude_id bigint, wert text, rohstoff text, faktor double precision)
    LANGUAGE sql STABLE
    SET search_path TO ''
    AS $$
  -- Ohne Strom steht ein Gebäude still (außer der Arche); ein verbundener Weg daneben steigert Produktion und Forschung
  with n as (select p_kontext->'netz' as j)
  select g.id, 'alle', null::text, 0::float8 from n, public.gebaeude g
    where g.user_id = p_ort and g.stufe >= 1 and (n.j->>'aktiv')::boolean and g.typ <> 'arche'
      and not (n.j->'strom') ? (g.q || ',' || g.r)
  union all
  select g.id, w.wert, null, 1 + (n.j->'bonus'->>(g.q || ',' || g.r))::float8
    from n, public.gebaeude g, (values ('erzeugt'), ('forschung')) w(wert)
    where g.user_id = p_ort and g.stufe >= 1 and n.j->'bonus' ? (g.q || ',' || g.r)
$$;

CREATE FUNCTION public._netz(p_user uuid) RETURNS jsonb
    LANGUAGE plpgsql STABLE
    SET search_path TO ''
    AS $$
declare
  aq int; ar int; ast int;
  stufen_t jsonb := public._netz_regel('trasse'); stufen_w jsonb := public._netz_regel('weg');
  strom text[]; vt text[] := '{}'; vw text[] := '{}'; neu boolean; n record; k text; b float8;
  bonus jsonb := '{}'; lager text[];
  -- Quellen: Arche und angeschlossene Umspannwerke, je mit Reichweite für Trassen
  qq int[]; qr int[]; qw int[]; uw text[] := '{}';
  rw int := (public._netz_regel('quelle_reichweite'))::text::int;
  plus int := (public._netz_regel('umspannwerk_plus_stufe'))::text::int;
  nah int := (public._netz_regel('arche_reichweite'))::text::int;
begin
  select g.q, g.r, g.stufe into aq, ar, ast from public.gebaeude g where g.user_id = p_user and g.typ = 'arche' limit 1;
  aq := coalesce(aq, 0); ar := coalesce(ar, 0);
  -- Strom: Umkreis der Arche, dann jede Trasse auf versorgtem Gebiet mit ihrer Reichweite, sofern sie nicht weiter als
  -- quelle_reichweite von der Arche oder einem angeschlossenen Umspannwerk entfernt ist
  strom := public._umkreis(aq, ar, nah);
  qq := array[aq]; qr := array[ar]; qw := array[rw];
  loop
    neu := false;
    for n in select g.q, g.r, g.stufe from public.gebaeude g where g.user_id = p_user and g.typ = 'umspannwerk' and g.stufe >= 1
             order by g.q, g.r loop
      k := n.q || ',' || n.r;
      if k = any(strom) and not k = any(uw) then
        uw := uw || k; neu := true;
        strom := strom || public._umkreis(n.q, n.r, nah);
        qq := qq || n.q; qr := qr || n.r; qw := qw || (rw + plus * (n.stufe - 1));
      end if;
    end loop;
    for n in select x.q, x.r, x.trasse from public.netz x where x.user_id = p_user and x.trasse > 0 order by x.q, x.r loop
      k := n.q || ',' || n.r;
      if k = any(strom) and not k = any(vt)
         and exists (select 1 from generate_subscripts(qq, 1) i where public._feld_abstand(n.q - qq[i], n.r - qr[i]) <= qw[i]) then
        vt := vt || k;
        strom := strom || public._umkreis(n.q, n.r, (stufen_t->(n.trasse - 1)->>'reichweite')::int);
        neu := true;
      end if;
    end loop;
    exit when not neu;
  end loop;
  -- Lager mit Strom: dort dürfen Wege auch anfangen (Wunsch von Lutz)
  lager := array(select g.q || ',' || g.r from public.gebaeude g where g.user_id = p_user and g.typ = 'lager' and g.stufe >= 1
                 and (coalesce(ast, 0) < (public._netz_regel('strom_ab_arche_stufe'))::text::int or (g.q || ',' || g.r) = any(strom)));
  -- Wege: verbunden, wenn sie an die Arche, an ein Lager oder an einen verbundenen Weg grenzen
  loop
    neu := false;
    for n in select x.q, x.r from public.netz x where x.user_id = p_user and x.weg > 0 order by x.q, x.r loop
      k := n.q || ',' || n.r;
      if not k = any(vw) and (public._feld_abstand(n.q - aq, n.r - ar) = 1
          or exists (select 1 from unnest(public._umkreis(n.q, n.r, 1)) u where u = any(vw) or u = any(lager))) then
        vw := vw || k; neu := true;
      end if;
    end loop;
    exit when not neu;
  end loop;
  -- Bonus für die Nachbarn verbundener Wege (der beste zählt)
  for n in select x.q, x.r, x.weg from public.netz x where x.user_id = p_user and x.weg > 0 and (x.q || ',' || x.r) = any(vw) loop
    b := (stufen_w->(n.weg - 1)->>'bonus')::float8;
    foreach k in array public._umkreis(n.q, n.r, 1) loop
      if coalesce((bonus->>k)::float8, 0) < b then bonus := bonus || jsonb_build_object(k, b); end if;
    end loop;
  end loop;
  return jsonb_build_object(
    'aktiv', coalesce(ast, 0) >= (public._netz_regel('strom_ab_arche_stufe'))::text::int,
    'strom', to_jsonb(array(select distinct s from unnest(strom) s order by s)),
    'trassen_verbunden', to_jsonb(vt), 'wege_verbunden', to_jsonb(vw), 'bonus', bonus, 'umspannwerke', to_jsonb(uw),
    'felder', coalesce((select jsonb_agg(jsonb_build_object('q', x.q, 'r', x.r, 'trasse', x.trasse, 'weg', x.weg) order by x.q, x.r)
                        from public.netz x where x.user_id = p_user), '[]'));
end $$;

CREATE FUNCTION public._netz_kosten(p_art text, p_von integer, p_bis integer) RETURNS jsonb
    LANGUAGE sql STABLE
    SET search_path TO ''
    AS $$
  select coalesce(jsonb_object_agg(key, menge), '{}') from (
    select key, sum(value::numeric) as menge
    from jsonb_array_elements(public._netz_regel(p_art)) with ordinality e(s, i), jsonb_each_text(s->'kosten')
    where i > p_von and i <= p_bis group by key) k
$$;

CREATE FUNCTION public._netz_regel(p_name text) RETURNS jsonb
    LANGUAGE sql STABLE
    SET search_path TO ''
    AS $$
  select wert from public.regeln where bereich = 'netz' and name = p_name
$$;

CREATE FUNCTION public._netz_stand(p_user uuid) RETURNS jsonb
    LANGUAGE sql STABLE
    SET search_path TO ''
    AS $$
  select (public._basis(p_user)->'kontext'->'netz') || jsonb_build_object(
    'trasse', (select jsonb_agg(s || jsonb_build_object('frei', s->>'forschung' is null or public._forschung_stufe(p_user, s->>'forschung') >= 1,
                 'forschung_name', (select f.name from public.forschung_typen f where f.id = s->>'forschung')) order by i)
               from jsonb_array_elements(public._netz_regel('trasse')) with ordinality e(s, i)),
    'weg', (select jsonb_agg(s || jsonb_build_object('frei', s->>'forschung' is null or public._forschung_stufe(p_user, s->>'forschung') >= 1,
                 'forschung_name', (select f.name from public.forschung_typen f where f.id = s->>'forschung')) order by i)
               from jsonb_array_elements(public._netz_regel('weg')) with ordinality e(s, i)),
    'ab_arche_stufe', public._netz_regel('strom_ab_arche_stufe'),
    'quelle_reichweite', public._netz_regel('quelle_reichweite'), 'umspannwerk_plus_stufe', public._netz_regel('umspannwerk_plus_stufe'),
    'felder_max', public._netz_regel('felder_max'),
    'erstattung', public._regel('abriss_erstattung'))
$$;

CREATE FUNCTION public._stand_netz(p_user uuid) RETURNS jsonb
    LANGUAGE sql STABLE
    SET search_path TO ''
    AS $$
  -- Anzeige: Stromtrassen und Wege
  select jsonb_build_object(
    'netz', public._netz_stand(p_user))
  from public.spielstaende s where s.user_id = p_user
$$;

CREATE FUNCTION public.spiel_netz_abreissen(p_art text, p_q integer, p_r integer) RETURNS jsonb
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO ''
    AS $$
declare u uuid := public._ort(); alt int;
begin
  perform public._aktualisieren(u);
  if p_art not in ('trasse', 'weg') then raise exception 'Unbekannte Art'; end if;
  alt := coalesce((select case when p_art = 'trasse' then x.trasse else x.weg end from public.netz x
                   where x.user_id = u and x.q = p_q and x.r = p_r), 0);
  if alt = 0 then raise exception 'Hier liegt nichts zum Abreißen.'; end if;
  update public.netz set trasse = case when p_art = 'trasse' then 0 else trasse end,
                         weg = case when p_art = 'weg' then 0 else weg end
    where user_id = u and q = p_q and r = p_r;
  delete from public.netz where user_id = u and q = p_q and r = p_r and trasse = 0 and weg = 0;
  perform public._gutschreiben(u, (select jsonb_object_agg(key, round(value::numeric * (public._regel('abriss_erstattung'))::text::numeric))
                                   from jsonb_each_text(public._netz_kosten(p_art, 0, alt))));
  perform public._aktualisieren(u);
  return public._stand(u);
end $$;

CREATE FUNCTION public.spiel_netz_bauen(p_art text, p_stufe integer, p_felder jsonb) RETURNS jsonb
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO ''
    AS $$
declare u uuid := public._ort(); st record; f record; stufen jsonb; kosten jsonb := '{}'; alt int; n int := 0; fo text;
begin
  perform public._aktualisieren(u);
  select * into st from public.spielstaende where user_id = u;
  if p_art not in ('trasse', 'weg') then raise exception 'Unbekannte Art'; end if;
  stufen := public._netz_regel(p_art);
  if p_stufe is null or p_stufe < 1 or p_stufe > jsonb_array_length(stufen) then raise exception 'Unbekannte Stufe'; end if;
  fo := stufen->(p_stufe - 1)->>'forschung';
  if fo is not null and public._forschung_stufe(u, fo) < 1 then
    raise exception 'Dafür fehlt die Forschung %.', (select name from public.forschung_typen where id = fo);
  end if;
  if jsonb_typeof(p_felder) <> 'array' or jsonb_array_length(p_felder) = 0 then raise exception 'Keine Kachel gewählt'; end if;
  if jsonb_array_length(p_felder) > (public._netz_regel('felder_max'))::text::int then raise exception 'Zu viele Kacheln auf einmal'; end if;
  for f in select distinct (e->>'q')::int as q, (e->>'r')::int as r from jsonb_array_elements(p_felder) e loop
    if public._feld_abstand(f.q, f.r) > st.ringe then raise exception 'Diese Kachel ist noch nicht bebaubar'; end if;
    if p_art = 'weg' and exists (select 1 from public.gebaeude g where g.user_id = u and g.q = f.q and g.r = f.r) then
      raise exception 'Auf Kachel %,% steht ein Gebäude. Ein Weg braucht eine freie Kachel.', f.q, f.r;
    end if;
    alt := coalesce((select case when p_art = 'trasse' then x.trasse else x.weg end from public.netz x
                     where x.user_id = u and x.q = f.q and x.r = f.r), 0);
    if alt < p_stufe then
      n := n + 1;
      kosten := (select coalesce(jsonb_object_agg(key, menge), '{}') from (select key, sum(value::numeric) as menge
                 from (select * from jsonb_each_text(kosten) union all select * from jsonb_each_text(public._netz_kosten(p_art, alt, p_stufe))) a
                 group by key) b);
      insert into public.netz (user_id, q, r, trasse, weg)
        values (u, f.q, f.r, case when p_art = 'trasse' then p_stufe else 0 end, case when p_art = 'weg' then p_stufe else 0 end)
        on conflict (user_id, q, r) do update
        set trasse = case when p_art = 'trasse' then p_stufe else public.netz.trasse end,
            weg = case when p_art = 'weg' then p_stufe else public.netz.weg end;
    end if;
  end loop;
  if n = 0 then raise exception 'Hier liegt schon alles.'; end if;
  perform public._bezahlen(u, kosten);
  perform public._aktualisieren(u);
  return public._stand(u);
end $$;

REVOKE ALL ON FUNCTION public._kontext_netz(p_ort uuid, p_kontext jsonb) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._mod_netz(p_ort uuid, p_kontext jsonb) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._netz(p_user uuid) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._netz_kosten(p_art text, p_von integer, p_bis integer) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._netz_regel(p_name text) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._netz_stand(p_user uuid) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._stand_netz(p_user uuid) FROM PUBLIC;

GRANT ALL ON FUNCTION public.spiel_netz_abreissen(p_art text, p_q integer, p_r integer) TO authenticated;

GRANT ALL ON FUNCTION public.spiel_netz_bauen(p_art text, p_stufe integer, p_felder jsonb) TO authenticated;
