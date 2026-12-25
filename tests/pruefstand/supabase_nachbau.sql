-- Minimaler Nachbau der Supabase-Umgebung für lokale Tests (nur das, was die Migrationen brauchen).
-- auth.uid() liest die Einstellung test.uid, damit Tests den eingeloggten Spieler wählen können.
-- Rollen gelten für den ganzen Server, deshalb nur anlegen, wenn es sie noch nicht gibt
do $$ begin
  if not exists (select 1 from pg_roles where rolname = 'anon') then create role anon nologin; end if;
  if not exists (select 1 from pg_roles where rolname = 'authenticated') then create role authenticated nologin; end if;
  if not exists (select 1 from pg_roles where rolname = 'service_role') then create role service_role nologin; end if;
end $$;
create schema auth;
create table auth.users (id uuid primary key, email text);
create function auth.uid() returns uuid language sql stable as
  $$ select nullif(current_setting('test.uid', true), '')::uuid $$;
grant usage on schema auth to anon, authenticated;
grant execute on function auth.uid() to anon, authenticated;
