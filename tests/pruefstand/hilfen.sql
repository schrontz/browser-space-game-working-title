-- Hilfsfunktionen für den Prüfstand. Liegen im eigenen Schema "pruefstand" und gibt es nur in der Test-Datenbank.

-- Zufall und Zeit fest machen: gleicher Ablauf = gleiche Zahlen.
-- Seeds und Siedlungs-IDs kommen sonst aus gen_random_uuid(), das sich nicht festlegen lässt.
alter table public.orte alter column seed set default md5(random()::text);
alter table public.siedlungen alter column id set default md5(random()::text)::uuid;

-- Der feste Ablauf darf nicht davon abhängen, wie schnell der Rechner ist: keine Etappen (die prüft nachholen.sh)
update public.regeln set wert = '100000' where bereich = 'spiel' and name = 'rechenzeit_max';

create schema pruefstand;
create table pruefstand.protokoll (nr serial primary key, schritt text not null, ergebnis jsonb);

-- Zwischenspeicher der Bilanz überwachen: Bei jeder Benutzung wird zusätzlich frisch gerechnet. Weicht der gespeicherte
-- Wert ab, fehlt etwas in _basis_abdruck, und der Schritt endet mit dieser Fehlermeldung. basis.sh schaltet das wieder ab.
alter function public._basis(uuid) rename to _basis_echt;
create function public._basis(p_ort uuid) returns jsonb
language plpgsql stable set search_path to '' as $$
declare b jsonb := public._basis_echt(p_ort);
begin
  if b is distinct from public._basis_rechnen(p_ort) then
    raise exception 'Zwischenspeicher veraltet: In _basis_abdruck fehlt etwas, das sich gerade geändert hat.';
  end if;
  return b;
end $$;

-- Einen Spielzug ausführen und das Ergebnis festhalten. Bei Spielzügen nur „ok“ oder die Fehlermeldung,
-- damit die Sollwerte nicht riesig werden; den vollen Stand halten warten() und Ansichten (p_voll) fest.
create function pruefstand.tun(p_name text, p_aufruf text, p_voll boolean default false) returns void
language plpgsql as $$
declare r jsonb;
begin
  begin
    execute 'select to_jsonb(' || p_aufruf || ')' into r;
    if not p_voll then r := '"ok"'; end if;
  exception when others then
    r := jsonb_build_object('fehler', sqlerrm);
  end;
  insert into pruefstand.protokoll (schritt, ergebnis) values (p_name, r);
end $$;

-- Zeit vergehen lassen: Alle Siedlungen des Spielers tun so, als wären sie zuletzt vor p_sek Sekunden berechnet worden
create function pruefstand.warten(p_sek float8) returns void
language plpgsql as $$
begin
  update public.spielstaende set echtzeit = echtzeit - make_interval(secs => p_sek) where spieler = auth.uid();
  perform pruefstand.tun('warten ' || p_sek || ' s', 'public.spiel_laden()', true);
end $$;

-- Rohstoffe direkt gutschreiben (Abkürzung, damit der Ablauf alle Themen erreicht)
create function pruefstand.geben(p_menge jsonb) returns void
language sql as $$
  update public.spielstaende s set vorrat = (
    select jsonb_object_agg(k, coalesce((s.vorrat->>k)::float8, 0) + coalesce((p_menge->>k)::float8, 0))
    from (select jsonb_object_keys(s.vorrat) k union select jsonb_object_keys(p_menge)) x)
  where s.user_id = public._ort();
$$;

-- Forschung direkt setzen (Abkürzung)
create function pruefstand.forschung(p_id text, p_stufe int) returns void
language sql as $$
  delete from public.forschungen where user_id = auth.uid() and forschung = p_id;
  insert into public.forschungen (user_id, forschung, stufe) values (auth.uid(), p_id, p_stufe);
$$;

-- Erste freie Kachel ohne Gebäude, Vorkommen und Weg (feste Reihenfolge)
create function pruefstand.frei() returns text
language sql as $$
  select q || ', ' || r from (
    select a.q, b.r from generate_series(-6, 6) a(q), generate_series(-6, 6) b(r)) k
  where public._feld_abstand(k.q, k.r) between 1 and (select ringe from public.spielstaende where user_id = public._ort())
    and not exists (select 1 from public.gebaeude g where g.user_id = public._ort() and g.q = k.q and g.r = k.r)
    and not exists (select 1 from public.vorkommen v where v.user_id = public._ort() and v.q = k.q and v.r = k.r)
    and not exists (select 1 from public.netz n where n.user_id = public._ort() and n.q = k.q and n.r = k.r and n.weg > 0)
  order by public._feld_abstand(k.q, k.r), k.q, k.r limit 1
$$;

-- Erstes freies Vorkommen eines Rohstoffs (sonst eine freie Kachel)
create function pruefstand.vorkommen(p_roh text) returns text
language sql as $$
  select coalesce((
    select v.q || ', ' || v.r from public.vorkommen v
    where v.user_id = public._ort() and v.rohstoff = p_roh
      and not exists (select 1 from public.gebaeude g where g.user_id = v.user_id and g.q = v.q and g.r = v.r)
    order by v.q, v.r limit 1), pruefstand.frei())
$$;

create function pruefstand.bauen(p_typ text, p_roh text default null) returns void
language sql as $$
  select pruefstand.tun('bauen ' || p_typ, format('public.spiel_bauen(%L, %s)', p_typ,
    case when p_roh is null then pruefstand.frei() else pruefstand.vorkommen(p_roh) end));
$$;

-- ID des ersten Gebäudes eines Typs in der gewählten Siedlung
create function pruefstand.gid(p_typ text) returns bigint
language sql as $$
  select id from public.gebaeude where user_id = public._ort() and typ = p_typ order by id limit 1
$$;

create function pruefstand.ausbauen(p_typ text) returns void
language sql as $$
  select pruefstand.tun('ausbauen ' || p_typ, format('public.spiel_ausbauen(%s)', coalesce(pruefstand.gid(p_typ), -1)));
$$;

-- Kontinent-Feld, das an erkundetes Gebiet grenzt (Ziel für einen Trupp)
create function pruefstand.expeditionsziel() returns text
language sql as $$
  select split_part(f, ',', 1) || ', ' || split_part(f, ',', 2)
  from unnest(public._kontinent_felder(auth.uid())) f
  where not public._kontinent_bekannt(public._ort(), split_part(f, ',', 1)::int, split_part(f, ',', 2)::int)
    and exists (select 1 from (values (1,0),(-1,0),(0,1),(0,-1),(1,-1),(-1,1)) d(dx, dy)
      where public._kontinent_bekannt(public._ort(), split_part(f, ',', 1)::int + d.dx, split_part(f, ',', 2)::int + d.dy))
  order by split_part(f, ',', 1)::int, split_part(f, ',', 2)::int limit 1
$$;

-- Dasselbe auf einem anderen Kontinent, mit seiner Nummer dahinter (für die Landefähre)
create function pruefstand.expeditionsziel_auf(p_nr int) returns text
language sql as $$
  select replace(f, ',', ', ') || ', ' || p_nr
  from unnest(public._kontinent_felder(auth.uid(), p_nr)) f
  where not public._kontinent_bekannt(auth.uid(), split_part(f, ',', 1)::int, split_part(f, ',', 2)::int, p_nr)
    and exists (select 1 from (values (1,0),(-1,0),(0,1),(0,-1),(1,-1),(-1,1)) d(dx, dy)
      where public._kontinent_bekannt(auth.uid(), split_part(f, ',', 1)::int + d.dx, split_part(f, ',', 2)::int + d.dy, p_nr))
  order by split_part(f, ',', 1)::int, split_part(f, ',', 2)::int limit 1
$$;

-- Trupp zu einem Feld mit Höhle bringen (Abkürzung): p_alt = Reise von früher, die Höhle wurde übersprungen,
-- sonst steht der Trupp gerade davor. Gibt „x, y, nr“ zurück, wie es die Spielzüge brauchen.
create function pruefstand.hoehle(p_alt boolean) returns text
language plpgsql as $$
declare u uuid := auth.uid(); o uuid := public._expeditionsort(auth.uid()); fx int; fy int; t bigint; z float8;
begin
  select split_part(f, ',', 1)::int, split_part(f, ',', 2)::int into fx, fy from unnest(public._kontinent_felder(u)) f
    where not public._kontinent_bekannt(u, split_part(f, ',', 1)::int, split_part(f, ',', 2)::int)
      and public._kontinent_hoehle(public._kontinent_seed(u, 0), split_part(f, ',', 1)::int, split_part(f, ',', 2)::int) is not null
    order by 1, 2 limit 1;
  select spielzeit into z from public.spielstaende where user_id = o;
  insert into public.trupps (user_id, fertig, kosten) values (u, z - 10, '{}') returning id into t;
  insert into public.expeditionen (user_id, trupp_id, x, y, start, ende, ergebnis, kosten, abgeschlossen, bericht)
    values (u, t, fx, fy, z - 90000, case when p_alt then z - 1 else z + 5000 end, 'gut', '{}', p_alt, case when p_alt then 'früher' end);
  if p_alt then insert into public.kontinent_erkundet (user_id, x, y) values (u, fx, fy); end if;
  return fx || ', ' || fy || ', 0';
end $$;

-- Was sich durch eine Höhle ändert: offen, Zahl der Trupps, Vorrat der Rohstoffe aus Höhlen, letzter Bericht
create function pruefstand.hoehle_stand(p_feld text) returns jsonb
language sql as $$
  select jsonb_build_object(
    'offen', public._hoehle_offen(auth.uid(), 0, split_part(p_feld, ',', 1)::int, split_part(p_feld, ',', 2)::int),
    'trupps', (select count(*) from public.trupps where user_id = auth.uid()),
    'rohstoffe', (select floor(sum((s.vorrat->>r)::float8)) from public.spielstaende s, jsonb_array_elements_text(public._kontinent_regel('hoehle_rohstoffe')) r
                  where s.user_id = public._expeditionsort(auth.uid())),
    'bericht', (select bericht from public.expeditionen where user_id = auth.uid() and abgeschlossen order by id desc limit 1))
$$;

-- Alle Kacheln der Siedlung als Liste {q, r} (für Trassen überall)
create function pruefstand.alle_kacheln() returns jsonb
language sql as $$
  select jsonb_agg(jsonb_build_object('q', q, 'r', r) order by d, q, r) from (
    select a.q, b.r, public._feld_abstand(a.q, b.r) d from generate_series(-6, 6) a(q), generate_series(-6, 6) b(r)) k
  where k.d between 1 and (select ringe from public.spielstaende where user_id = public._ort())
$$;

-- Erste Kachel in der Siedlung, die noch nicht erkundet ist
create function pruefstand.unbekannt() returns text
language sql as $$
  select coalesce((select q || ', ' || r from (
    select a.q, b.r from generate_series(-6, 6) a(q), generate_series(-6, 6) b(r)) k
  where public._feld_abstand(k.q, k.r) <= (select ringe from public.spielstaende where user_id = public._ort())
    and not public._kachel_bekannt(public._ort(), k.q, k.r)
    and not exists (select 1 from public.erkundungen e where e.user_id = public._ort() and e.q = k.q and e.r = k.r)
  order by public._feld_abstand(k.q, k.r), k.q, k.r limit 1), '0, 0')
$$;

-- Einen Siedlungsplatz auf dem Kontinent als erkundet eintragen (Abkürzung) und zurückgeben
create function pruefstand.siedlungsplatz() returns text
language plpgsql as $$
declare x int; y int;
begin
  select split_part(f, ',', 1)::int, split_part(f, ',', 2)::int into x, y
  from unnest(public._kontinent_felder(auth.uid())) f
  where public._siedlungsplatz(public._kontinent_seed(auth.uid()), split_part(f, ',', 1)::int, split_part(f, ',', 2)::int)
    and not exists (select 1 from unnest(public._siedlungen(auth.uid())) o
      where public._feld_abstand(split_part(f, ',', 1)::int - (public._ort_lage(o))[1],
                                 split_part(f, ',', 2)::int - (public._ort_lage(o))[2]) < 2)
  order by split_part(f, ',', 1)::int, split_part(f, ',', 2)::int limit 1;
  if x is null then return '0, 0'; end if;
  if not public._kontinent_bekannt(public._ort(), x, y) then
    insert into public.kontinent_erkundet (user_id, x, y) values (auth.uid(), x, y);
  end if;
  return x || ', ' || y;
end $$;
