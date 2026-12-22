-- Kontinent Schritt 1: Kontinent-Ansicht mit Nebel (Lutz, 22.12.2026, Konzept docs/kontinent.md PR #53).
-- Eigene Migration, damit man sie als Ganzes zurücknehmen kann.
-- - Jeder Spieler hat einen eigenen Kontinent (Lutz, mit Jan besprochen): 61 große Felder, 4 Ringe um die Hauptsiedlung.
-- - Das Gelände jedes Feldes wird aus dem Seed des Ortes berechnet (Seed-Regeln in CLAUDE.md), nicht gespeichert.
-- - Am Anfang kennt man das eigene Feld und die direkten Nachbarn. Gespeichert wird nur, was später erkundet wird.
-- - Der Seed bleibt auf dem Server: Der Browser bekommt das Gelände nur für bekannte Felder.

create table public.kontinent_erkundet (
  user_id uuid not null references public.spielstaende (user_id) on delete cascade,
  x int not null,
  y int not null,
  primary key (user_id, x, y)
);
alter table public.kontinent_erkundet enable row level security;
create policy "Eigene erkundete Kontinentfelder lesen" on public.kontinent_erkundet
  for select to authenticated using ((select auth.uid()) = user_id);

-- Regeln des Kontinents. ❓ Geländearten und Anteile sind ein Vorschlag von Claude.
create or replace function public._kontinent_regel(p_name text) returns jsonb
language sql immutable set search_path = '' as $$
  select case p_name
    when 'radius' then '4'::jsonb          -- 4 Ringe um die Hauptsiedlung = 61 Felder
    when 'bekannt_radius' then '1'::jsonb  -- am Anfang bekannt: eigenes Feld und direkte Nachbarn
    -- Gelände nach geglättetem Zufallswert (0 bis 1), von unten nach oben
    when 'gelaende' then '[
      {"name":"See","bis":0.18},
      {"name":"Ebene","bis":0.45},
      {"name":"Wald","bis":0.65},
      {"name":"Hügel","bis":0.82},
      {"name":"Gebirge","bis":1.01}]'::jsonb
  end
$$;

-- Seed des Kontinents: aus dem Seed des Ortes abgeleitet (heute ein Kontinent pro Spieler)
create or replace function public._kontinent_seed(p_user uuid) returns text
language sql stable set search_path = '' as $$
  select public._seed_ableiten(o.seed, 'kontinent', 0, 0) from public.orte o where o.user_id = p_user
$$;

-- Gelände eines Feldes: Zufallswert des Feldes, mit den Nachbarn geglättet (so entstehen zusammenhängende Gebiete).
-- Das Feld der Hauptsiedlung ist immer Ebene.
create or replace function public._kontinent_gelaende(p_seed text, p_x int, p_y int) returns text
language sql immutable set search_path = '' as $$
  select case when p_x = 0 and p_y = 0 then 'Ebene' else (
    select g->>'name' from jsonb_array_elements(public._kontinent_regel('gelaende')) g
    where (g->>'bis')::float8 > (
      -- Mittelwert liegt eng um 0,5; gestreckt (× 2,5), damit alle Geländearten vorkommen
      select least(1, greatest(0, 0.5 + 2.5 * ((2 * public._zufall(p_seed, 'gelaende', p_x, p_y)
              + sum(public._zufall(p_seed, 'gelaende', p_x + d.dx, p_y + d.dy))) / 8 - 0.5)))
      from (values (1,0),(-1,0),(0,1),(0,-1),(1,-1),(-1,1)) d(dx, dy))
    order by (g->>'bis')::float8 limit 1) end
$$;

-- Ist ein Feld bekannt? (Nähe zur Hauptsiedlung oder erkundet)
create or replace function public._kontinent_bekannt(p_user uuid, p_x int, p_y int) returns boolean
language sql stable set search_path = '' as $$
  select (abs(p_x) + abs(p_y) + abs(p_x + p_y)) / 2 <= (public._kontinent_regel('bekannt_radius'))::text::int
      or exists (select 1 from public.kontinent_erkundet k where k.user_id = p_user and k.x = p_x and k.y = p_y)
$$;

-- Kontinent für den Browser: alle Felder, Gelände nur bei bekannten
create or replace function public.spiel_kontinent() returns jsonb
language plpgsql security definer set search_path = '' as $$
declare u uuid := auth.uid(); s text; rad int := (public._kontinent_regel('radius'))::text::int;
begin
  if u is null then raise exception 'Nicht eingeloggt'; end if;
  insert into public.orte (user_id) select u where exists (select 1 from public.spielstaende where user_id = u)
    on conflict (user_id) do nothing;
  s := public._kontinent_seed(u);
  if s is null then raise exception 'Kein Spielstand'; end if;
  return jsonb_build_object(
    'radius', rad,
    'felder', (select jsonb_agg(jsonb_build_object('x', a.x, 'y', b.y, 'bekannt', k.bekannt,
                 'gelaende', case when k.bekannt then public._kontinent_gelaende(s, a.x, b.y) end,
                 'siedlung', case when a.x = 0 and b.y = 0 then 'Hauptsiedlung' end) order by a.x, b.y)
               from generate_series(-rad, rad) a(x), generate_series(-rad, rad) b(y)
               cross join lateral (select public._kontinent_bekannt(u, a.x, b.y) as bekannt) k
               where (abs(a.x) + abs(b.y) + abs(a.x + b.y)) / 2 <= rad));
end $$;

revoke execute on function public._kontinent_regel(text), public._kontinent_seed(uuid),
  public._kontinent_gelaende(text, int, int), public._kontinent_bekannt(uuid, int, int)
  from public, anon, authenticated;
grant execute on function public.spiel_kontinent() to authenticated;
