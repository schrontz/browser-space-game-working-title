-- Anzeige-Funktionen aufräumen (#48, Schritt 7): Kommentare und Einrückung in _stand_siedlungen und _stand_welt.
-- Am Ergebnis ändert sich nichts.
-- Erzeugt mit werkzeuge/migration_erzeugen.py aus den Modul-Dateien.

CREATE OR REPLACE FUNCTION public._stand_siedlungen(p_user uuid)
 RETURNS jsonb
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
  -- Anzeige: Siedlungen des Spielers, Schwerpunkt und gemeinsamer Kachelvorrat
  select jsonb_build_object(
    'siedlung', p_user,
    'siedlungen', (select jsonb_agg(jsonb_build_object('id', o, 'x', (public._ort_lage(o))[1], 'y', (public._ort_lage(o))[2],
      'name', coalesce((select name from public.siedlungen where id = o), 'Hauptsiedlung'),
      'ringe', (select ringe from public.spielstaende where user_id = o)) order by i)
    from unnest(public._siedlungen(public._spieler(p_user))) with ordinality u(o, i)),
    'schwerpunkt', public._schwerpunkt_stand(p_user),
    'kacheln', jsonb_build_object('genutzt', public._kacheln_genutzt(public._spieler(p_user)),
                                  'max', public._kontinent_regel('kacheln_max')))
  from public.spielstaende s where s.user_id = p_user
$function$;
revoke execute on function public._stand_siedlungen(uuid) from public, anon, authenticated;

CREATE OR REPLACE FUNCTION public._stand_welt(p_user uuid)
 RETURNS jsonb
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
  -- Anzeige: Vorkommen und Rohstoffgehalt der Kacheln
  select jsonb_build_object(
    'vorkommen_bonus', public._regel('vorkommen_bonus'),
    'gehalt_rohstoffe', public._regel('gehalt_rohstoffe'),
    'gehalt_stufen', public._regel('gehalt_stufen'),
    -- Gehalt nur für bekannte Kacheln; unerkundete zeigen nur den Rohstoff, den eine Mine dort abbaut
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
$function$;
revoke execute on function public._stand_welt(uuid) from public, anon, authenticated;
