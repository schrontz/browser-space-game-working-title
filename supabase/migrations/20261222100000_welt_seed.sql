-- Welt aus einem Seed (Jan, 22.12.2026, Issue #49)
-- Jeder Spielstand bekommt einen Ort mit einem Seed (Startwert). Vorkommen und Rohstoffgehalt werden daraus
-- berechnet statt gewürfelt: gleicher Seed + gleiche Generator-Version = immer dieselbe Welt.
-- Bestehende Spielstände behalten ihre Vorkommen und ihren Rohstoffgehalt.
-- Von den bestehenden Funktionen werden nur _vorkommen_verteilen und _gehalt neu geschrieben.
-- Regeln für neue Weltgestaltung: CLAUDE.md, Abschnitt „Weltgestaltung per Seed“.

-- ---------------------------------------------------------------------------
-- Ort: das Stück Welt, auf dem eine Siedlung steht. Heute genau einer pro Spielstand.
-- Hängt am Spielstand: Beim Neustart wird der Spielstand gelöscht, der Ort verschwindet mit,
-- und das neue Spiel bekommt einen neuen Seed.
-- Noch offen (Issue #49): Lage im Universum, mehrere Siedlungen, gemeinsame Planeten.
-- ---------------------------------------------------------------------------
create table public.orte (
  id                bigint generated always as identity primary key,
  user_id           uuid not null unique references public.spielstaende (user_id) on delete cascade,
  seed              text not null default gen_random_uuid()::text,
  -- Nach welchem Verfahren der Ort erzeugt wurde. Ändert sich die Berechnung später, bekommt sie eine neue
  -- Nummer, und alte Orte rechnen mit ihrer alten weiter.
  -- 0 = vor dem Seed: vorhandene Vorkommen wurden gewürfelt, erst neue Ringe kommen aus dem Seed.
  generator_version int not null default 1
);

-- Der Seed bleibt auf dem Server: Wer ihn kennt, könnte unerkundete Kacheln ausrechnen.
-- Deshalb absichtlich keine Leseregel und keine Rechte für Spieler.
alter table public.orte enable row level security;
revoke all on table public.orte from public, anon, authenticated;

-- Bestehende Spielstände: Der Gehalt wurde bisher aus der Spieler-ID berechnet. Mit ihr als Seed bleibt er gleich.
insert into public.orte (user_id, seed, generator_version)
  select user_id, user_id::text, 0 from public.spielstaende;

-- ---------------------------------------------------------------------------
-- Bausteine für alles, was zur Welt gehört
-- ---------------------------------------------------------------------------

-- Seed der nächsten Ebene, z. B. Planet 3 eines Systems: _seed_ableiten(system_seed, 'planet', 3).
-- So reicht ein einziger Seed ganz oben, alles darunter lässt sich bei Bedarf ausrechnen.
create function public._seed_ableiten(p_seed text, p_ebene text, p_x int, p_y int default 0) returns text
language sql immutable set search_path = '' as $$
  select md5(p_seed || ':ebene:' || p_ebene || ':' || p_x || ':' || p_y)
$$;

-- Ersatz für random(): Zahl von 0 bis knapp unter 1, für gleiche Eingaben immer dieselbe.
-- p_zweck trennt die Themen (z. B. 'vorkommen:Kohle'), damit sie nicht voneinander abhängen.
create function public._zufall(p_seed text, p_zweck text, p_q int, p_r int) returns float8
language sql immutable set search_path = '' as $$
  select ('x' || substr(md5(p_seed || ':' || p_zweck || ':' || p_q || ':' || p_r), 1, 13))::bit(52)::bigint
         / 4503599627370496::float8   -- 2^52
$$;

revoke all on function public._seed_ableiten(text, text, int, int) from public, anon, authenticated;
revoke all on function public._zufall(text, text, int, int) from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- Bestehende Funktionen auf den Seed umgestellt
-- ---------------------------------------------------------------------------

-- Vorkommen auf freie Felder (ohne Vorkommen, nicht die Mitte) zwischen zwei Ringen verteilen.
-- Welche Felder drankommen, bestimmt der Seed. Legt den Ort an, falls der Spielstand noch keinen hat.
create or replace function public._vorkommen_verteilen(p_user uuid, p_von int, p_bis int, p_je int) returns void
language plpgsql set search_path = '' as $$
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

-- Gehalt einer Kachel für einen Rohstoff: Rechnung wie bisher, nur mit dem Seed des Ortes statt der Spieler-ID.
create or replace function public._gehalt(p_user uuid, p_q int, p_r int, p_roh text) returns float8
language plpgsql stable set search_path = '' as $$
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
