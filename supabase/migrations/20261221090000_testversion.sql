-- Testversion (Montag): Spielstand, Gebäude und Spiellogik in der Datenbank.
-- Grundregel aus dem Technik-Vorschlag: Der Server entscheidet, der Browser zeigt nur an.
-- Zahlen stammen aus docs/baukosten.json (PR #42). Alles hier sind Startwerte für die Testphase.

-- ---------------------------------------------------------------------------
-- Tabellen
-- ---------------------------------------------------------------------------

-- Gebäudetypen mit ihren Werten auf Stufe 1 (pro Stunde).
create table public.gebaeude_typen (
  id          text primary key,
  name        text not null,
  reihenfolge int  not null,
  baubar      boolean not null default true,      -- Arche: false
  kosten      jsonb not null default '{}',         -- Stufe 1, z. B. {"Ferrit":200,"Gestein":100}
  erzeugt     jsonb not null default '{}',         -- pro Stunde
  verbraucht  jsonb not null default '{}',         -- pro Stunde
  energie     double precision not null default 0, -- + liefert, − braucht
  arbeiter    double precision not null default 0,
  bewohner    double precision not null default 0,
  lagerplatz  double precision not null default 0  -- pro Rohstoff
);

-- Ein Spielstand pro Spieler (in der Testversion: eine Siedlung).
create table public.spielstaende (
  user_id     uuid primary key references auth.users (id) on delete cascade,
  vorrat      jsonb not null,
  spielzeit   double precision not null default 0,  -- vergangene Spielsekunden
  echtzeit    timestamptz not null default now(),   -- wann spielzeit zuletzt gerechnet wurde
  zeitfaktor  int not null default 1 check (zeitfaktor in (1, 10, 100)),
  ringe       int not null default 3,
  angelegt    timestamptz not null default now()
);

-- Gebäude auf den Sechseck-Kacheln (axiale Koordinaten q, r; Arche steht auf 0,0).
create table public.gebaeude (
  id          bigint generated always as identity primary key,
  user_id     uuid not null references auth.users (id) on delete cascade,
  typ         text not null references public.gebaeude_typen (id),
  q           int not null,
  r           int not null,
  stufe       int not null default 0,      -- fertige Stufe (0 = wird gerade gebaut)
  ziel_stufe  int,                         -- im Bau: auf diese Stufe
  bau_ende    double precision,            -- im Bau: fertig bei dieser Spielzeit
  unique (user_id, q, r)
);
create index gebaeude_user_idx on public.gebaeude (user_id);
create index gebaeude_typ_idx on public.gebaeude (typ);

-- ---------------------------------------------------------------------------
-- Zugriffsschutz (RLS): jeder sieht nur seine eigenen Daten.
-- Schreiben geht nur über die Funktionen unten, nie direkt.
-- ---------------------------------------------------------------------------
alter table public.gebaeude_typen enable row level security;
alter table public.spielstaende   enable row level security;
alter table public.gebaeude       enable row level security;

create policy "Gebäudetypen lesen" on public.gebaeude_typen
  for select to authenticated using (true);
create policy "Eigenen Spielstand lesen" on public.spielstaende
  for select to authenticated using ((select auth.uid()) = user_id);
create policy "Eigene Gebäude lesen" on public.gebaeude
  for select to authenticated using ((select auth.uid()) = user_id);

-- ---------------------------------------------------------------------------
-- Werte aus docs/baukosten.json (Stand PR #42)
-- ---------------------------------------------------------------------------
insert into public.gebaeude_typen
  (id, name, reihenfolge, baubar, kosten, erzeugt, verbraucht, energie, arbeiter, bewohner, lagerplatz) values
  ('arche',          'Arche',           0, false, '{}', '{}', '{}', 0, 0, 5, 5000),
  ('ferritmine',     'Ferritmine',      1, true, '{"Ferrit":200,"Gestein":100}',              '{"Ferrit":200}',  '{}',              -50, 8, 0, 0),
  ('quarzitbohrer',  'Quarzitbohrer',   2, true, '{"Ferrit":150,"Gestein":100}',              '{"Quarzit":160}', '{}',              -40, 6, 0, 0),
  ('steinbruch',     'Steinbruch',      3, true, '{"Ferrit":300,"Gestein":150}',              '{"Gestein":300}', '{}',              -20, 6, 0, 0),
  ('wasserpumpe',    'Wasserpumpe',     4, true, '{"Ferrit":200,"Quarzit":100,"Gestein":100}','{"Wasser":600}',  '{}',              -20, 3, 0, 0),
  ('kohlemine',      'Kohlemine',       5, true, '{"Ferrit":250,"Gestein":100}',              '{"Kohle":200}',   '{}',              -30, 6, 0, 0),
  ('treibhaus',      'Treibhaus',       6, true, '{"Ferrit":150,"Quarzit":200,"Gestein":100}','{"Nahrung":400}', '{"Wasser":100}',  -20, 4, 0, 0),
  ('kohlekraftwerk', 'Kohlekraftwerk',  7, true, '{"Ferrit":400,"Gestein":300,"Quarzit":100}','{}',              '{"Kohle":100}',   150, 5, 0, 0),
  ('windrad',        'Windrad',         8, true, '{"Ferrit":200,"Quarzit":100}',              '{}',              '{}',               40, 1, 0, 0),
  ('wohngebaeude',   'Wohngebäude',     9, true, '{"Ferrit":100,"Gestein":200}',              '{}',              '{}',              -10, 0, 10, 0),
  ('lager',          'Lager',          10, true, '{"Ferrit":250,"Gestein":150}',              '{}',              '{}',               -5, 1, 0, 500);

-- ---------------------------------------------------------------------------
-- Rechenregeln (aus docs/baukosten.md)
-- ---------------------------------------------------------------------------
create function public._regel(p_name text) returns jsonb
language sql immutable set search_path = '' as $$
  select case p_name
    when 'rohstoffe'  then '["Ferrit","Gestein","Quarzit","Wasser","Kohle","Nahrung"]'::jsonb
    when 'startvorrat' then '{"Ferrit":4400,"Gestein":2600,"Quarzit":1000,"Wasser":200,"Kohle":0,"Nahrung":200}'::jsonb
    when 'hoechststufe' then '20'::jsonb
  end
$$;

-- Bauzeit in Spielsekunden für den Ausbau auf Stufe n.
create function public._bauzeit(n int) returns double precision
language plpgsql immutable set search_path = '' as $$
declare t double precision := 35; k int;
begin
  for k in 2..n loop
    t := t * (1.4 + 0.27 * (1 - power(0.8, k - 2)));
  end loop;
  return t;
end $$;

-- Kosten für Stufe n (jeder Rohstoff × 1,5^(n−1), gerundet).
create function public._kosten(p_typ text, n int) returns jsonb
language sql stable set search_path = '' as $$
  select coalesce(jsonb_object_agg(key, round(value::numeric * power(1.5::numeric, n - 1))), '{}')
  from public.gebaeude_typen t, jsonb_each_text(t.kosten)
  where t.id = p_typ
$$;

-- Alle Werte eines Gebäudes auf Stufe n.
create function public._werte(p_typ text, n int) returns jsonb
language sql stable set search_path = '' as $$
  select jsonb_build_object(
    'erzeugt',    (select coalesce(jsonb_object_agg(key, value::float8 * power(1.32, n - 1)), '{}') from jsonb_each_text(t.erzeugt)),
    'verbraucht', (select coalesce(jsonb_object_agg(key, value::float8 * power(1.32, n - 1)), '{}') from jsonb_each_text(t.verbraucht)),
    'energie',    t.energie  * power(1.32, n - 1),
    'arbeiter',   round(t.arbeiter * power(1.2, n - 1)),
    'bewohner',   round(t.bewohner * power(1.32, n - 1)),
    'lagerplatz', case when t.id = 'arche' then t.lagerplatz else round(t.lagerplatz * power(1.5, n - 1)) end)
  from public.gebaeude_typen t where t.id = p_typ
$$;

-- ---------------------------------------------------------------------------
-- Bilanz: Wie viel wird gerade pro Stunde erzeugt und verbraucht?
-- Regeln (docs/gebaeude.md): zu wenig Arbeitskräfte oder Energie → Gebäude läuft anteilig,
-- der schlechtere Wert zählt. Fehlt ein Rohstoff, den ein Gebäude verbraucht (Kohle, Wasser),
-- läuft es nur so weit, wie laufend nachkommt.
-- ---------------------------------------------------------------------------
create function public._bilanz(p_user uuid, p_vorrat jsonb) returns jsonb
language plpgsql stable set search_path = '' as $$
declare
  res text[] := array(select jsonb_array_elements_text(public._regel('rohstoffe')));
  nr int := 6;
  g record; w jsonb;
  ids bigint[] := '{}'; en float8[] := '{}'; arb float8[] := '{}';
  erz float8[] := '{}'; ver float8[] := '{}';
  nb int := 0; i int; k int; iter int;
  bew float8 := 0; arb_sum float8 := 0; lager float8 := 0;
  wr float8; er float8; e_prod float8; e_bed float8; base float8; inpmin float8; eff float8;
  prod float8[]; dem float8[]; inp float8[]; inp_neu float8[];
  effs jsonb := '{}'; raten jsonb := '{}'; erz_j jsonb := '{}'; ver_j jsonb := '{}';
begin
  for g in select id, typ, stufe from public.gebaeude where user_id = p_user and stufe >= 1 order by id loop
    w := public._werte(g.typ, g.stufe);
    nb := nb + 1;
    ids := ids || g.id;
    en  := en  || (w->>'energie')::float8;
    arb := arb || (w->>'arbeiter')::float8;
    bew := bew + (w->>'bewohner')::float8;
    arb_sum := arb_sum + (w->>'arbeiter')::float8;
    lager := lager + (w->>'lagerplatz')::float8;
    for k in 1..nr loop
      erz := erz || coalesce((w->'erzeugt'->>res[k])::float8, 0);
      ver := ver || coalesce((w->'verbraucht'->>res[k])::float8, 0);
    end loop;
  end loop;

  wr := case when arb_sum <= 0 then 1 else least(1, bew / arb_sum) end;
  inp := array_fill(1::float8, array[nr]);

  for iter in 1..10 loop
    -- Energie: Erzeuger laufen nach Arbeitskräften und Brennstoff
    e_prod := 0; e_bed := 0;
    for i in 1..nb loop
      inpmin := 1;
      for k in 1..nr loop
        if ver[(i-1)*nr+k] > 0 then inpmin := least(inpmin, inp[k]); end if;
      end loop;
      base := case when arb[i] > 0 then wr else 1 end;
      if en[i] > 0 then e_prod := e_prod + en[i] * base * inpmin;
      else e_bed := e_bed - en[i]; end if;
    end loop;
    er := case when e_bed <= 0 then 1 else least(1, e_prod / e_bed) end;

    -- Rohstoffe
    prod := array_fill(0::float8, array[nr]); dem := array_fill(0::float8, array[nr]);
    for i in 1..nb loop
      base := case when arb[i] > 0 then wr else 1 end;
      if en[i] < 0 then base := least(base, er); end if;
      inpmin := 1;
      for k in 1..nr loop
        if ver[(i-1)*nr+k] > 0 then inpmin := least(inpmin, inp[k]); end if;
      end loop;
      for k in 1..nr loop
        prod[k] := prod[k] + erz[(i-1)*nr+k] * base * inpmin;
        dem[k]  := dem[k]  + ver[(i-1)*nr+k] * base;
      end loop;
    end loop;

    inp_neu := array_fill(1::float8, array[nr]);
    for k in 1..nr loop
      if dem[k] > 0 and coalesce((p_vorrat->>res[k])::float8, 0) <= 1e-6 then
        inp_neu[k] := least(1, prod[k] / dem[k]);
      end if;
    end loop;
    exit when inp_neu = inp;
    inp := inp_neu;
  end loop;

  -- Leistung je Gebäude (für die Anzeige)
  for i in 1..nb loop
    base := case when arb[i] > 0 then wr else 1 end;
    if en[i] < 0 then base := least(base, er); end if;
    inpmin := 1;
    for k in 1..nr loop
      if ver[(i-1)*nr+k] > 0 then inpmin := least(inpmin, inp[k]); end if;
    end loop;
    effs := effs || jsonb_build_object(ids[i]::text, base * inpmin);
  end loop;

  for k in 1..nr loop
    erz_j := erz_j || jsonb_build_object(res[k], prod[k]);
    ver_j := ver_j || jsonb_build_object(res[k], dem[k] * inp[k]);
    raten := raten || jsonb_build_object(res[k], prod[k] - dem[k] * inp[k]);
  end loop;

  return jsonb_build_object(
    'raten', raten, 'erzeugt', erz_j, 'verbraucht', ver_j,
    'energie_erzeugt', e_prod, 'energie_bedarf', e_bed, 'energie_anteil', er,
    'bewohner', bew, 'arbeiter_bedarf', arb_sum, 'arbeiter_anteil', wr,
    'lagerplatz', lager, 'leistung', effs);
end $$;

-- ---------------------------------------------------------------------------
-- Fortschreiben: rechnet den Spielstand bis zur Spielzeit p_bis weiter.
-- Läuft in Abschnitten: bis ein Bau fertig wird, ein Rohstoff leer oder ein Lager voll ist.
-- ---------------------------------------------------------------------------
create function public._fortschreiben(p_user uuid, p_bis double precision) returns void
language plpgsql set search_path = '' as $$
declare
  res text[] := array(select jsonb_array_elements_text(public._regel('rohstoffe')));
  t float8; v jsonb; bil jsonb; cap float8; tn float8; tb float8;
  rate float8; s float8; neu float8; k int; runde int := 0;
begin
  loop
    runde := runde + 1;
    select spielzeit, vorrat into t, v from public.spielstaende where user_id = p_user for update;
    bil := public._bilanz(p_user, v);
    cap := (bil->>'lagerplatz')::float8;
    tn := p_bis;
    select min(bau_ende) into tb from public.gebaeude where user_id = p_user and bau_ende is not null;
    if tb is not null then tn := least(tn, greatest(tb, t)); end if;
    for k in 1..array_length(res, 1) loop
      rate := (bil->'raten'->>res[k])::float8 / 3600;
      s := coalesce((v->>res[k])::float8, 0);
      if rate < 0 and s > 1e-6 then tn := least(tn, t + s / -rate); end if;
      if rate > 0 and s < cap - 1e-6 then tn := least(tn, t + (cap - s) / rate); end if;
    end loop;
    if tn < t then tn := t; end if;

    for k in 1..array_length(res, 1) loop
      rate := (bil->'raten'->>res[k])::float8 / 3600;
      s := coalesce((v->>res[k])::float8, 0);
      neu := s + rate * (tn - t);
      if rate > 0 then neu := least(neu, greatest(cap, s)); end if;
      if neu < 1e-6 then neu := 0; end if;
      if abs(neu - cap) < 1e-6 then neu := cap; end if;
      v := v || jsonb_build_object(res[k], neu);
    end loop;

    update public.spielstaende set vorrat = v, spielzeit = tn where user_id = p_user;
    update public.gebaeude set stufe = ziel_stufe, ziel_stufe = null, bau_ende = null
      where user_id = p_user and bau_ende is not null and bau_ende <= tn + 1e-9;

    exit when tn >= p_bis or runde > 5000;
  end loop;
end $$;

-- Spielstand anlegen (falls neu) und bis jetzt weiterrechnen.
create function public._aktualisieren(p_user uuid) returns void
language plpgsql set search_path = '' as $$
declare st record;
begin
  if p_user is null then raise exception 'Nicht eingeloggt'; end if;
  insert into public.spielstaende (user_id, vorrat) values (p_user, public._regel('startvorrat'))
    on conflict (user_id) do nothing;
  insert into public.gebaeude (user_id, typ, q, r, stufe) values (p_user, 'arche', 0, 0, 1)
    on conflict (user_id, q, r) do nothing;
  select * into st from public.spielstaende where user_id = p_user for update;
  perform public._fortschreiben(p_user,
    st.spielzeit + extract(epoch from (now() - st.echtzeit)) * st.zeitfaktor);
  update public.spielstaende set echtzeit = now() where user_id = p_user;
end $$;

-- Gesamter Stand für die Anzeige.
create function public._stand(p_user uuid) returns jsonb
language sql stable set search_path = '' as $$
  select jsonb_build_object(
    'spielzeit', s.spielzeit, 'zeitfaktor', s.zeitfaktor, 'ringe', s.ringe, 'vorrat', s.vorrat,
    'bilanz', public._bilanz(p_user, s.vorrat),
    'gebaeude', coalesce((
      select jsonb_agg(jsonb_build_object(
        'id', g.id, 'typ', g.typ, 'name', t.name, 'q', g.q, 'r', g.r, 'stufe', g.stufe,
        'ziel_stufe', g.ziel_stufe, 'bau_ende', g.bau_ende,
        'werte', case when g.stufe > 0 then public._werte(g.typ, g.stufe) end,
        'naechste', case when t.baubar and g.stufe < 20 then jsonb_build_object(
          'stufe', g.stufe + 1, 'kosten', public._kosten(g.typ, g.stufe + 1),
          'bauzeit', public._bauzeit(g.stufe + 1), 'werte', public._werte(g.typ, g.stufe + 1)) end
      ) order by g.id)
      from public.gebaeude g join public.gebaeude_typen t on t.id = g.typ
      where g.user_id = p_user), '[]'),
    'bauliste', (
      select jsonb_agg(jsonb_build_object(
        'typ', t.id, 'name', t.name, 'kosten', public._kosten(t.id, 1),
        'bauzeit', public._bauzeit(1), 'werte', public._werte(t.id, 1)) order by t.reihenfolge)
      from public.gebaeude_typen t where t.baubar))
  from public.spielstaende s where s.user_id = p_user
$$;

-- Rohstoffe abziehen, wenn genug da ist.
create function public._bezahlen(p_user uuid, p_kosten jsonb) returns void
language plpgsql set search_path = '' as $$
declare v jsonb; kv record;
begin
  select vorrat into v from public.spielstaende where user_id = p_user for update;
  for kv in select key, value::float8 as menge from jsonb_each_text(p_kosten) loop
    if coalesce((v->>kv.key)::float8, 0) < kv.menge then
      raise exception 'Nicht genug %', kv.key;
    end if;
    v := v || jsonb_build_object(kv.key, (v->>kv.key)::float8 - kv.menge);
  end loop;
  update public.spielstaende set vorrat = v where user_id = p_user;
end $$;

-- ---------------------------------------------------------------------------
-- Öffentliche Funktionen, die der Browser aufruft
-- ---------------------------------------------------------------------------
create function public.spiel_laden() returns jsonb
language plpgsql security definer set search_path = '' as $$
begin
  perform public._aktualisieren(auth.uid());
  return public._stand(auth.uid());
end $$;

create function public.spiel_bauen(p_typ text, p_q int, p_r int) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare u uuid := auth.uid(); st record; dist int;
begin
  perform public._aktualisieren(u);
  select * into st from public.spielstaende where user_id = u;
  if not exists (select 1 from public.gebaeude_typen where id = p_typ and baubar) then
    raise exception 'Unbekanntes Gebäude';
  end if;
  dist := (abs(p_q) + abs(p_r) + abs(p_q + p_r)) / 2;
  if dist > st.ringe then raise exception 'Diese Kachel ist noch nicht bebaubar'; end if;
  if exists (select 1 from public.gebaeude where user_id = u and q = p_q and r = p_r) then
    raise exception 'Kachel ist schon belegt';
  end if;
  if exists (select 1 from public.gebaeude where user_id = u and ziel_stufe is not null) then
    raise exception 'Es wird schon gebaut. In der Testversion geht nur ein Bauauftrag gleichzeitig.';
  end if;
  perform public._bezahlen(u, public._kosten(p_typ, 1));
  insert into public.gebaeude (user_id, typ, q, r, stufe, ziel_stufe, bau_ende)
    values (u, p_typ, p_q, p_r, 0, 1, st.spielzeit + public._bauzeit(1));
  return public._stand(u);
end $$;

create function public.spiel_ausbauen(p_gebaeude bigint) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare u uuid := auth.uid(); st record; g record;
begin
  perform public._aktualisieren(u);
  select * into st from public.spielstaende where user_id = u;
  select g2.*, t.baubar into g from public.gebaeude g2 join public.gebaeude_typen t on t.id = g2.typ
    where g2.id = p_gebaeude and g2.user_id = u;
  if not found or not g.baubar then raise exception 'Dieses Gebäude kann man nicht ausbauen'; end if;
  if g.stufe >= 20 then raise exception 'Höchststufe erreicht'; end if;
  if exists (select 1 from public.gebaeude where user_id = u and ziel_stufe is not null) then
    raise exception 'Es wird schon gebaut. In der Testversion geht nur ein Bauauftrag gleichzeitig.';
  end if;
  perform public._bezahlen(u, public._kosten(g.typ, g.stufe + 1));
  update public.gebaeude set ziel_stufe = g.stufe + 1, bau_ende = st.spielzeit + public._bauzeit(g.stufe + 1)
    where id = p_gebaeude;
  return public._stand(u);
end $$;

create function public.spiel_zeitfaktor(p_faktor int) returns jsonb
language plpgsql security definer set search_path = '' as $$
begin
  perform public._aktualisieren(auth.uid());
  update public.spielstaende set zeitfaktor = p_faktor where user_id = auth.uid();
  return public._stand(auth.uid());
end $$;

create function public.spiel_neustart() returns jsonb
language plpgsql security definer set search_path = '' as $$
begin
  if auth.uid() is null then raise exception 'Nicht eingeloggt'; end if;
  delete from public.gebaeude where user_id = auth.uid();
  delete from public.spielstaende where user_id = auth.uid();
  return public.spiel_laden();
end $$;

-- Nur eingeloggte Spieler dürfen die öffentlichen Funktionen aufrufen, die Hilfsfunktionen niemand direkt.
revoke execute on all functions in schema public from public, anon, authenticated;
grant execute on function public.spiel_laden(), public.spiel_bauen(text, int, int),
  public.spiel_ausbauen(bigint), public.spiel_zeitfaktor(int), public.spiel_neustart() to authenticated;
