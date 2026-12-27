-- Spieler mit mehreren Siedlungen und Routen für nachholen.sh. Nur in der Test-Datenbank.

-- Legt einen Spieler mit p_siedlungen Siedlungen an. Alle haben Strom, Bewohner, Wasser und ein Logistikzentrum;
-- Nahrung gibt es nur in der ersten Nebensiedlung.
create or replace function pruefstand.nachschub(p uuid, p_siedlungen int, p_routen int) returns void
language plpgsql as $$
declare i int; o uuid; s uuid[];
begin
  insert into auth.users (id, email) values (p, p || '@test');
  perform set_config('test.uid', p::text, false);
  perform public.spiel_laden();
  for i in 1..p_siedlungen - 1 loop
    o := md5(p::text || i)::uuid;
    insert into public.siedlungen (id, user_id, nr, x, y, name) values (o, p, 0, 2 * i, 0, 'Test ' || i);
    insert into public.spielstaende (user_id, vorrat, spieler, spielzeit, echtzeit)
      select o, vorrat, p, spielzeit, echtzeit from public.spielstaende where user_id = p;
    insert into public.orte (user_id, seed, generator_version)
      select o, md5(p::text || 'seed' || i), generator_version from public.orte where user_id = p;
    insert into public.gebaeude (user_id, typ, q, r, stufe) values (o, 'arche', 0, 0, 1);
  end loop;
  s := public._siedlungen(p);
  foreach o in array s loop
    delete from public.vorkommen where user_id = o;
    insert into public.vorkommen (user_id, q, r, rohstoff) values (o, 3, 0, 'Ferrit');
    insert into public.gebaeude (user_id, typ, q, r, stufe) values
      (o, 'wohngebaeude', 1, 0, 9), (o, 'windrad', 0, 1, 12), (o, 'wasserpumpe', 0, -1, 6),
      (o, 'lager', 1, -1, 10), (o, 'steinbruch', -1, 1, 3), (o, 'logistikzentrum', -1, 0, 6);
    insert into public.netz (user_id, q, r, trasse, weg)
      select o, x, y, 1, 0 from (values (1,0),(0,1),(-1,0),(0,-1),(1,-1),(-1,1)) v(x, y);
    update public.spielstaende set vorrat = jsonb_build_object('Wasser', 3000, 'Nahrung', case when o = s[2] then 500000 else 1500 end,
      'Ferrit', 5000, 'Gestein', 0) where user_id = o;
  end loop;
  -- Nahrung aus der Nebensiedlung an die Hauptsiedlung, dazu weitere Routen im Kreis
  insert into public.routen (user_id, ort_nach, rohstoff, menge, intervall, naechste) values (s[2], s[1], 'Nahrung', 1500, 3600, 0);
  insert into public.routen (user_id, ort_nach, rohstoff, menge, intervall, naechste)
    select s[a], s[a % p_siedlungen + 1], 'Gestein', 50, 3600, 600 * b
    from generate_series(1, p_siedlungen) a, generate_series(1, p_routen - 1) b;
end $$;

create or replace function pruefstand.zurueck(p_stunden float8) returns void language sql as $$
  update public.spielstaende set echtzeit = echtzeit - make_interval(secs => p_stunden * 3600) where spieler = auth.uid()
$$;

-- Vergleichswert: Spielzeit und Vorräte aller Siedlungen, gerundet
create or replace function pruefstand.kurz(p uuid) returns text language sql as $$
  select string_agg(round((spielzeit / 60)::numeric) || ' ' || (select string_agg(key || '=' || round(value::numeric), ' ' order by key)
    from jsonb_each_text(vorrat) where value::float8 > 0), ' | ' order by array_position(public._siedlungen(p), user_id))
  from public.spielstaende where spieler = p
$$;
