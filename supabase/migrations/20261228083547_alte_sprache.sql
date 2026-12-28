-- Funde aus Höhlen, Schritt 3: Die Forschung „Alte Sprache“ (K8) macht lückenhafte Funde Stufe für Stufe lesbar.
-- Sie erscheint erst mit dem ersten lückenhaften Fund. Die Texte in lore_schnipsel bleiben unverändert.
-- Erzeugt mit werkzeuge/migration_erzeugen.py aus den Modul-Dateien.

set check_function_bodies = off;

CREATE OR REPLACE FUNCTION public._basis_abdruck(p_ort uuid)
 RETURNS text
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
  -- Kern: Fingerabdruck von allem, wovon _basis_rechnen abhängt. Ändert sich etwas davon, gilt der Zwischenspeicher nicht mehr.
  -- Liest ein Modul in _kontext_, _mod_ oder beim Forschungslimit eine neue Tabelle, gehört sie hier dazu.
  -- Der Prüfstand (tests/pruefstand/basis.sh) meldet, wenn eine fehlt.
  with sp as (select public._spieler(p_ort) as id)
  select md5(row(
    (select string_agg(g::text, ';' order by g.id) from public.gebaeude g where g.user_id = p_ort),
    (select string_agg(n::text, ';' order by n.q, n.r) from public.netz n where n.user_id = p_ort),
    (select string_agg(v::text, ';' order by v.q, v.r) from public.vorkommen v where v.user_id = p_ort),
    -- Der Schwerpunkt wirkt ab einem Zeitpunkt, auch wenn niemand etwas baut
    'schwerpunkt ' || coalesce(public._schwerpunkt_aktiv(p_ort), '-'),
    -- Von Forschungsaufträgen zählt nur, was in der Liste steht, nicht die Restzeit (sie verschiebt sich bei Pausen)
    (select string_agg(a.forschung || a.ziel_stufe, ';' order by a.id) from public.forschungsauftraege a where a.user_id = p_ort),
    (select string_agg(f::text, ';' order by f.forschung) from public.forschungen f, sp where f.user_id = sp.id),
    (select string_agg(s::text, ';' order by s.id) from public.siedlungen s, sp where s.user_id = sp.id),
    (select string_agg(o::text, ';' order by o.user_id) from public.orte o, sp where o.user_id in (p_ort, sp.id)),
    (select string_agg(f::text, ';' order by f.nr) from public.planet_funde f, sp where f.user_id = sp.id),
    -- „Alte Sprache“ taucht mit dem ersten lückenhaften Fund auf und zählt dann beim Punktevorrat mit
    public._lore_forschung_offen(p_ort, 'K8'),
    -- Spielwerte, Typen und die Funktionen selbst: Eine Migration macht alle Zwischenstände ungültig
    (select md5(string_agg(r::text, ';' order by r.bereich, r.name)) from public.regeln r),
    (select md5(string_agg(t::text, ';' order by t.id)) from public.gebaeude_typen t),
    (select md5(string_agg(t::text, ';' order by t.id)) from public.forschung_typen t),
    (select md5(string_agg(p.oid || ':' || p.xmin, ';' order by p.oid)) from pg_catalog.pg_proc p
       where p.pronamespace = 'public'::regnamespace))::text)
$function$;
revoke execute on function public._basis_abdruck(uuid) from public, anon, authenticated;

CREATE OR REPLACE FUNCTION public._forschung_sperre(p_user uuid, p_forschung text)
 RETURNS text
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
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
$function$;
revoke execute on function public._forschung_sperre(uuid,text) from public, anon, authenticated;

CREATE OR REPLACE FUNCTION public._forschung_stand(p_user uuid)
 RETURNS jsonb
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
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
            public._forschung_kosten(f.id, n.stufe) || jsonb_build_object('stufe', n.stufe,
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
$function$;
revoke execute on function public._forschung_stand(uuid) from public, anon, authenticated;

CREATE OR REPLACE FUNCTION public._fund_anzeigen(p_fund lore_funde)
 RETURNS jsonb
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
  -- Ein Fund, wie ihn der Browser zeigen darf. Unlesbare Wörter ersetzt schon der Server.
  -- Wie viel lesbar ist, bestimmt die Forschung K8 „Alte Sprache“, auch bei alten Funden.
  select jsonb_build_object('id', p_fund.id, 'stufe', p_fund.stufe, 'nummer', p_fund.nummer,
    'nr', p_fund.nr, 'x', p_fund.x, 'y', p_fund.y, 'gelesen', p_fund.gelesen,
    'titel', public._lore_lesbar(s.titel, k.stufe), 'quelle', public._lore_lesbar(s.quelle, k.stufe), 'text', public._lore_lesbar(s.text, k.stufe))
  from public.lore_schnipsel s cross join (select public._forschung_stufe(p_fund.user_id, 'K8') as stufe) k
  where s.stufe = p_fund.stufe and s.nummer = p_fund.nummer
$function$;
revoke execute on function public._fund_anzeigen(lore_funde) from public, anon, authenticated;

CREATE OR REPLACE FUNCTION public._lore_forschung_offen(p_user uuid, p_forschung text)
 RETURNS boolean
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
  -- „Alte Sprache“ erscheint erst mit dem ersten lückenhaften Fund, alle anderen Forschungen immer
  select p_forschung <> 'K8' or exists (select 1 from public.lore_funde f where f.user_id = public._spieler(p_user) and f.stufe = 4)
$function$;
revoke execute on function public._lore_forschung_offen(uuid,text) from public, anon, authenticated;

INSERT INTO public.forschung_typen (id, name, labor, reihenfolge, baumstufe, hoechststufe, voraussetzungen, beschreibung, wirkung_aktiv) VALUES ('K8', 'Alte Sprache', 'kolonielabor', 8, NULL, 5, '{}', 'Lückenhafte Funde werden lesbar, je Stufe mehr Wörter', true);
