-- Modul welt: Funktionen und ihre Rechte.
-- Aktueller Stand. Bei Änderungen diese Datei anpassen UND eine Migration anlegen;
-- die Prüfung module_pruefen.sh stellt sicher, dass beides dasselbe ergibt.

CREATE FUNCTION public._gehalt(p_user uuid, p_q integer, p_r integer, p_roh text) RETURNS double precision
    LANGUAGE plpgsql STABLE
    SET search_path TO ''
    AS $$
declare h int; st jsonb; summe int := 0; ort_seed text;
begin
  if exists (select 1 from public.vorkommen v
             where v.user_id = p_user and v.q = p_q and v.r = p_r and v.rohstoff = p_roh) then
    return (public._regel('vorkommen_bonus'))::text::float8;
  end if;
  select seed into strict ort_seed from public.orte where user_id = p_user;
  h := (abs((('x' || substr(md5(ort_seed || ':' || p_q || ':' || p_r || ':' || p_roh), 1, 8))::bit(32)::bigint)) % 90)::int;
  for st in select * from jsonb_array_elements(public._regel('gehalt_stufen')) loop
    if st ? 'anteil' then
      summe := summe + (st->>'anteil')::int;
      if h < summe then return (st->>'faktor')::float8; end if;
    end if;
  end loop;
  return 1;
end $$;

CREATE FUNCTION public._kacheln_bei(p_ringe integer) RETURNS integer
    LANGUAGE sql IMMUTABLE
    SET search_path TO ''
    AS $$ select 1 + 3 * p_ringe * (p_ringe + 1) $$;

CREATE FUNCTION public._mod_welt(p_ort uuid, p_kontext jsonb) RETURNS TABLE(gebaeude_id bigint, wert text, rohstoff text, faktor double precision)
    LANGUAGE sql STABLE
    SET search_path TO ''
    AS $$
  -- Rohstoffgehalt der Kachel (kaum, wenig, normal, reich) für Gebäude, die kein Vorkommen brauchen
  select g.id, 'erzeugt', roh, public._gehalt(p_ort, g.q, g.r, roh)
  from public.gebaeude g
  join public.gebaeude_typen t on t.id = g.typ
  cross join jsonb_array_elements_text(public._regel('gehalt_rohstoffe')) roh
  where g.user_id = p_ort and g.stufe >= 1 and t.braucht_vorkommen is null
    and public._werte(g.typ, g.stufe)->'erzeugt' ? roh
$$;

CREATE FUNCTION public._seed_ableiten(p_seed text, p_ebene text, p_x integer, p_y integer DEFAULT 0) RETURNS text
    LANGUAGE sql IMMUTABLE
    SET search_path TO ''
    AS $$
  select md5(p_seed || ':ebene:' || p_ebene || ':' || p_x || ':' || p_y)
$$;

CREATE FUNCTION public._stand_welt(p_user uuid) RETURNS jsonb
    LANGUAGE sql STABLE
    SET search_path TO ''
    AS $$
  -- Anzeige: Vorkommen und Rohstoffgehalt der Kacheln
  select jsonb_build_object(
    'vorkommen_bonus', public._regel('vorkommen_bonus'),
    'gehalt_rohstoffe', public._regel('gehalt_rohstoffe'),
    'gehalt_stufen', public._regel('gehalt_stufen'),
    -- Gehalt nur für bekannte Kacheln; unerkundete zeigen nur den Rohstoff, den eine Mine dort abbaut,
    'gehalt', (
    select jsonb_agg(jsonb_build_object('q', a.q, 'r', b.r, 'voll', k.voll, 'g', coalesce((
      select jsonb_object_agg(roh, public._gehalt(p_user, a.q, b.r, roh))
      from jsonb_array_elements_text(public._regel('gehalt_rohstoffe')) as roh
      where k.voll or exists (select 1 from public.gebaeude g join public.gebaeude_typen t on t.id = g.typ
                              where g.user_id = p_user and g.q = a.q and g.r = b.r and t.erzeugt ? roh
                                and t.braucht_vorkommen is null)), '{}')))
    from generate_series(-s.ringe, s.ringe) as a(q), generate_series(-s.ringe, s.ringe) as b(r)
    cross join lateral (select public._kachel_bekannt(p_user, a.q, b.r) as voll) k
    where (abs(a.q) + abs(b.r) + abs(a.q + b.r)) / 2 between 1 and s.ringe),
    'vorkommen', coalesce((
    select jsonb_agg(jsonb_build_object('q', v.q, 'r', v.r, 'rohstoff', v.rohstoff))
    from public.vorkommen v where v.user_id = p_user
      and (public._kachel_bekannt(p_user, v.q, v.r) or exists (select 1 from public.gebaeude g
           join public.gebaeude_typen t on t.id = g.typ
           where g.user_id = p_user and g.q = v.q and g.r = v.r and t.braucht_vorkommen = v.rohstoff))), '[]'))
  from public.spielstaende s where s.user_id = p_user
$$;

CREATE FUNCTION public._vorkommen_verteilen(p_user uuid, p_von integer, p_bis integer, p_je integer) RETURNS void
    LANGUAGE plpgsql
    SET search_path TO ''
    AS $$
declare roh text; anzahl int; ort_seed text;
begin
  insert into public.orte (user_id) values (p_user) on conflict (user_id) do nothing;
  select seed into ort_seed from public.orte where user_id = p_user;
  for roh in select jsonb_array_elements_text(public._regel('vorkommen_rohstoffe')) loop
    anzahl := case when public._regel('vorkommen_selten') ? roh then greatest(1, p_je / 2) else p_je end;
    insert into public.vorkommen (user_id, q, r, rohstoff)
      select p_user, a.q, b.r, roh
      from generate_series(-p_bis, p_bis) as a(q), generate_series(-p_bis, p_bis) as b(r)
      where (abs(a.q) + abs(b.r) + abs(a.q + b.r)) / 2 between greatest(p_von, 1) and p_bis
        and not exists (select 1 from public.vorkommen v where v.user_id = p_user and v.q = a.q and v.r = b.r)
      order by public._zufall(ort_seed, 'vorkommen:' || roh, a.q, b.r), a.q, b.r
      limit anzahl;
  end loop;
end $$;

CREATE FUNCTION public._zufall(p_seed text, p_zweck text, p_q integer, p_r integer) RETURNS double precision
    LANGUAGE sql IMMUTABLE
    SET search_path TO ''
    AS $$
  select ('x' || substr(md5(p_seed || ':' || p_zweck || ':' || p_q || ':' || p_r), 1, 13))::bit(52)::bigint
         / 4503599627370496::float8   -- 2^52
$$;

REVOKE ALL ON FUNCTION public._gehalt(p_user uuid, p_q integer, p_r integer, p_roh text) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._kacheln_bei(p_ringe integer) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._mod_welt(p_ort uuid, p_kontext jsonb) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._seed_ableiten(p_seed text, p_ebene text, p_x integer, p_y integer) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._stand_welt(p_user uuid) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._vorkommen_verteilen(p_user uuid, p_von integer, p_bis integer, p_je integer) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._zufall(p_seed text, p_zweck text, p_q integer, p_r integer) FROM PUBLIC;
