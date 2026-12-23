-- Modul umwelt: Funktionen und ihre Rechte.
-- Aktueller Stand. Bei Änderungen diese Datei anpassen UND eine Migration anlegen;
-- die Prüfung module_pruefen.sh stellt sicher, dass beides dasselbe ergibt.

CREATE FUNCTION public._info_umwelt(p_ort uuid, p_kontext jsonb) RETURNS jsonb
    LANGUAGE sql STABLE
    SET search_path TO ''
    AS $$
  -- Umweltwert für die Anzeige (Feld umwelt in der Bilanz)
  select jsonb_build_object('umwelt', p_kontext->'umwelt')
$$;

CREATE FUNCTION public._kontext_umwelt(p_ort uuid, p_kontext jsonb) RETURNS jsonb
    LANGUAGE sql STABLE
    SET search_path TO ''
    AS $$
  -- Umweltwert der Siedlung (braucht das Stromnetz: Gebäude ohne Strom stoßen nichts aus)
  select public._umwelt(p_ort, p_kontext->'netz')
$$;

CREATE FUNCTION public._mod_umwelt(p_ort uuid, p_kontext jsonb) RETURNS TABLE(gebaeude_id bigint, wert text, rohstoff text, faktor double precision)
    LANGUAGE sql STABLE
    SET search_path TO ''
    AS $$
  -- Saubere Umwelt: Bonus auf Produktion und Energie; verschmutzte: weniger Arbeitskraft, weniger Ertrag bei
  -- Treibhaus und Wasserpumpe. Wohngebäude neben einem Kohlekraftwerk haben weniger Bewohner.
  with u as (select p_kontext->'umwelt'->'stufe' as st, public._regel('umwelt_nachbar') as nb)
  select null::bigint, 'energie_plus', null::text, 1 + (st->>'bonus')::float8 from u
  union all select null, 'erzeugt', null, 1 + (st->>'bonus')::float8 from u
  union all select null, 'arbeitskraft', null, 1 - (st->>'arbeit')::float8 from u
  union all select g.id, 'erzeugt', null, 1 - (st->>'ertrag')::float8 from u, public.gebaeude g
    where g.user_id = p_ort and g.stufe >= 1 and public._regel('umwelt_ertrag_gebaeude') ? g.typ
  union all select g.id, 'bewohner', null, 1 - (nb->>'malus')::float8 from u, public.gebaeude g
    where g.user_id = p_ort and g.stufe >= 1 and g.typ = nb->>'ziel'
      and exists (select 1 from public.gebaeude n2 where n2.user_id = p_ort and n2.typ = nb->>'quelle' and n2.stufe >= 1
                  and (abs(n2.q - g.q) + abs(n2.r - g.r) + abs(n2.q + n2.r - g.q - g.r)) / 2 = 1)
$$;

CREATE FUNCTION public._umwelt(p_ort uuid, p_netz jsonb) RETURNS jsonb
    LANGUAGE plpgsql STABLE
    SET search_path TO ''
    AS $$
  -- Umweltbelastung der Siedlung: Ausstoß aller fertigen Gebäude mit Strom minus Selbstreinigung der Natur
declare
  u_nb jsonb := public._regel('umwelt_nachbar');
  aus float8; wert float8; st jsonb; nachbarn int;
begin
  select coalesce(sum((public._werte(g.typ, g.stufe)->>'umwelt')::float8 * g.leistung / 100.0), 0) into aus
    from public.gebaeude g where g.user_id = p_ort and g.stufe >= 1
      and (not (p_netz->>'aktiv')::boolean or g.typ = 'arche' or (p_netz->'strom') ? (g.q || ',' || g.r));
  aus := aus * greatest(0, 1 - (public._regel('forschung_bonus'))::text::float8 * public._forschung_stufe(p_ort, 'U1'));
  wert := greatest(0, aus - (public._regel('umwelt_natur'))::text::float8);
  select s into st from jsonb_array_elements(public._regel('umwelt_stufen')) s
    where (s->>'ab')::float8 <= wert order by (s->>'ab')::float8 desc limit 1;
  -- Nachbarschaft: Wohngebäude direkt neben einem Kohlekraftwerk
  select count(*) into nachbarn from public.gebaeude g where g.user_id = p_ort and g.stufe >= 1 and g.typ = u_nb->>'ziel'
    and exists (select 1 from public.gebaeude n2 where n2.user_id = p_ort and n2.typ = u_nb->>'quelle' and n2.stufe >= 1
                and (abs(n2.q - g.q) + abs(n2.r - g.r) + abs(n2.q + n2.r - g.q - g.r)) / 2 = 1);
  return jsonb_build_object('wert', wert, 'ausstoss', aus, 'natur', public._regel('umwelt_natur'),
    'stufe', st, 'nachbarn', nachbarn);
end $$;

REVOKE ALL ON FUNCTION public._info_umwelt(p_ort uuid, p_kontext jsonb) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._kontext_umwelt(p_ort uuid, p_kontext jsonb) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._mod_umwelt(p_ort uuid, p_kontext jsonb) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._umwelt(p_ort uuid, p_netz jsonb) FROM PUBLIC;
