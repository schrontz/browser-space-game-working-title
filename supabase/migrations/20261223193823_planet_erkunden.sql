-- Planeten-Ebene, Schritte 3 bis 5 (docs/planet.md): Startrampe und Satellit, der den Planeten von Süd nach Nord aufdeckt,
-- Landefähre für Trupps und Siedlerkapseln, Siedlungen auf neuen Kontinenten mit Kontingent und Kapazität.
-- Trupps, Expeditionen, Kapseln, erkundete Felder und Siedlungen merken sich dafür ihren Kontinent in der Spalte nr.
-- Alle bestehenden Zeilen bekommen nr 0 (Startkontinent), an laufenden Spielständen ändert sich sonst nichts.
-- Erzeugt mit werkzeuge/migration_erzeugen.py aus den Modul-Dateien, Tabellen und Grunddaten von Hand.

-- Funktionen rufen sich gegenseitig auf, darum prüft Postgres sie erst beim ersten Aufruf
set check_function_bodies = off;

alter table public.kontinent_erkundet add column nr integer default 0 not null;
alter table public.kontinent_erkundet drop constraint kontinent_erkundet_pkey;
alter table public.kontinent_erkundet add constraint kontinent_erkundet_pkey primary key (user_id, nr, x, y);
alter table public.expeditionen add column nr integer default 0 not null;
alter table public.trupps add column nr integer default 0 not null, add column flug_start double precision, add column flug_ende double precision;
alter table public.kapseln add column nr integer default 0 not null;
alter table public.siedlungen add column nr integer default 0 not null;
alter table public.siedlungen drop constraint siedlungen_user_id_x_y_key;
alter table public.siedlungen add constraint siedlungen_user_id_nr_x_y_key unique (user_id, nr, x, y);

-- Der Satellit eines Spielers: fertig = Ende der Bauzeit, zeit = bis hierhin gerechnet (null = noch im Bau),
-- fortschritt = Anteil des Planeten, der aufgedeckt ist (0 bis 1)
create table public.satelliten (
    user_id uuid NOT NULL,
    fertig double precision NOT NULL,
    zeit double precision,
    fortschritt double precision DEFAULT 0 NOT NULL
);

-- Was der Satellit findet: Kontinent nr ist entdeckt, sobald sein Fortschritt „ab“ erreicht
create table public.planet_funde (
    user_id uuid NOT NULL,
    nr integer NOT NULL,
    zone text NOT NULL,
    groesse text NOT NULL,
    ab double precision NOT NULL
);

ALTER TABLE ONLY public.planet_funde
    ADD CONSTRAINT planet_funde_pkey PRIMARY KEY (user_id, nr);

ALTER TABLE ONLY public.satelliten
    ADD CONSTRAINT satelliten_pkey PRIMARY KEY (user_id);

ALTER TABLE ONLY public.planet_funde
    ADD CONSTRAINT planet_funde_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.spielstaende(user_id) ON DELETE CASCADE;

ALTER TABLE ONLY public.satelliten
    ADD CONSTRAINT satelliten_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.spielstaende(user_id) ON DELETE CASCADE;

ALTER TABLE public.planet_funde ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.satelliten ENABLE ROW LEVEL SECURITY;

drop function public._gruenden_sperre(uuid,integer,integer);

drop function public._kacheln_genutzt(uuid);

drop function public._kontinent_bekannt(uuid,integer,integer);

drop function public._kontinent_felder(uuid);

drop function public._kontinent_form(text,integer);

drop function public._kontinent_lage(text,integer,integer);

drop function public._kontinent_seed(uuid);

drop function public.spiel_expedition(integer,integer);

drop function public.spiel_kapsel_senden(integer,integer);

drop function public.spiel_kontinent();

CREATE OR REPLACE FUNCTION public._ereignis_planeten(p_user uuid, p_zeit double precision, p_bilanz jsonb)
 RETURNS double precision
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
  -- Raumfahrt: Satellit fertig gebaut oder Landefähre angekommen (in der Zeit der Siedlung mit der Startrampe)
  select least((select fertig from public.satelliten where user_id = sp and zeit is null),
               (select min(flug_ende) from public.trupps where user_id = sp and flug_ende is not null))
  from (select public._spieler(p_user) as sp) x where p_user = public._rampe_ort(sp)
$function$;
revoke execute on function public._ereignis_planeten(uuid,double precision,jsonb) from public, anon, authenticated;

CREATE OR REPLACE FUNCTION public._ereignisse_abschliessen(p_user uuid, p_zeit double precision, p_bis double precision)
 RETURNS void
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
  -- Kern: alle fälligen Ereignisse bis p_zeit abschließen. Neues Modul: eine Zeile ergänzen (Reihenfolge zählt).
begin
  perform public._planeten_abschliessen(p_user, p_zeit);  -- zuerst: Der Satellit rechnet mit der bisherigen Stufe der Fernerkundung
  perform public._auftraege_abschliessen(p_user, p_zeit);
  perform public._forschung_abschliessen(p_user, p_zeit);
  perform public._erkundung_abschliessen(p_user, p_zeit);
  perform public._expeditionen_abschliessen(p_user, p_zeit);
  perform public._kapseln_abschliessen(p_user, p_zeit, p_bis);
  perform public._transporte_abschliessen(p_user, p_zeit);
end $function$;
revoke execute on function public._ereignisse_abschliessen(uuid,double precision,double precision) from public, anon, authenticated;

CREATE OR REPLACE FUNCTION public._expedition_stand(p_user uuid)
 RETURNS jsonb
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
  select jsonb_build_object(
    'zentrum', public._zentrum_stufe(p_user),
    'trupps_max', least(5, public._zentrum_stufe(p_user) * (public._kontinent_regel('trupps_je_stufe'))::text::int),
    'trupp_kosten', public._kontinent_regel('trupp_kosten'),
    'trupp_ausbildung', public._kontinent_regel('trupp_ausbildung'),
    'hoehle_verlust', public._kontinent_regel('hoehle_verlust'),
    'hoehle_menge', jsonb_build_array(public._kontinent_regel('hoehle_menge_min'), public._kontinent_regel('hoehle_menge_max')),
    'kapsel_frei', public._forschung_stufe(p_user, 'K5') >= 1,
    'kapsel_kosten', public._kapsel_kosten(public._spieler(p_user)),
    'kapsel_bauzeit', public._kontinent_regel('kapsel_bauzeit'),
    'siedlungen_max', public._planet_siedlungen_max(public._spieler(p_user)),
    'kapseln', coalesce((select jsonb_agg(jsonb_build_object('id', k.id, 'fertig', k.fertig, 'nr', k.nr, 'x', k.x, 'y', k.y,
        'start', k.start, 'ende', k.ende) order by k.id) from public.kapseln k where k.user_id = public._spieler(p_user)), '[]'),
    'trupps', coalesce((select jsonb_agg(jsonb_build_object('id', t.id, 'fertig', t.fertig, 'nr', t.nr, 'flug_ende', t.flug_ende,
        'unterwegs', exists (select 1 from public.expeditionen e where e.trupp_id = t.id and not e.abgeschlossen))
        order by t.id) from public.trupps t where t.user_id = public._spieler(p_user)), '[]'),
    'reisen', coalesce((select jsonb_agg(jsonb_build_object('id', e.id, 'nr', e.nr, 'x', e.x, 'y', e.y, 'start', e.start, 'ende', e.ende,
          'trupp_id', e.trupp_id, 'ankunft', public._reise_ankunft(e.start, e.x, e.y), 'entscheidung', e.entscheidung,
          -- Höhle erst zeigen, wenn der Trupp angekommen ist (der Seed bleibt auf dem Server)
          'hoehle', st.spielzeit + 1e-9 >= public._reise_ankunft(e.start, e.x, e.y)
                    and public._kontinent_hoehle(public._kontinent_seed(p_user, e.nr), e.x, e.y) is not null)
        order by e.ende) from public.expeditionen e, public.spielstaende st
        where e.user_id = public._spieler(p_user) and not e.abgeschlossen
          and st.user_id = public._expeditionsort(public._spieler(p_user))), '[]'),
    'berichte', coalesce((select jsonb_agg(b) from (
        select jsonb_build_object('id', e.id, 'nr', e.nr, 'x', e.x, 'y', e.y, 'ende', e.ende, 'ergebnis', e.ergebnis, 'bericht', e.bericht) b
        from public.expeditionen e where e.user_id = public._spieler(p_user) and e.abgeschlossen order by e.ende desc, e.id desc limit 5) x), '[]'))
$function$;
revoke execute on function public._expedition_stand(uuid) from public, anon, authenticated;

CREATE OR REPLACE FUNCTION public._expeditionen_abschliessen(p_user uuid, p_zeit double precision)
 RETURNS void
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare e record; s text; gel text; h jsonb; txt text;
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
        perform public._gutschreiben(p_user, jsonb_build_object(h->>'rohstoff', (h->>'menge')::float8));
        txt := txt || ' Höhle untersucht: ' || replace(to_char((h->>'menge')::numeric, 'FM999,999'), ',', '.') || ' ' || (h->>'rohstoff') || ' mitgebracht.';
      elsif h is not null then
        txt := txt || ' Eine Höhle wurde nicht untersucht.';
      end if;
      if public._siedlungsplatz(s, e.x, e.y) then txt := txt || ' Hier ist Platz für eine Siedlung.'; end if;
    end if;
    update public.expeditionen set abgeschlossen = true, bericht = txt where id = e.id;
  end loop;
end $function$;
revoke execute on function public._expeditionen_abschliessen(uuid,double precision) from public, anon, authenticated;

CREATE OR REPLACE FUNCTION public._faehre_dauer(p_spieler uuid)
 RETURNS double precision
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
  -- Startvorbereitung und Flug zusammen; jede Stufe der Startrampe macht es 10 % schneller
  select (public._planet_regel('faehre_dauer'))::text::float8 * public._rampe_tempo(p_spieler)
$function$;
revoke execute on function public._faehre_dauer(uuid) from public, anon, authenticated;

CREATE OR REPLACE FUNCTION public._faehre_starten(p_spieler uuid)
 RETURNS void
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
begin
  -- Voraussetzungen und Kosten einer Landefähre, gleich für Trupps und Siedlerkapseln
  if public._forschung_stufe(p_spieler, 'R4') < 1 then raise exception 'Erst die Forschung Landefähre erforschen.'; end if;
  if public._rampe_stufe(p_spieler) < 1 then raise exception 'Erst eine Startrampe bauen.'; end if;
  perform public._bezahlen(public._rampe_ort(p_spieler), public._raumfahrt_kosten(p_spieler, 'faehre_kosten'));
end $function$;
revoke execute on function public._faehre_starten(uuid) from public, anon, authenticated;

CREATE OR REPLACE FUNCTION public._gruenden_sperre(p_spieler uuid, p_x integer, p_y integer, p_nr integer DEFAULT 0)
 RETURNS text
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
  select case
    when not public._kontinent_bekannt(p_spieler, p_x, p_y, p_nr) then 'Das Feld ist noch nicht erkundet.'
    -- Der Landeplatz eines anderen Kontinents ist immer ein Siedlungsplatz
    when not (p_nr > 0 and p_x = 0 and p_y = 0) and not public._siedlungsplatz(public._kontinent_seed(p_spieler, p_nr), p_x, p_y) then 'Hier ist kein Platz für eine Siedlung.'
    when exists (select 1 from unnest(public._siedlungen(p_spieler)) o
                 where public._ort_nr(o) = p_nr and public._feld_abstand(p_x - (public._ort_lage(o))[1], p_y - (public._ort_lage(o))[2]) < 2)
      then 'Zu nah an einer Siedlung (mindestens ein Feld Abstand).'
    when exists (select 1 from public.kapseln k where k.user_id = p_spieler and k.nr = p_nr and k.x = p_x and k.y = p_y)
      then 'Dorthin ist schon eine Kapsel unterwegs.'
  end
$function$;
revoke execute on function public._gruenden_sperre(uuid,integer,integer,integer) from public, anon, authenticated;

CREATE OR REPLACE FUNCTION public._kacheln_genutzt(p_spieler uuid, p_nr integer DEFAULT 0)
 RETURNS integer
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
  select coalesce((select sum(public._kacheln_bei(public._ringe_geplant(o))) from unnest(public._siedlungen(p_spieler)) o
                   where public._ort_nr(o) = p_nr and exists (select 1 from public.spielstaende s where s.user_id = o)), 0)::int
       + (select count(*) from public.kapseln k where k.user_id = p_spieler and k.nr = p_nr and k.ende is not null)::int
         * public._kacheln_bei(3)
$function$;
revoke execute on function public._kacheln_genutzt(uuid,integer) from public, anon, authenticated;

CREATE OR REPLACE FUNCTION public._kapseln_abschliessen(p_user uuid, p_zeit double precision, p_bis double precision)
 RETURNS void
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare k record; sp uuid := public._spieler(p_user); neu uuid; nr int; st record;
begin
  if p_user <> public._expeditionsort(sp) then return; end if;
  select * into st from public.spielstaende where user_id = p_user;
  for k in select * from public.kapseln where user_id = sp and ende is not null and ende <= p_zeit + 1e-9 order by ende, id loop
    nr := (select count(*) from public.siedlungen where user_id = sp) + 2;
    insert into public.siedlungen (user_id, nr, x, y, name) values (sp, k.nr, k.x, k.y, 'Siedlung ' || nr) returning id into neu;
    -- Uhr der neuen Siedlung läuft ab jetzt gleich mit den anderen
    insert into public.spielstaende (user_id, vorrat, spieler, spielzeit, echtzeit, zeitfaktor)
      values (neu, public._regel('startvorrat'), sp, p_bis, now(), st.zeitfaktor);
    insert into public.orte (user_id, seed, generator_version)
      select neu, public._seed_ableiten(case when k.nr = 0 then o.seed else public._kontinent_seed(sp, k.nr) end, 'siedlung', k.x, k.y), o.generator_version from public.orte o where o.user_id = sp;
    insert into public.gebaeude (user_id, typ, q, r, stufe) values (neu, 'arche', 0, 0, 1);
    perform public._vorkommen_verteilen(neu, 1, 3, (public._regel('vorkommen_start'))::text::int);
    -- Die Umgebung der neuen Siedlung ist bekannt
    insert into public.kontinent_erkundet (user_id, nr, x, y)
      select sp, k.nr, k.x + d.dx, k.y + d.dy from (values (0,0),(1,0),(-1,0),(0,1),(0,-1),(1,-1),(-1,1)) d(dx, dy)
      where ((k.x + d.dx) || ',' || (k.y + d.dy)) = any(public._kontinent_felder(sp, k.nr))
      on conflict do nothing;
    delete from public.kapseln where id = k.id;
  end loop;
end $function$;
revoke execute on function public._kapseln_abschliessen(uuid,double precision,double precision) from public, anon, authenticated;

CREATE OR REPLACE FUNCTION public._kontinent_bekannt(p_user uuid, p_x integer, p_y integer, p_nr integer DEFAULT 0)
 RETURNS boolean
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
  -- Zu Hause (nr 0) kennt man die Umgebung von Anfang an, auf anderen Kontinenten erst ab der Landung
  select (p_nr = 0 and public._feld_abstand(p_x, p_y) <= (public._kontinent_regel('bekannt_radius'))::text::int)
      or exists (select 1 from public.kontinent_erkundet k where k.user_id = public._spieler(p_user) and k.nr = p_nr and k.x = p_x and k.y = p_y)
$function$;
revoke execute on function public._kontinent_bekannt(uuid,integer,integer,integer) from public, anon, authenticated;

CREATE OR REPLACE FUNCTION public._kontinent_felder(p_spieler uuid, p_nr integer DEFAULT 0)
 RETURNS text[]
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
  select array(select distinct k from (
    select unnest(public._kontinent_form(public._kontinent_seed(p_spieler, p_nr),
      case when p_nr = 0 then (select o.generator_version from public.orte o where o.user_id = public._spieler(p_spieler)) else 2 end,
      (public._planet_regel('felder')->>public._planet_groesse(p_spieler, p_nr))::int)) k
    union all select e.x || ',' || e.y from public.kontinent_erkundet e where e.user_id = public._spieler(p_spieler) and e.nr = p_nr
    union all select s.x || ',' || s.y from public.siedlungen s where s.user_id = public._spieler(p_spieler) and s.nr = p_nr
    union all select k.x || ',' || k.y from public.kapseln k where k.user_id = public._spieler(p_spieler) and k.nr = p_nr and k.x is not null
    union all select x.x || ',' || x.y from public.expeditionen x where x.user_id = public._spieler(p_spieler) and x.nr = p_nr and not x.abgeschlossen) z)
$function$;
revoke execute on function public._kontinent_felder(uuid,integer) from public, anon, authenticated;

CREATE OR REPLACE FUNCTION public._kontinent_form(p_seed text, p_version integer, p_felder integer DEFAULT NULL::integer)
 RETURNS text[]
 LANGUAGE plpgsql
 STABLE
 SET search_path TO ''
AS $function$
declare
  rad int; win float8; str float8; s float8; a float8; b float8; x int; y int;
  px float8; py float8; u float8; v float8; m float8; rausch float8;
  drin text[] := '{}'; ergebnis text[]; rand text[]; neu text[];
begin
  if coalesce(p_version, 1) < 2 then
    rad := (public._kontinent_regel('radius'))::text::int;
    return array(select a2.x || ',' || b2.y from generate_series(-rad, rad) a2(x), generate_series(-rad, rad) b2(y)
                 where public._feld_abstand(a2.x, b2.y) <= rad);
  end if;
  rad := (public._kontinent_regel('form_radius'))::text::int;
  win := pi() * public._zufall(p_seed, 'form_winkel', 0, 0);
  str := (public._kontinent_regel('form_streckung_min'))::text::float8 + public._zufall(p_seed, 'form_streckung', 0, 0)
         * ((public._kontinent_regel('form_streckung_max'))::text::float8 - (public._kontinent_regel('form_streckung_min'))::text::float8);
  -- Ellipse mit der Fläche von etwa form_felder Feldern (ein Feld = 3·√3/2 Flächeneinheiten)
  s := sqrt(coalesce(p_felder, (public._kontinent_regel('form_felder'))::text::int)::float8 * 3 * sqrt(3) / 2 / pi());
  a := s * sqrt(str); b := s / sqrt(str);
  for x in -rad..rad loop
    for y in -rad..rad loop
      continue when public._feld_abstand(x, y) > rad;
      px := sqrt(3) * (x + y / 2.0); py := 1.5 * y;
      u := px * cos(win) + py * sin(win); v := -px * sin(win) + py * cos(win);
      m := sqrt((u / a) ^ 2 + (v / b) ^ 2);
      -- Küste: geglätteter Zufall (eigenes Feld doppelt, sechs Nachbarn einfach), um 0,5
      select (2 * public._zufall(p_seed, 'form', x, y) + sum(public._zufall(p_seed, 'form', x + d.dx, y + d.dy))) / 8
        into rausch from (values (1,0),(-1,0),(0,1),(0,-1),(1,-1),(-1,1)) d(dx, dy);
      if public._feld_abstand(x, y) <= 1 or m + (public._kontinent_regel('form_kueste'))::text::float8 * (rausch - 0.5) <= 1 then
        drin := drin || (x || ',' || y);
      end if;
    end loop;
  end loop;
  -- Nur was mit der Mitte zusammenhängt (keine Inseln)
  ergebnis := array['0,0']; rand := ergebnis;
  loop
    neu := array(select distinct (split_part(r, ',', 1)::int + d.dx) || ',' || (split_part(r, ',', 2)::int + d.dy)
                 from unnest(rand) r, (values (1,0),(-1,0),(0,1),(0,-1),(1,-1),(-1,1)) d(dx, dy));
    neu := array(select n from unnest(neu) n where n = any(drin) and not n = any(ergebnis));
    exit when cardinality(neu) = 0;
    ergebnis := ergebnis || neu; rand := neu;
  end loop;
  return ergebnis;
end $function$;
revoke execute on function public._kontinent_form(text,integer,integer) from public, anon, authenticated;

CREATE OR REPLACE FUNCTION public._kontinent_lage(p_seed text, p_x integer, p_y integer, p_zone text DEFAULT NULL::text)
 RETURNS text
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
  select case when (p_x <> 0 or p_y <> 0)
      and public._zufall(p_seed, 'lage', p_x, p_y) < (public._kontinent_regel('lage_anteil'))::text::float8
    then r.liste->>floor(public._zufall(p_seed, 'lage_rohstoff', p_x, p_y) * jsonb_array_length(r.liste))::int end
  from (select case when jsonb_array_length(public._planet_regel('zonen_staerken')->p_zone) > 0
               and public._zufall(p_seed, 'lage_staerke', p_x, p_y) < (public._planet_regel('staerke_anteil'))::text::float8
             -- Klimazone: ihre starken Rohstoffe liegen hier öfter (nur auf entdeckten Kontinenten, p_zone ist sonst leer)
             then public._planet_regel('zonen_staerken')->p_zone
             else public._kontinent_regel('lage_rohstoffe') end as liste) r
$function$;
revoke execute on function public._kontinent_lage(text,integer,integer,text) from public, anon, authenticated;

CREATE OR REPLACE FUNCTION public._kontinent_seed(p_user uuid, p_nr integer DEFAULT 0)
 RETURNS text
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
  -- nr 0 = Startkontinent, die anderen Kontinente leiten sich vom Planeten ab
  select case when p_nr = 0 then public._seed_ableiten(o.seed, 'kontinent', 0, 0)
    else public._seed_ableiten(public._planet_seed(p_user), 'kontinent', p_nr) end from public.orte o where o.user_id = public._spieler(p_user)
$function$;
revoke execute on function public._kontinent_seed(uuid,integer) from public, anon, authenticated;

CREATE OR REPLACE FUNCTION public._naechstes_ereignis(p_user uuid, p_zeit double precision, p_bilanz jsonb)
 RETURNS double precision
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
  -- Kern: frühestes Ereignis aller Module (null = keins). Neues Modul: eine Zeile ergänzen.
  select least(
    public._ereignis_gebaeude(p_user, p_zeit, p_bilanz),
    public._ereignis_forschung(p_user, p_zeit, p_bilanz),
    public._ereignis_erkundung(p_user, p_zeit, p_bilanz),
    public._ereignis_kontinent(p_user, p_zeit, p_bilanz),
    public._ereignis_siedlungen(p_user, p_zeit, p_bilanz),
    public._ereignis_logistik(p_user, p_zeit, p_bilanz),
    public._ereignis_planeten(p_user, p_zeit, p_bilanz))
$function$;
revoke execute on function public._naechstes_ereignis(uuid,double precision,jsonb) from public, anon, authenticated;

CREATE OR REPLACE FUNCTION public._ort_nr(p_ort uuid)
 RETURNS integer
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
  -- Kontinent, auf dem die Siedlung liegt (0 = Startkontinent)
  select coalesce((select s.nr from public.siedlungen s where s.id = p_ort), 0)
$function$;
revoke execute on function public._ort_nr(uuid) from public, anon, authenticated;

CREATE OR REPLACE FUNCTION public._ort_reich(p_ort uuid)
 RETURNS text
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
  select public._kontinent_lage(public._kontinent_seed(p_ort, public._ort_nr(p_ort)), (public._ort_lage(p_ort))[1], (public._ort_lage(p_ort))[2],
    public._planet_zone(p_ort, public._ort_nr(p_ort)))
$function$;
revoke execute on function public._ort_reich(uuid) from public, anon, authenticated;

CREATE OR REPLACE FUNCTION public._planet_entdeckt(p_user uuid, p_nr integer)
 RETURNS boolean
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
  -- Am Anfang kennt man nur den Startkontinent, die übrigen deckt der Satellit nacheinander auf
  select coalesce(p_nr = 0 or exists (select 1 from public.planet_funde f join public.satelliten s on s.user_id = f.user_id
                                      where f.user_id = public._spieler(p_user) and f.nr = p_nr and s.fortschritt + 1e-9 >= f.ab), false)
$function$;
revoke execute on function public._planet_entdeckt(uuid,integer) from public, anon, authenticated;

CREATE OR REPLACE FUNCTION public._planet_felder(p_user uuid, p_nr integer)
 RETURNS jsonb
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
  -- Umriss eines Kontinents als Sechseck-Felder, dieselben wie auf der Kontinentkarte,
  -- mit Gelände nur dort, wo man es kennt.
  select jsonb_agg(jsonb_build_object('x', a.x, 'y', a.y, 'gelaende',
           case when public._kontinent_bekannt(p_user, a.x, a.y, p_nr)
             then public._kontinent_gelaende(public._kontinent_seed(p_user, p_nr), a.x, a.y) end) order by a.x, a.y)
  from (select split_part(f, ',', 1)::int x, split_part(f, ',', 2)::int y
        from unnest(public._kontinent_felder(p_user, p_nr)) f) a
$function$;
revoke execute on function public._planet_felder(uuid,integer) from public, anon, authenticated;

CREATE OR REPLACE FUNCTION public._planet_groesse(p_user uuid, p_nr integer)
 RETURNS text
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
  select case when p_nr = 0 then 'groß' else (select f.groesse from public.planet_funde f where f.user_id = public._spieler(p_user) and f.nr = p_nr) end
$function$;
revoke execute on function public._planet_groesse(uuid,integer) from public, anon, authenticated;

CREATE OR REPLACE FUNCTION public._planet_kapazitaet(p_spieler uuid, p_nr integer)
 RETURNS jsonb
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
  -- Höchstzahl an Siedlungen und Kachelvorrat eines Kontinents
  select case when p_nr = 0 then jsonb_build_object('siedlungen', public._kontinent_regel('siedlungen_max'), 'kacheln', public._kontinent_regel('kacheln_max'))
    else public._planet_regel('kapazitaet')->public._planet_groesse(p_spieler, p_nr) end
$function$;
revoke execute on function public._planet_kapazitaet(uuid,integer) from public, anon, authenticated;

CREATE OR REPLACE FUNCTION public._planet_siedlungen_max(p_spieler uuid)
 RETURNS integer
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
  -- Gesamtkontingent des Planeten: das des Startkontinents und eine Siedlung je entdecktem weiteren Kontinent
  select (public._kontinent_regel('siedlungen_max'))::text::int
       + (select count(*) from public.planet_funde f where f.user_id = p_spieler and public._planet_entdeckt(p_spieler, f.nr))::int
$function$;
revoke execute on function public._planet_siedlungen_max(uuid) from public, anon, authenticated;

CREATE OR REPLACE FUNCTION public._planet_zone(p_user uuid, p_nr integer)
 RETURNS text
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
  -- Zone eines anderen Kontinents. Beim Startkontinent leer: Dort bleibt alles, wie es ist
  select f.zone from public.planet_funde f where f.user_id = public._spieler(p_user) and f.nr = p_nr
$function$;
revoke execute on function public._planet_zone(uuid,integer) from public, anon, authenticated;

CREATE OR REPLACE FUNCTION public._planeten_abschliessen(p_user uuid, p_zeit double precision)
 RETURNS void
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare sp uuid := public._spieler(p_user); s record; t record;
begin
  if p_user <> public._rampe_ort(sp) then return; end if;
  select * into s from public.satelliten where user_id = sp;
  if found then
    if s.zeit is null and s.fertig <= p_zeit + 1e-9 then
      -- Satellit startet: Ab jetzt steht fest, wann er welchen Kontinent findet (von Süd nach Nord, Mitte des Kontinents)
      s.zeit := s.fertig;
      insert into public.planet_funde (user_id, nr, zone, groesse, ab)
        select sp, k.nr, k.zone, k.groesse, (k.breite + 90) / 180
        from public._planet_kontinente(public._planet_seed(sp)) k where k.nr > 0 on conflict do nothing;
    end if;
    if s.zeit is not null and s.fortschritt < 1 then
      update public.satelliten set zeit = greatest(p_zeit, s.zeit),
        fortschritt = least(1, s.fortschritt + greatest(0, p_zeit - s.zeit) / public._satellit_dauer(sp)) where user_id = sp;
    end if;
  end if;
  for t in select * from public.trupps where user_id = sp and flug_ende <= p_zeit + 1e-9 loop
    -- Gelandet: Der Landeplatz ist die Mitte des Kontinents, seine Umgebung ist bekannt
    insert into public.kontinent_erkundet (user_id, nr, x, y)
      select sp, t.nr, d.dx, d.dy from (values (0,0),(1,0),(-1,0),(0,1),(0,-1),(1,-1),(-1,1)) d(dx, dy) on conflict do nothing;
    update public.trupps set flug_start = null, flug_ende = null where id = t.id;
  end loop;
end $function$;
revoke execute on function public._planeten_abschliessen(uuid,double precision) from public, anon, authenticated;

CREATE OR REPLACE FUNCTION public._rampe_ort(p_spieler uuid)
 RETURNS uuid
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
  -- Siedlung mit der Startrampe (ohne Startrampe die Hauptsiedlung)
  select coalesce((select g.user_id from public.gebaeude g
                   where g.user_id = any(public._siedlungen(p_spieler)) and g.typ = 'startrampe' limit 1), p_spieler)
$function$;
revoke execute on function public._rampe_ort(uuid) from public, anon, authenticated;

CREATE OR REPLACE FUNCTION public._rampe_stufe(p_spieler uuid)
 RETURNS integer
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
  select coalesce(max(stufe), 0) from public.gebaeude where user_id = any(public._siedlungen(p_spieler)) and typ = 'startrampe'
$function$;
revoke execute on function public._rampe_stufe(uuid) from public, anon, authenticated;

CREATE OR REPLACE FUNCTION public._rampe_tempo(p_spieler uuid)
 RETURNS double precision
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
  select power(1 - (public._planet_regel('rampe_bonus'))::text::float8, greatest(public._rampe_stufe(p_spieler), 1) - 1)
$function$;
revoke execute on function public._rampe_tempo(uuid) from public, anon, authenticated;

CREATE OR REPLACE FUNCTION public._raumfahrt_kosten(p_spieler uuid, p_regel text)
 RETURNS jsonb
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
  -- Kosten von Satellit oder Fähre; Triebwerke (R6) sparen Treibstoff
  select jsonb_object_agg(key, case when key = 'Treibstoff'
    then round(value::numeric * greatest(0, 1 - (public._planet_regel('triebwerke_bonus'))::text::numeric * public._forschung_stufe(p_spieler, 'R6')))
    else value::numeric end)
  from jsonb_each_text(public._planet_regel(p_regel))
$function$;
revoke execute on function public._raumfahrt_kosten(uuid,text) from public, anon, authenticated;

CREATE OR REPLACE FUNCTION public._ring_pruefen(p_ort uuid, p_neue_ringe integer)
 RETURNS void
 LANGUAGE plpgsql
 STABLE
 SET search_path TO ''
AS $function$
declare alt int := public._ringe_geplant(p_ort); frei int;
begin
  if p_neue_ringe <= alt then return; end if;
  frei := (public._planet_kapazitaet(public._spieler(p_ort), public._ort_nr(p_ort))->>'kacheln')::int
    - public._kacheln_genutzt(public._spieler(p_ort), public._ort_nr(p_ort));
  if public._kacheln_bei(p_neue_ringe) - public._kacheln_bei(alt) > frei then
    raise exception 'Der Kachelvorrat des Kontinents reicht nicht (noch % Kacheln frei, % nötig).',
      frei, public._kacheln_bei(p_neue_ringe) - public._kacheln_bei(alt);
  end if;
  if p_neue_ringe > (public._kontinent_regel('ringe_max'))::text::int then
    raise exception 'Eine Siedlung hat höchstens % Ringe.', public._kontinent_regel('ringe_max');
  end if;
end $function$;
revoke execute on function public._ring_pruefen(uuid,integer) from public, anon, authenticated;

CREATE OR REPLACE FUNCTION public._satellit_dauer(p_spieler uuid)
 RETURNS double precision
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
  -- So lange braucht der Satellit für den ganzen Planeten; Fernerkundung (R5) macht ihn schneller
  select (public._planet_regel('satellit_dauer'))::text::float8
         * power(1 - (public._planet_regel('fernerkundung_bonus'))::text::float8, public._forschung_stufe(p_spieler, 'R5'))
$function$;
revoke execute on function public._satellit_dauer(uuid) from public, anon, authenticated;

CREATE OR REPLACE FUNCTION public._stand_module(p_user uuid)
 RETURNS jsonb
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
  -- Kern: Abschnitte aller Module für den Browser. Neues Modul: eine Zeile ergänzen.
  select '{}'::jsonb
    || public._stand_gebaeude(p_user)
    || public._stand_welt(p_user)
    || public._stand_forschung(p_user)
    || public._stand_erkundung(p_user)
    || public._stand_kontinent(p_user)
    || public._stand_siedlungen(p_user)
    || public._stand_logistik(p_user)
    || public._stand_netz(p_user)
    || public._stand_planeten(p_user)
$function$;
revoke execute on function public._stand_module(uuid) from public, anon, authenticated;

CREATE OR REPLACE FUNCTION public._stand_planeten(p_user uuid)
 RETURNS jsonb
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
  -- Anzeige: Startrampe, Satellit, Landefähre und entdeckte Kontinente
  select jsonb_build_object('raumfahrt', jsonb_build_object(
    'rampe', public._rampe_stufe(sp), 'rampe_ort', public._rampe_ort(sp),
    'satellit_frei', public._forschung_stufe(sp, 'R3') >= 1, 'faehre_frei', public._forschung_stufe(sp, 'R4') >= 1,
    'satellit_kosten', public._raumfahrt_kosten(sp, 'satellit_kosten'),
    'satellit_bauzeit', (public._planet_regel('satellit_bauzeit'))::text::float8 * public._rampe_tempo(sp),
    'satellit_dauer', public._satellit_dauer(sp),
    'faehre_kosten', public._raumfahrt_kosten(sp, 'faehre_kosten'), 'faehre_dauer', public._faehre_dauer(sp),
    'satellit', (select jsonb_build_object('fertig', s.fertig, 'gestartet', s.zeit is not null, 'fortschritt', s.fortschritt)
                 from public.satelliten s where s.user_id = sp),
    'kontinente', coalesce((select jsonb_agg(jsonb_build_object('nr', f.nr, 'zone', f.zone, 'groesse', f.groesse,
        'gelandet', public._kontinent_bekannt(sp, 0, 0, f.nr)) order by f.nr)
      from public.planet_funde f where f.user_id = sp and public._planet_entdeckt(sp, f.nr)), '[]')))
  from (select public._spieler(p_user) as sp) x
$function$;
revoke execute on function public._stand_planeten(uuid) from public, anon, authenticated;

CREATE OR REPLACE FUNCTION public._stand_siedlungen(p_user uuid)
 RETURNS jsonb
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
  -- Anzeige: Siedlungen des Spielers, Schwerpunkt und gemeinsamer Kachelvorrat
  select jsonb_build_object(
    'siedlung', p_user,
    'siedlungen', (select jsonb_agg(jsonb_build_object('id', o, 'nr', public._ort_nr(o), 'x', (public._ort_lage(o))[1], 'y', (public._ort_lage(o))[2],
      'name', coalesce((select name from public.siedlungen where id = o), 'Hauptsiedlung'),
      'ringe', (select ringe from public.spielstaende where user_id = o)) order by i)
    from unnest(public._siedlungen(public._spieler(p_user))) with ordinality u(o, i)),
    'schwerpunkt', public._schwerpunkt_stand(p_user),
    'kacheln', jsonb_build_object('genutzt', public._kacheln_genutzt(public._spieler(p_user), public._ort_nr(p_user)),
                                  'max', public._planet_kapazitaet(public._spieler(p_user), public._ort_nr(p_user))->'kacheln'))
  from public.spielstaende s where s.user_id = p_user
$function$;
revoke execute on function public._stand_siedlungen(uuid) from public, anon, authenticated;

CREATE OR REPLACE FUNCTION public._transport_starten(p_von uuid, p_nach uuid, p_ladung jsonb, p_zeit double precision, p_route bigint)
 RETURNS text
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare v jsonb; fr jsonb; d int; kv record; summe float8 := 0; a int[]; b int[];
begin
  if p_von = p_nach then return 'Start und Ziel sind dieselbe Siedlung.'; end if;
  if public._spieler(p_von) <> public._spieler(p_nach) then return 'Diese Siedlung gehört dir nicht.'; end if;
  if public._ort_nr(p_von) <> public._ort_nr(p_nach) then return 'Transporter fahren nur über Land, nicht zu anderen Kontinenten.'; end if;
  if public._logistik_stufe(p_von) < 1 then return 'Die Startsiedlung braucht ein Logistikzentrum.'; end if;
  if (select count(*) from public.transporte where user_id = p_von and not frei) >= public._logistik_stufe(p_von) then
    return 'Kein Transporter frei.';
  end if;
  for kv in select key, value::float8 as m from jsonb_each_text(p_ladung) loop
    if not (public._regel('rohstoffe') ? kv.key) then return 'Unbekannter Rohstoff.'; end if;
    if kv.m <= 0 then return 'Die Menge muss größer als 0 sein.'; end if;
    summe := summe + kv.m;
  end loop;
  if summe > public._transport_ladung_max(p_von) + 1e-9 then
    return 'Ein Transporter fasst höchstens ' || round(public._transport_ladung_max(p_von)) || '.';
  end if;
  select vorrat into v from public.spielstaende where user_id = p_von;
  fr := public._bilanz(p_von, v)->'frei';
  if (fr->>'arbeiter')::float8 + 1e-9 < (public._kontinent_regel('transport_arbeiter'))::text::float8
     or (fr->>'energie')::float8 + 1e-9 < (public._kontinent_regel('transport_energie'))::text::float8 then
    return 'Zu wenig freie Arbeiter oder Energie (' || public._kontinent_regel('transport_arbeiter')::text || ' Arbeiter und '
      || public._kontinent_regel('transport_energie')::text || ' Energie nötig).';
  end if;
  for kv in select key, value::float8 as m from jsonb_each_text(p_ladung) loop
    if coalesce((v->>kv.key)::float8, 0) + 1e-6 < kv.m then return 'Nicht genug ' || kv.key || ' im Lager.'; end if;
  end loop;
  perform public._bezahlen(p_von, p_ladung);
  a := public._ort_lage(p_von); b := public._ort_lage(p_nach);
  d := greatest(1, public._feld_abstand(a[1] - b[1], a[2] - b[2]));
  insert into public.transporte (user_id, ort_nach, ladung, start, ankunft, zurueck, route_id)
    values (p_von, p_nach, p_ladung, p_zeit, p_zeit + d * (public._kontinent_regel('transport_fahrt_feld'))::text::float8,
            p_zeit + 2 * d * (public._kontinent_regel('transport_fahrt_feld'))::text::float8, p_route);
  return null;
end $function$;
revoke execute on function public._transport_starten(uuid,uuid,jsonb,double precision,bigint) from public, anon, authenticated;

CREATE OR REPLACE FUNCTION public.spiel_expedition(p_x integer, p_y integer, p_nr integer DEFAULT 0)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare u uuid := public._expeditionsort(public._spieler(public._ort())); st record; rs jsonb := public._reise(p_x, p_y); tid bigint; z float8; erg text;
  frei float8;
begin
  perform public._aktualisieren(u);
  select * into st from public.spielstaende where user_id = u for update;
  if not public._planet_entdeckt(u, p_nr) then raise exception 'Dieser Kontinent ist noch nicht entdeckt.'; end if;
  if not ((p_x || ',' || p_y) = any(public._kontinent_felder(u, p_nr))) then raise exception 'Dieses Feld gibt es nicht.'; end if;
  if public._kontinent_bekannt(u, p_x, p_y, p_nr) then raise exception 'Dieses Feld ist schon erkundet.'; end if;
  if not exists (select 1 from (values (1,0),(-1,0),(0,1),(0,-1),(1,-1),(-1,1)) d(dx, dy)
                 where public._kontinent_bekannt(u, p_x + d.dx, p_y + d.dy, p_nr)) then
    raise exception 'Trupps erreichen nur Felder, die an erkundetes Gebiet grenzen.';
  end if;
  if exists (select 1 from public.expeditionen where user_id = public._spieler(u) and nr = p_nr and x = p_x and y = p_y and not abgeschlossen) then
    raise exception 'Zu diesem Feld ist schon ein Trupp unterwegs.';
  end if;
  select t.id into tid from public.trupps t where t.user_id = public._spieler(u) and t.fertig <= st.spielzeit + 1e-9
    and t.nr = p_nr and t.flug_ende is null
    and not exists (select 1 from public.expeditionen e where e.trupp_id = t.id and not e.abgeschlossen)
    order by t.id limit 1;
  if tid is null then raise exception '%', case when p_nr = 0 then 'Kein Trupp bereit.' else 'Auf diesem Kontinent ist kein Trupp bereit.' end; end if;
  -- ❓ Der Trupp startet nur, wenn genug Arbeitskräfte frei sind
  frei := (public._bilanz(u, st.vorrat)->'frei'->>'arbeiter')::float8;
  if frei + 1e-9 < (rs->>'arbeiter')::float8 then
    raise exception 'Zu wenig freie Arbeitskräfte (% nötig, % frei).', rs->>'arbeiter', floor(frei);
  end if;
  perform public._bezahlen(u, rs->'kosten');
  -- Ergebnis auswürfeln (kein Teil der Welt, darum kein Seed)
  z := random();
  erg := case when z < (rs->>'verlust')::float8 then 'verloren'
              when z < (rs->>'verlust')::float8 + (rs->>'spaet')::float8 then 'spaet' else 'gut' end;
  insert into public.expeditionen (user_id, trupp_id, nr, x, y, start, ende, ergebnis, kosten)
    values (public._spieler(u), tid, p_nr, p_x, p_y, st.spielzeit,
            st.spielzeit + (rs->>'dauer')::float8
              * case when erg = 'spaet' then (public._kontinent_regel('spaet_faktor'))::text::float8 else 1 end,
            erg, rs->'kosten');
  perform public._aktualisieren(public._ort());
  return public._stand(public._ort());
end $function$;
revoke execute on function public.spiel_expedition(integer,integer,integer) from public, anon, authenticated;
grant execute on function public.spiel_expedition(integer,integer,integer) to authenticated;

CREATE OR REPLACE FUNCTION public.spiel_faehre(p_nr integer)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare sp uuid := auth.uid(); zeit float8; tid bigint;
begin
  -- Landefähre: bringt einen bereiten Trupp vom Startkontinent auf einen entdeckten Kontinent, dort bleibt er
  perform public._alle_aktualisieren(sp);
  select spielzeit into zeit from public.spielstaende where user_id = public._rampe_ort(sp) for update;
  if p_nr is null or p_nr < 1 or not public._planet_entdeckt(sp, p_nr) then raise exception 'Dieser Kontinent ist noch nicht entdeckt.'; end if;
  select t.id into tid from public.trupps t where t.user_id = sp and t.nr = 0 and t.fertig <= zeit + 1e-9 and t.flug_ende is null
    and not exists (select 1 from public.expeditionen e where e.trupp_id = t.id and not e.abgeschlossen) order by t.id limit 1;
  if tid is null then raise exception 'Kein Trupp auf dem Startkontinent bereit.'; end if;
  perform public._faehre_starten(sp);
  update public.trupps set nr = p_nr, flug_start = zeit, flug_ende = zeit + public._faehre_dauer(sp) where id = tid;
  return public._stand(public._ort());
end $function$;
revoke execute on function public.spiel_faehre(integer) from public, anon, authenticated;
grant execute on function public.spiel_faehre(integer) to authenticated;

CREATE OR REPLACE FUNCTION public.spiel_hoehle(p_reise bigint, p_untersuchen boolean)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare u uuid := public._expeditionsort(public._spieler(public._ort())); st record; e record;
begin
  perform public._aktualisieren(u);
  select * into st from public.spielstaende where user_id = u;
  select * into e from public.expeditionen where id = p_reise and user_id = public._spieler(u) and not abgeschlossen for update;
  if not found then raise exception 'Diese Reise gibt es nicht mehr.'; end if;
  if e.entscheidung is not null then raise exception 'Das ist schon entschieden.'; end if;
  if st.spielzeit + 1e-9 < public._reise_ankunft(e.start, e.x, e.y)
     or public._kontinent_hoehle(public._kontinent_seed(u, e.nr), e.x, e.y) is null then
    raise exception 'Hier gibt es keine Höhle.';
  end if;
  if p_untersuchen then
    -- Das Risiko der Höhle ersetzt das normale Risiko der Reise (eine Verspätung bleibt)
    update public.expeditionen set entscheidung = 'untersuchen',
      ergebnis = case when random() < (public._kontinent_regel('hoehle_verlust'))::text::float8 then 'verloren'
                      when ergebnis = 'spaet' then 'spaet' else 'gut' end
      where id = e.id;
  else
    update public.expeditionen set entscheidung = 'weiterziehen' where id = e.id;
  end if;
  perform public._aktualisieren(public._ort());
  return public._stand(public._ort());
end $function$;

CREATE OR REPLACE FUNCTION public.spiel_kapsel_bauen()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare sp uuid := auth.uid(); u uuid; st record; k jsonb; ab float8;
begin
  perform public._alle_aktualisieren(sp);
  u := public._expeditionsort(sp);
  select * into st from public.spielstaende where user_id = u for update;
  if public._forschung_stufe(sp, 'K5') < 1 then raise exception 'Erst die Forschung Siedlerkapsel erforschen.'; end if;
  if public._zentrum_stufe(sp) < 1 then raise exception 'Erst ein Expeditionszentrum bauen.'; end if;
  if (select count(*) from public.siedlungen where user_id = sp) + 1 + (select count(*) from public.kapseln where user_id = sp)
     >= public._planet_siedlungen_max(sp) then
    raise exception 'Mehr als % Siedlungen gehen nicht.', public._planet_siedlungen_max(sp);
  end if;
  k := public._kapsel_kosten(sp);
  perform public._bezahlen(u, k);
  select greatest(st.spielzeit, coalesce(max(fertig), 0)) into ab from public.kapseln where user_id = sp;
  insert into public.kapseln (user_id, fertig, kosten) values (sp, ab + (public._kontinent_regel('kapsel_bauzeit'))::text::float8, k);
  return public._stand(public._ort());
end $function$;

CREATE OR REPLACE FUNCTION public.spiel_kapsel_senden(p_x integer, p_y integer, p_nr integer DEFAULT 0)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare sp uuid := auth.uid(); u uuid; st record; kid bigint; sperre text; lage int[]; platz jsonb;
begin
  perform public._alle_aktualisieren(sp);
  u := public._expeditionsort(sp);
  select * into st from public.spielstaende where user_id = u for update;
  if not public._planet_entdeckt(sp, p_nr) then raise exception 'Dieser Kontinent ist noch nicht entdeckt.'; end if;
  sperre := public._gruenden_sperre(sp, p_x, p_y, p_nr);
  if sperre is not null then raise exception '%', sperre; end if;
  platz := public._planet_kapazitaet(sp, p_nr);
  if (select count(*) from unnest(public._siedlungen(sp)) o where public._ort_nr(o) = p_nr)
     + (select count(*) from public.kapseln where user_id = sp and nr = p_nr and ende is not null) >= (platz->>'siedlungen')::int then
    raise exception 'Auf diesen Kontinent passen höchstens % Siedlungen.', platz->>'siedlungen';
  end if;
  if public._kacheln_genutzt(sp, p_nr) + public._kacheln_bei(3) > (platz->>'kacheln')::int then
    raise exception 'Der Kachelvorrat des Kontinents reicht nicht für eine neue Siedlung.';
  end if;
  select id into kid from public.kapseln where user_id = sp and ende is null and fertig <= st.spielzeit + 1e-9 order by id limit 1;
  if kid is null then raise exception 'Keine Siedlerkapsel bereit.'; end if;
  if p_nr > 0 then
    -- Auf einen anderen Kontinent bringt eine Landefähre die Kapsel
    perform public._faehre_starten(sp);
    update public.kapseln set nr = p_nr, x = p_x, y = p_y, start = st.spielzeit, ende = st.spielzeit + public._faehre_dauer(sp) where id = kid;
    return public._stand(public._ort());
  end if;
  lage := public._ort_lage(u);
  update public.kapseln set x = p_x, y = p_y, start = st.spielzeit,
    ende = st.spielzeit + public._feld_abstand(p_x - lage[1], p_y - lage[2]) * (public._kontinent_regel('kapsel_reise_feld'))::text::float8
    where id = kid;
  return public._stand(public._ort());
end $function$;
revoke execute on function public.spiel_kapsel_senden(integer,integer,integer) from public, anon, authenticated;
grant execute on function public.spiel_kapsel_senden(integer,integer,integer) to authenticated;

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

CREATE OR REPLACE FUNCTION public.spiel_planet()
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare u uuid := auth.uid(); s text := public._planet_seed(auth.uid()); f float8;
begin
  if s is null then raise exception 'Noch kein Spielstand.'; end if;
  -- Der Browser bekommt nur entdeckte Kontinente, nie den Seed. „bild“ ist eine eigene Zufallszahl nur fürs Aussehen.
  -- Der Satellit tastet den Planeten von Süd nach Nord ab. wolkenfrei_bis (Breite) liegt um den größten Radius dahinter,
  -- damit nie ein Kontinent offen daliegt, den der Server noch nicht verraten hat.
  select fortschritt into f from public.satelliten where user_id = u and zeit is not null;
  return jsonb_build_object(
    'satellit_breite', case when f < 1 then round((180 * f - 90)::numeric, 1) end,
    'wolkenfrei_bis', case when f >= 1 then 90
      else greatest(-90, round((180 * f - 90 - (select max(value::float8) from jsonb_each_text(public._planet_regel('groessen'))))::numeric)) end,
    'steckbrief', public._planet_steckbrief(u),
    'bild', floor(public._zufall(s, 'aussehen', 0, 0) * 1000000),
    'anzahl', public._planet_regel('kontinente'),
    'kontinente', (select jsonb_agg(jsonb_build_object('nr', k.nr, 'zone', k.zone, 'groesse', k.groesse, 'radius', k.radius,
          'breite', round(k.breite::numeric, 2), 'laenge', round(k.laenge::numeric, 2), 'start', k.nr = 0,
          'felder', public._planet_felder(u, k.nr),
          'siedlungen', coalesce((select jsonb_agg(public._ort_lage(o)) from unnest(public._siedlungen(u)) o where public._ort_nr(o) = k.nr), '[]'))
        order by k.nr)
      from public._planet_kontinente(s) k where public._planet_entdeckt(u, k.nr)));
end $function$;
revoke execute on function public.spiel_planet() from public, anon, authenticated;
grant execute on function public.spiel_planet() to authenticated;

CREATE OR REPLACE FUNCTION public.spiel_route(p_nach uuid, p_rohstoff text, p_menge double precision, p_stunden double precision)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare u uuid := public._ort(); st record;
begin
  perform public._alle_aktualisieren(public._spieler(u));
  select * into st from public.spielstaende where user_id = u for update;
  if not (p_nach = any(public._siedlungen(public._spieler(u)))) or p_nach = u then raise exception 'Ungültiges Ziel.'; end if;
  if public._ort_nr(p_nach) <> public._ort_nr(u) then raise exception 'Transporter fahren nur über Land, nicht zu anderen Kontinenten.'; end if;
  if not (public._regel('rohstoffe') ? p_rohstoff) then raise exception 'Unbekannter Rohstoff.'; end if;
  if p_menge <= 0 or p_menge > public._transport_ladung_max(u) + 1e-9 then
    raise exception 'Menge zwischen 1 und % (so viel fasst ein Transporter).', round(public._transport_ladung_max(u));
  end if;
  if p_stunden < 1 then raise exception 'Höchstens eine Fahrt pro Stunde.'; end if;
  insert into public.routen (user_id, ort_nach, rohstoff, menge, intervall, naechste)
    values (u, p_nach, p_rohstoff, p_menge, p_stunden * 3600, st.spielzeit);
  perform public._transporte_abschliessen(u, st.spielzeit);
  return public._stand(u);
end $function$;

CREATE OR REPLACE FUNCTION public.spiel_satellit()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare sp uuid := auth.uid(); zeit float8;
begin
  -- Satellit bauen; er startet von selbst, sobald er fertig ist. Einer genügt für den ganzen Planeten.
  perform public._alle_aktualisieren(sp);
  select spielzeit into zeit from public.spielstaende where user_id = public._rampe_ort(sp) for update;
  if public._forschung_stufe(sp, 'R3') < 1 then raise exception 'Erst die Forschung Satellitentechnik erforschen.'; end if;
  if public._rampe_stufe(sp) < 1 then raise exception 'Erst eine Startrampe bauen.'; end if;
  if exists (select 1 from public.satelliten where user_id = sp) then raise exception 'Du hast schon einen Satelliten.'; end if;
  perform public._bezahlen(public._rampe_ort(sp), public._raumfahrt_kosten(sp, 'satellit_kosten'));
  insert into public.satelliten (user_id, fertig)
    values (sp, zeit + (public._planet_regel('satellit_bauzeit'))::text::float8 * public._rampe_tempo(sp));
  return public._stand(public._ort());
end $function$;
revoke execute on function public.spiel_satellit() from public, anon, authenticated;
grant execute on function public.spiel_satellit() to authenticated;

insert into public.regeln (bereich, name, modul, wert, beschreibung) values
  ('planet', 'faehre_dauer', 'planeten', '7200', '2 Stunden von der Startvorbereitung bis zur Landung')
  on conflict (bereich, name) do update
  set modul = excluded.modul, wert = excluded.wert, beschreibung = excluded.beschreibung;

insert into public.regeln (bereich, name, modul, wert, beschreibung) values
  ('planet', 'faehre_kosten', 'planeten', '{"Stahl": 1000, "Plastik": 300, "Silizium": 300, "Treibstoff": 1000}', 'Landefähre für einen Trupp oder eine Siedlerkapsel')
  on conflict (bereich, name) do update
  set modul = excluded.modul, wert = excluded.wert, beschreibung = excluded.beschreibung;

insert into public.regeln (bereich, name, modul, wert, beschreibung) values
  ('planet', 'felder', 'planeten', '{"groß": 75, "klein": 35, "mittel": 55}', '❓ ungefähre Zahl der Felder auf der Kontinentkarte je Größe')
  on conflict (bereich, name) do update
  set modul = excluded.modul, wert = excluded.wert, beschreibung = excluded.beschreibung;

insert into public.regeln (bereich, name, modul, wert, beschreibung) values
  ('planet', 'fernerkundung_bonus', 'planeten', '0.1', 'R5: Satellit deckt je Stufe 10 % schneller auf')
  on conflict (bereich, name) do update
  set modul = excluded.modul, wert = excluded.wert, beschreibung = excluded.beschreibung;

insert into public.regeln (bereich, name, modul, wert, beschreibung) values
  ('planet', 'kapazitaet', 'planeten', '{"groß": {"kacheln": 610, "siedlungen": 3}, "klein": {"kacheln": 331, "siedlungen": 1}, "mittel": {"kacheln": 450, "siedlungen": 2}}', '❓ Höchstzahl an Siedlungen und Kachelvorrat je Kontinent; der Startkontinent steht im Bereich kontinent')
  on conflict (bereich, name) do update
  set modul = excluded.modul, wert = excluded.wert, beschreibung = excluded.beschreibung;

insert into public.regeln (bereich, name, modul, wert, beschreibung) values
  ('planet', 'rampe_bonus', 'planeten', '0.1', '❓ jede Stufe der Startrampe: Satellit und Fähre 10 % schneller')
  on conflict (bereich, name) do update
  set modul = excluded.modul, wert = excluded.wert, beschreibung = excluded.beschreibung;

insert into public.regeln (bereich, name, modul, wert, beschreibung) values
  ('planet', 'satellit_bauzeit', 'planeten', '14400', '4 Stunden')
  on conflict (bereich, name) do update
  set modul = excluded.modul, wert = excluded.wert, beschreibung = excluded.beschreibung;

insert into public.regeln (bereich, name, modul, wert, beschreibung) values
  ('planet', 'satellit_dauer', 'planeten', '172800', '48 Stunden für den ganzen Planeten')
  on conflict (bereich, name) do update
  set modul = excluded.modul, wert = excluded.wert, beschreibung = excluded.beschreibung;

insert into public.regeln (bereich, name, modul, wert, beschreibung) values
  ('planet', 'satellit_kosten', 'planeten', '{"Stahl": 500, "Plastik": 200, "Silizium": 300, "Treibstoff": 500}', 'Satellit bauen und starten')
  on conflict (bereich, name) do update
  set modul = excluded.modul, wert = excluded.wert, beschreibung = excluded.beschreibung;

insert into public.regeln (bereich, name, modul, wert, beschreibung) values
  ('planet', 'staerke_anteil', 'planeten', '0.7', '❓ so viele der reichen Lagen gehören zu den Stärken der Zone, der Rest wie zu Hause')
  on conflict (bereich, name) do update
  set modul = excluded.modul, wert = excluded.wert, beschreibung = excluded.beschreibung;

insert into public.regeln (bereich, name, modul, wert, beschreibung) values
  ('planet', 'triebwerke_bonus', 'planeten', '0.05', 'R6: 5 % weniger Treibstoff je Stufe')
  on conflict (bereich, name) do update
  set modul = excluded.modul, wert = excluded.wert, beschreibung = excluded.beschreibung;

insert into public.regeln (bereich, name, modul, wert, beschreibung) values
  ('planet', 'zonen_staerken', 'planeten', '{"trocken": ["Öl", "Quarzit"], "arktisch": ["Seltene Erden", "Gas"], "tropisch": ["Wasser", "Kohle"]}', '❓ Stärken der Klimazonen: Reiche Lagen dafür sind dort häufiger')
  on conflict (bereich, name) do update
  set modul = excluded.modul, wert = excluded.wert, beschreibung = excluded.beschreibung;

insert into public.gebaeude_typen (id, name, reihenfolge, baubar, kosten, erzeugt, verbraucht, energie, arbeiter, bewohner, lagerplatz, hoechststufe, kosten_ab_stufe, gasplatz, freischaltung, braucht_vorkommen, zusatzkosten, zusatz_ab_stufe, forschung, einmalig, umwelt) values
  ('startrampe', 'Startrampe', 32, true, '{"Beton": 1000, "Stahl": 500, "Ferrit": 1000}', '{}', '{}', -80, 10, 0, 0, 20, 1, 0, NULL, NULL, NULL, 4, 'R2', true, 0)
  on conflict (id) do nothing;

-- Die Forschungen R2 bis R6 wirken jetzt; K5 (Siedlerkapsel) wirkt schon länger, der Hinweis „Wirkung kommt später“ war veraltet
update public.forschung_typen set wirkung_aktiv = true where id in ('R2', 'R3', 'R4', 'R5', 'R6', 'K5');
update public.forschung_typen set beschreibung = 'Satellit und Landefähre brauchen 5 % weniger Treibstoff je Stufe' where id = 'R6';

reset check_function_bodies;
