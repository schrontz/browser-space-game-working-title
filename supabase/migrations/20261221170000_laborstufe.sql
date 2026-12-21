-- Laborstufe als Voraussetzung für Forschungen (Lutz, 21.12.2026 abends, docs/forschung.md PR #47).
-- Eigene Migration, damit man sie als Ganzes zurücknehmen kann.
-- Es zählt immer das eigene Labor der Forschung.
-- Baum-Stufe 1/2/3/4 braucht Laborstufe 1/3/6/10. Forschungen mit Stufen: Stufe n braucht Laborstufe n.

create or replace function public._forschung_laborstufe_noetig(p_user uuid, p_forschung text) returns int
language sql stable set search_path = '' as $$
  select case when f.baumstufe is null then public._forschung_naechste(p_user, f.id)
              else (array[1, 3, 6, 10])[f.baumstufe] end
  from public.forschung_typen f where f.id = p_forschung
$$;

create or replace function public._forschung_sperre(p_user uuid, p_forschung text) returns text
language sql stable set search_path = '' as $$
  select case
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

revoke execute on function public._forschung_laborstufe_noetig(uuid, text) from public, anon, authenticated;
