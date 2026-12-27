-- Höhlen selbst erkunden (Go von Lutz, 27.12.2026): Höhlen bleiben offen, bis sie jemand untersucht, und sind auf der
-- Kontinentkarte markiert. Man kann sie als 2D-Spiel selbst erkunden oder wie bisher würfeln lassen. Auch früher
-- übersprungene Höhlen sind wieder offen: Sie ergeben sich aus den gespeicherten Reisen, kein Spielstand wird geändert.
-- Erzeugt mit werkzeuge/migration_erzeugen.py aus den Modul-Dateien, die Tabelle hoehlen von Hand ergänzt.

-- Höhlen, aus denen selbst oder per Würfel etwas geholt wurde. Nur über Funktionen erreichbar (keine Zugriffsregel).
create table public.hoehlen (
  user_id uuid not null references public.spielstaende (user_id) on delete cascade,
  nr integer not null default 0,
  x integer not null,
  y integer not null,
  menge double precision not null,
  primary key (user_id, nr, x, y)
);
alter table public.hoehlen enable row level security;

CREATE OR REPLACE FUNCTION public._expeditionen_abschliessen(p_user uuid, p_zeit double precision)
 RETURNS void
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare e record; s text; gel text; h jsonb; txt text; m float8;
begin
  -- Reisen laufen in der Zeit der Siedlung mit dem Expeditionszentrum
  if p_user <> public._expeditionsort(public._spieler(p_user)) then return; end if;
  for e in select * from public.expeditionen where user_id = public._spieler(p_user) and not abgeschlossen and ende <= p_zeit + 1e-9
           order by ende, id loop
    s := public._kontinent_seed(p_user, e.nr);
    gel := public._kontinent_gelaende(s, e.x, e.y);
    h := public._kontinent_hoehle(s, e.x, e.y);
    if e.ergebnis = 'verloren' then
      delete from public.trupps where id = e.trupp_id;
      txt := case when e.entscheidung = 'untersuchen'
        then 'Der Trupp ist bei der Untersuchung der Höhle verschüttet worden. Das Feld bleibt im Nebel.'
        else 'Der Trupp ist nicht zurückgekehrt (Bodeneinbruch). Das Feld bleibt im Nebel.' end;
    else
      insert into public.kontinent_erkundet (user_id, nr, x, y) values (public._spieler(p_user), e.nr, e.x, e.y) on conflict do nothing;
      txt := case when e.ergebnis = 'spaet' then 'Der Trupp wurde aufgehalten und kam später zurück. ' else '' end
             || 'Feld erkundet: ' || gel || '.';
      if h is not null and e.entscheidung = 'untersuchen' then
        -- Selbst erkundet: Es gilt, was der Trupp in der Höhle gesammelt hat
        m := coalesce((select o.menge from public.hoehlen o where o.user_id = e.user_id and o.nr = e.nr and o.x = e.x and o.y = e.y),
                      (h->>'menge')::float8);
        perform public._gutschreiben(p_user, jsonb_build_object(h->>'rohstoff', m));
        txt := txt || ' Höhle untersucht: ' || replace(to_char(m::numeric, 'FM999,999'), ',', '.') || ' ' || (h->>'rohstoff') || ' mitgebracht.';
      elsif h is not null then
        txt := txt || ' Hier ist eine Höhle, sie bleibt offen.';
      end if;
      if public._siedlungsplatz(s, e.x, e.y) then txt := txt || ' Hier ist Platz für eine Siedlung.'; end if;
    end if;
    update public.expeditionen set abgeschlossen = true, bericht = txt where id = e.id;
  end loop;
end $function$;
revoke execute on function public._expeditionen_abschliessen(uuid,double precision) from public, anon, authenticated;

CREATE OR REPLACE FUNCTION public._hoehle_offen(p_spieler uuid, p_nr integer, p_x integer, p_y integer)
 RETURNS boolean
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
  -- Offene Höhle: Ein Trupp war auf dem Feld, hat sie aber nicht untersucht (gilt auch für Reisen von früher)
  select exists (select 1 from public.expeditionen e where e.user_id = p_spieler and e.nr = p_nr and e.x = p_x and e.y = p_y
                   and e.abgeschlossen and e.ergebnis <> 'verloren')
     and not exists (select 1 from public.expeditionen e where e.user_id = p_spieler and e.nr = p_nr and e.x = p_x and e.y = p_y
                   and e.abgeschlossen and e.ergebnis <> 'verloren' and e.entscheidung = 'untersuchen')
     and not exists (select 1 from public.hoehlen o where o.user_id = p_spieler and o.nr = p_nr and o.x = p_x and o.y = p_y)
     and public._kontinent_hoehle(public._kontinent_seed(p_spieler, p_nr), p_x, p_y) is not null
$function$;
revoke execute on function public._hoehle_offen(uuid,integer,integer,integer) from public, anon, authenticated;

CREATE OR REPLACE FUNCTION public._hoehle_selbst(p_seed text, p_x integer, p_y integer)
 RETURNS jsonb
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
  -- Was in der Höhle liegt, wenn man sie selbst erkundet. Der Plan der Höhle bekommt einen eigenen, abgeleiteten Seed.
  select public._kontinent_hoehle(p_seed, p_x, p_y) || jsonb_build_object(
    'seed', ('x' || left(public._seed_ableiten(p_seed, 'hoehle_plan', p_x, p_y), 7))::bit(28)::int,
    'menge', round(((public._kontinent_regel('hoehle_selbst_min'))::text::numeric
               + public._zufall(p_seed, 'hoehle_selbst', p_x, p_y)::numeric
               * ((public._kontinent_regel('hoehle_selbst_max'))::text::numeric - (public._kontinent_regel('hoehle_selbst_min'))::text::numeric)) / 10) * 10)
$function$;
revoke execute on function public._hoehle_selbst(text,integer,integer) from public, anon, authenticated;

CREATE OR REPLACE FUNCTION public._hoehle_zugang(p_ort uuid, p_nr integer, p_x integer, p_y integer)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE
 SET search_path TO ''
AS $function$
  -- Wer geht hinein? Der Trupp, der gerade vor der Höhle steht ({"reise": id}), sonst ein bereiter Trupp ({"trupp": id}).
  -- p_ort ist die Siedlung mit dem Expeditionszentrum
declare sp uuid := public._spieler(p_ort); zeit float8; k bigint;
begin
  select spielzeit into zeit from public.spielstaende where user_id = p_ort;
  select e.id into k from public.expeditionen e where e.user_id = sp and e.nr = p_nr and e.x = p_x and e.y = p_y
    and not e.abgeschlossen and e.entscheidung is null and zeit + 1e-9 >= public._reise_ankunft(e.start, e.x, e.y)
    and public._kontinent_hoehle(public._kontinent_seed(p_ort, p_nr), p_x, p_y) is not null;
  if k is not null then return jsonb_build_object('reise', k); end if;
  if not public._hoehle_offen(sp, p_nr, p_x, p_y) then raise exception 'Hier gibt es keine offene Höhle.'; end if;
  select t.id into k from public.trupps t where t.user_id = sp and t.nr = p_nr and t.fertig <= zeit + 1e-9 and t.flug_ende is null
    and not exists (select 1 from public.expeditionen e where e.trupp_id = t.id and not e.abgeschlossen)
    order by t.id limit 1;
  if k is null then raise exception 'Auf diesem Kontinent ist kein Trupp bereit.'; end if;
  return jsonb_build_object('trupp', k);
end $function$;
revoke execute on function public._hoehle_zugang(uuid,integer,integer,integer) from public, anon, authenticated;

CREATE OR REPLACE FUNCTION public.spiel_hoehle_betreten(p_x integer, p_y integer, p_nr integer DEFAULT 0)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
  -- Höhle selbst erkunden, Anfang: gibt Plan, Rohstoff und Menge an den Browser. Verändert noch nichts Bleibendes,
  -- wer das Spiel mittendrin schließt, kann von vorn anfangen.
declare u uuid := public._expeditionsort(public._spieler(public._ort())); z jsonb;
begin
  perform public._aktualisieren(u);
  z := public._hoehle_zugang(u, p_nr, p_x, p_y);
  -- Das Risiko in der Höhle ersetzt das normale Risiko der Reise (eine Verspätung bleibt)
  update public.expeditionen set ergebnis = 'gut' where id = (z->>'reise')::bigint and ergebnis = 'verloren';
  return public._hoehle_selbst(public._kontinent_seed(u, p_nr), p_x, p_y);
end $function$;
revoke execute on function public.spiel_hoehle_betreten(integer,integer,integer) from public, anon, authenticated;
grant execute on function public.spiel_hoehle_betreten(integer,integer,integer) to authenticated;

CREATE OR REPLACE FUNCTION public.spiel_hoehle_ende(p_x integer, p_y integer, p_nr integer, p_gut boolean, p_beute double precision)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
  -- Höhle selbst erkunden, Ende. Das Spiel läuft im Browser, der Server begrenzt die Beute auf das, was in der Höhle liegt.
  -- Ohne Beute oder nach einem Einsturz bleibt die Höhle offen.
declare u uuid := public._expeditionsort(public._spieler(public._ort())); sp uuid := public._spieler(public._ort()); z jsonb; h jsonb; m float8;
begin
  perform public._aktualisieren(u);
  z := public._hoehle_zugang(u, p_nr, p_x, p_y);
  h := public._hoehle_selbst(public._kontinent_seed(u, p_nr), p_x, p_y);
  m := floor(least((h->>'menge')::float8, greatest(0, coalesce(nullif(p_beute, 'NaN'), 0))));
  if not coalesce(p_gut, false) then
    if z ? 'reise' then
      -- Die Reise endet sofort, der Bericht kommt aus _expeditionen_abschliessen
      update public.expeditionen set entscheidung = 'untersuchen', ergebnis = 'verloren',
        ende = (select spielzeit from public.spielstaende where user_id = u) where id = (z->>'reise')::bigint;
      perform public._expeditionen_abschliessen(u, (select spielzeit from public.spielstaende where user_id = u));
    else
      delete from public.trupps where id = (z->>'trupp')::bigint;
    end if;
  elsif m > 0 then
    insert into public.hoehlen (user_id, nr, x, y, menge) values (sp, p_nr, p_x, p_y, m);
    if z ? 'reise' then
      -- Der Trupp bringt die Funde mit, wenn er zurückkommt
      update public.expeditionen set entscheidung = 'untersuchen' where id = (z->>'reise')::bigint;
    else
      perform public._gutschreiben(u, jsonb_build_object(h->>'rohstoff', m));
    end if;
  end if;
  return public._stand(public._ort());
end $function$;
revoke execute on function public.spiel_hoehle_ende(integer,integer,integer,boolean,double precision) from public, anon, authenticated;
grant execute on function public.spiel_hoehle_ende(integer,integer,integer,boolean,double precision) to authenticated;

CREATE OR REPLACE FUNCTION public.spiel_hoehle_wuerfeln(p_x integer, p_y integer, p_nr integer DEFAULT 0)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
  -- Offene Höhle überspringen: Ein bereiter Trupp geht hinein, der Zufall entscheidet mit denselben Werten wie auf einer Reise.
  -- hoehle_ergebnis im Stand sagt dem Browser, wie es ausging.
declare u uuid := public._expeditionsort(public._spieler(public._ort())); z jsonb; h jsonb; gut boolean;
begin
  perform public._aktualisieren(u);
  z := public._hoehle_zugang(u, p_nr, p_x, p_y);
  if z ? 'reise' then raise exception 'Der Trupp vor der Höhle wartet noch auf deine Entscheidung.'; end if;
  h := public._kontinent_hoehle(public._kontinent_seed(u, p_nr), p_x, p_y);
  gut := random() >= (public._kontinent_regel('hoehle_verlust'))::text::float8;
  if gut then
    insert into public.hoehlen (user_id, nr, x, y, menge) values (public._spieler(u), p_nr, p_x, p_y, (h->>'menge')::float8);
    perform public._gutschreiben(u, jsonb_build_object(h->>'rohstoff', (h->>'menge')::float8));
  else
    delete from public.trupps where id = (z->>'trupp')::bigint;
  end if;
  return public._stand(public._ort()) || jsonb_build_object('hoehle_ergebnis', h || jsonb_build_object('gut', gut));
end $function$;
revoke execute on function public.spiel_hoehle_wuerfeln(integer,integer,integer) from public, anon, authenticated;
grant execute on function public.spiel_hoehle_wuerfeln(integer,integer,integer) to authenticated;

CREATE OR REPLACE FUNCTION public.spiel_kontinent(p_nr integer DEFAULT 0)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare u uuid := auth.uid();  /* Spieler: der Kontinent gehört ihm */ s text; rad int := (public._kontinent_regel('form_radius'))::text::int; fe text[]; zo text;
begin
  perform public._alle_aktualisieren(u);
  insert into public.orte (user_id) values (u) on conflict (user_id) do nothing;
  if not public._planet_entdeckt(u, p_nr) then raise exception 'Dieser Kontinent ist noch nicht entdeckt.'; end if;
  s := public._kontinent_seed(u, p_nr);
  fe := public._kontinent_felder(u, p_nr);
  zo := public._planet_zone(u, p_nr);
  return jsonb_build_object(
    'radius', rad, 'nr', p_nr, 'zone', coalesce(zo, public._planet_regel('start_zone')->>0), 'groesse', public._planet_groesse(u, p_nr),
    'kapazitaet', public._planet_kapazitaet(u, p_nr),
    'siedlungen', (select count(*) from unnest(public._siedlungen(u)) o where public._ort_nr(o) = p_nr),
    'kacheln', public._kacheln_genutzt(u, p_nr),
    'felder', (select jsonb_agg(jsonb_build_object('x', a.x, 'y', b.y, 'bekannt', k.bekannt,
                 'gelaende', case when k.bekannt then public._kontinent_gelaende(s, a.x, b.y) end,
                 'siedlung', (select coalesce((select si.name from public.siedlungen si where si.id = o), 'Hauptsiedlung')
                   from unnest(public._siedlungen(u)) o where public._ort_nr(o) = p_nr and public._ort_lage(o) = array[a.x, b.y] limit 1),
                 'ort', (select o from unnest(public._siedlungen(u)) o where public._ort_nr(o) = p_nr and public._ort_lage(o) = array[a.x, b.y] limit 1),
                 'platz', k.bekannt and public._gruenden_sperre(u, a.x, b.y, p_nr) is null,
                 -- Höhle, die noch niemand untersucht hat
                 'hoehle', k.bekannt and public._hoehle_offen(u, p_nr, a.x, b.y),
                 'reich', case when k.bekannt then public._kontinent_lage(s, a.x, b.y, zo) end,
                 -- erreichbar: im Nebel und grenzt an ein bekanntes Feld
                 'reise', case when not k.bekannt and exists (
                     select 1 from (values (1,0),(-1,0),(0,1),(0,-1),(1,-1),(-1,1)) d(dx, dy)
                     where public._kontinent_bekannt(u, a.x + d.dx, b.y + d.dy, p_nr)) then public._reise(a.x, b.y) end)
                 order by a.x, b.y)
               from generate_series(-rad, rad) a(x), generate_series(-rad, rad) b(y)
               cross join lateral (select public._kontinent_bekannt(u, a.x, b.y, p_nr) as bekannt) k
               where (a.x || ',' || b.y) = any(fe)));
end $function$;
revoke execute on function public.spiel_kontinent(integer) from public, anon, authenticated;
grant execute on function public.spiel_kontinent(integer) to authenticated;

insert into public.regeln (bereich, name, modul, wert, beschreibung) values
  ('kontinent', 'hoehle_selbst_max', 'kontinent', '1500', '❓ und so viel höchstens')
  on conflict (bereich, name) do update
  set modul = excluded.modul, wert = excluded.wert, beschreibung = excluded.beschreibung;

insert into public.regeln (bereich, name, modul, wert, beschreibung) values
  ('kontinent', 'hoehle_selbst_min', 'kontinent', '1000', '❓ Höhle selbst erkunden: so viel liegt mindestens darin (wie in der Probe-Höhle)')
  on conflict (bereich, name) do update
  set modul = excluded.modul, wert = excluded.wert, beschreibung = excluded.beschreibung;
