-- Funde aus Höhlen, Schritt 1 (Go von Lutz, 28.12.2026, mit Jan besprochen): Jede erfolgreich untersuchte Höhle gibt neben den
-- Rohstoffen einen Schnipsel der Geschichte, nachzulesen in der Ansicht „Funde“. Schon untersuchte Höhlen bekommen ihren
-- Fund nachträglich. Hier stehen nur Platzhalter; die echten Texte werden nach dem Einspielen direkt in Supabase geladen.
-- Funktionen und Spielwerte erzeugt mit werkzeuge/migration_erzeugen.py, Tabellen und Nachtrag von Hand ergänzt.
set check_function_bodies = off;

alter table public.regeln drop constraint regeln_bereich_check;
alter table public.regeln add constraint regeln_bereich_check
  check (bereich in ('spiel', 'kontinent', 'netz', 'planet', 'sonnensystem', 'lore'));

-- Alle Schnipsel der Geschichte. Im Repo stehen nur Platzhalter, die echten Texte werden direkt in Supabase geladen,
-- damit niemand die Geschichte vorab auf GitHub lesen kann. Der Browser hat kein Leserecht, er bekommt nur Gefundenes.
-- wort{3} in Titel, Quelle oder Text heißt: erst ab Stufe 3 der Alten Sprache lesbar.
CREATE TABLE public.lore_schnipsel (
    stufe integer NOT NULL,
    nummer integer NOT NULL,
    titel text NOT NULL,
    quelle text,
    text text NOT NULL
);

-- Was ein Spieler gefunden hat und in welcher Höhle
CREATE TABLE public.lore_funde (
    id bigint NOT NULL,
    user_id uuid NOT NULL,
    stufe integer NOT NULL,
    nummer integer NOT NULL,
    nr integer NOT NULL,
    x integer NOT NULL,
    y integer NOT NULL,
    gelesen boolean DEFAULT false NOT NULL
);

ALTER TABLE public.lore_funde ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.lore_funde_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);

ALTER TABLE ONLY public.lore_schnipsel
    ADD CONSTRAINT lore_schnipsel_pkey PRIMARY KEY (stufe, nummer);

ALTER TABLE ONLY public.lore_funde
    ADD CONSTRAINT lore_funde_pkey PRIMARY KEY (id);

ALTER TABLE ONLY public.lore_funde
    ADD CONSTRAINT lore_funde_hoehle_key UNIQUE (user_id, nr, x, y);

ALTER TABLE ONLY public.lore_funde
    ADD CONSTRAINT lore_funde_schnipsel_key UNIQUE (user_id, stufe, nummer);

ALTER TABLE ONLY public.lore_funde
    ADD CONSTRAINT lore_funde_schnipsel_fkey FOREIGN KEY (stufe, nummer) REFERENCES public.lore_schnipsel(stufe, nummer);

ALTER TABLE ONLY public.lore_funde
    ADD CONSTRAINT lore_funde_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.spielstaende(user_id) ON DELETE CASCADE;

ALTER TABLE public.lore_schnipsel ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.lore_funde ENABLE ROW LEVEL SECURITY;

-- Schnipsel: nur Platzhalter. Die echten Texte stehen nicht im Repo (siehe tabellen.sql und docs/funde.md).
INSERT INTO public.lore_schnipsel (stufe, nummer, titel, quelle, text)
  SELECT s.stufe, n, CASE WHEN s.stufe = 4 THEN 'Fund{2} ' ELSE 'Fund ' END || s.stufe || '-' || lpad(n::text, 2, '0'),
    CASE WHEN s.stufe = 4 THEN 'Unbekannte{3} Quelle{1}' END,
    CASE WHEN s.stufe = 4 THEN 'Hier steht{1} ein Platzhalter{2}, der echte{4} Text{3} liegt nur in der Datenbank{5}.'
      ELSE 'Platzhalter für den Text ' || s.stufe || '-' || lpad(n::text, 2, '0') || '.' END
  FROM (VALUES (1, 40), (2, 24), (3, 12), (4, 6)) s(stufe, anzahl), generate_series(1, s.anzahl) n;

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
        perform public._fund_aus_hoehle(e.user_id, e.nr, e.x, e.y);
      elsif h is not null then
        txt := txt || ' Hier ist eine Höhle, sie bleibt offen.';
      end if;
      if public._siedlungsplatz(s, e.x, e.y) then txt := txt || ' Hier ist Platz für eine Siedlung.'; end if;
    end if;
    update public.expeditionen set abgeschlossen = true, bericht = txt where id = e.id;
  end loop;
end $function$;
revoke execute on function public._expeditionen_abschliessen(uuid,double precision) from public, anon, authenticated;

CREATE OR REPLACE FUNCTION public._fund_anzeigen(p_fund public.lore_funde)
 RETURNS jsonb
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
  -- Ein Fund, wie ihn der Browser zeigen darf. Unlesbare Wörter ersetzt schon der Server.
  -- Die 0 ist die Stufe der Alten Sprache, die Forschung dazu gibt es noch nicht.
  select jsonb_build_object('id', p_fund.id, 'stufe', p_fund.stufe, 'nummer', p_fund.nummer,
    'nr', p_fund.nr, 'x', p_fund.x, 'y', p_fund.y, 'gelesen', p_fund.gelesen,
    'titel', public._lore_lesbar(s.titel, 0), 'quelle', public._lore_lesbar(s.quelle, 0), 'text', public._lore_lesbar(s.text, 0))
  from public.lore_schnipsel s where s.stufe = p_fund.stufe and s.nummer = p_fund.nummer
$function$;
revoke execute on function public._fund_anzeigen(lore_funde) from public, anon, authenticated;

CREATE OR REPLACE FUNCTION public._fund_aus_hoehle(p_spieler uuid, p_nr integer, p_x integer, p_y integer)
 RETURNS void
 LANGUAGE sql
 SET search_path TO ''
AS $function$
  -- Aufrufen, sobald eine Höhle erfolgreich untersucht und der Trupp zurück ist. Jede Höhle gibt höchstens einen Fund,
  -- jeder Schnipsel kommt je Spieler einmal vor. Sind alle gefunden, passiert nichts.
  with chancen as (
    select t.nr::int as stufe, sum((t.s->>'chance')::float8) over (order by t.nr) as bis, sum((t.s->>'chance')::float8) over () as summe
    from jsonb_array_elements(public._lore_regel('stufen')) with ordinality t(s, nr)
  ), hoehle as (
    -- Die Stufe steht für jede Höhle fest
    select min(stufe) as stufe from chancen
    where public._zufall(public._kontinent_seed(p_spieler, p_nr), 'lore_stufe', p_x, p_y) * summe < bis
  )
  insert into public.lore_funde (user_id, stufe, nummer, nr, x, y)
  select p_spieler, s.stufe, s.nummer, p_nr, p_x, p_y
  from public.lore_schnipsel s, hoehle h
  where not exists (select 1 from public.lore_funde f where f.user_id = p_spieler and f.stufe = s.stufe and f.nummer = s.nummer)
  -- Ist die Stufe leer: die nächstniedrigere, sonst die nächsthöhere. Innerhalb der Stufe hat jeder Spieler seine eigene Reihenfolge.
  order by s.stufe > h.stufe, abs(s.stufe - h.stufe),
    public._zufall((select o.seed from public.orte o where o.user_id = p_spieler), 'lore_reihenfolge', s.stufe, s.nummer)
  limit 1
  on conflict (user_id, nr, x, y) do nothing
$function$;
revoke execute on function public._fund_aus_hoehle(uuid,integer,integer,integer) from public, anon, authenticated;

CREATE OR REPLACE FUNCTION public._lore_lesbar(p_text text, p_sprache integer)
 RETURNS text
 LANGUAGE plpgsql
 IMMUTABLE
 SET search_path TO ''
AS $function$
  -- wort{3} wird ab Sprachstufe 3 zu „wort“, vorher zu Kästchen in derselben Länge
declare t text := p_text; m text[];
begin
  loop
    m := regexp_match(t, '([^[:space:]{}„“»«(]+)\{([0-9])\}');
    exit when m is null;
    t := replace(t, m[1] || '{' || m[2] || '}', case when m[2]::int <= p_sprache then m[1] else repeat('▒', length(m[1])) end);
  end loop;
  return t;
end $function$;
revoke execute on function public._lore_lesbar(text,integer) from public, anon, authenticated;

CREATE OR REPLACE FUNCTION public._lore_regel(p_name text)
 RETURNS jsonb
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
  select wert from public.regeln where bereich = 'lore' and name = p_name
$function$;
revoke execute on function public._lore_regel(text) from public, anon, authenticated;

CREATE OR REPLACE FUNCTION public._lore_wissen(p_spieler uuid)
 RETURNS double precision
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
  -- Wie viel Prozent der Geschichte der Spieler kennt
  select coalesce(sum((public._lore_regel('stufen')->(f.stufe - 1)->>'wissen')::float8), 0) from public.lore_funde f where f.user_id = p_spieler
$function$;
revoke execute on function public._lore_wissen(uuid) from public, anon, authenticated;

CREATE OR REPLACE FUNCTION public._stand_lore(p_user uuid)
 RETURNS jsonb
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
  -- Nur das Nötigste, damit der Stand klein bleibt; die ganze Liste holt spiel_funde. Ohne Fund steht nichts darin.
  select coalesce((select jsonb_build_object('funde', jsonb_build_object(
      'neu', (select count(*) from public.lore_funde n where n.user_id = f.user_id and not n.gelesen),
      'letzter', public._fund_anzeigen(f)))
    from public.lore_funde f where f.user_id = public._spieler(p_user) order by f.id desc limit 1), '{}')
$function$;
revoke execute on function public._stand_lore(uuid) from public, anon, authenticated;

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
    || public._stand_sonnensystem(p_user)
    || public._stand_lore(p_user)
$function$;
revoke execute on function public._stand_module(uuid) from public, anon, authenticated;

CREATE OR REPLACE FUNCTION public.spiel_fund_gelesen(p_id bigint)
 RETURNS void
 LANGUAGE sql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
  update public.lore_funde set gelesen = true where id = p_id and user_id = auth.uid()
$function$;
revoke execute on function public.spiel_fund_gelesen(bigint) from public, anon, authenticated;
grant execute on function public.spiel_fund_gelesen(bigint) to authenticated;

CREATE OR REPLACE FUNCTION public.spiel_funde()
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  -- Alles für die Ansicht „Funde“, neueste zuerst
  select jsonb_build_object(
    'wissen', public._lore_wissen(auth.uid()),
    'gesamt', (select jsonb_agg(z.anzahl order by z.stufe) from (select s.stufe, count(*) as anzahl from public.lore_schnipsel s group by s.stufe) z),
    'liste', coalesce((select jsonb_agg(public._fund_anzeigen(f) order by f.id desc) from public.lore_funde f where f.user_id = auth.uid()), '[]'))
$function$;
revoke execute on function public.spiel_funde() from public, anon, authenticated;
grant execute on function public.spiel_funde() to authenticated;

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
      perform public._fund_aus_hoehle(sp, p_nr, p_x, p_y);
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
    perform public._fund_aus_hoehle(public._spieler(u), p_nr, p_x, p_y);
  else
    delete from public.trupps where id = (z->>'trupp')::bigint;
  end if;
  return public._stand(public._ort()) || jsonb_build_object('hoehle_ergebnis', h || jsonb_build_object('gut', gut));
end $function$;
revoke execute on function public.spiel_hoehle_wuerfeln(integer,integer,integer) from public, anon, authenticated;
grant execute on function public.spiel_hoehle_wuerfeln(integer,integer,integer) to authenticated;

insert into public.regeln (bereich, name, modul, wert, beschreibung) values
  ('lore', 'stufen', 'lore', '[{"name": "Spuren", "chance": 50, "wissen": 0.5}, {"name": "Alltag", "chance": 28, "wissen": 1}, {"name": "Technik", "chance": 15, "wissen": 1.5}, {"name": "Stimmen", "chance": 7, "wissen": 3}]', 'Stufen der Funde aus Höhlen, von 1 bis 4: Chance in Prozent und wie viel Prozent Wissen jeder Fund bringt. Alle Funde zusammen ergeben 80 %, den Rest liefert später das Archiv')
  on conflict (bereich, name) do update
  set modul = excluded.modul, wert = excluded.wert, beschreibung = excluded.beschreibung;

-- Nachtrag: ein Fund für jede Höhle, die schon untersucht ist, in der Reihenfolge der Reisen. Steht der Trupp noch auf dem
-- Rückweg, kommt der Fund wie gewohnt bei seiner Rückkehr.
do $$
declare h record;
begin
  for h in
    select z.user_id, z.nr, z.x, z.y from (
      select user_id, nr, x, y from public.hoehlen
      union
      select user_id, nr, x, y from public.expeditionen where abgeschlossen and ergebnis <> 'verloren' and entscheidung = 'untersuchen') z
    where not exists (select 1 from public.expeditionen e where e.user_id = z.user_id and e.nr = z.nr and e.x = z.x and e.y = z.y
                        and not e.abgeschlossen)
    order by z.user_id, (select min(e.ende) from public.expeditionen e where e.user_id = z.user_id and e.nr = z.nr and e.x = z.x and e.y = z.y),
      z.nr, z.x, z.y
  loop
    perform public._fund_aus_hoehle(h.user_id, h.nr, h.x, h.y);
  end loop;
end $$;
