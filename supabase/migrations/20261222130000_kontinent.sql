-- Kontinent Schritte 1 und 2: Kontinent-Ansicht mit Nebel; Expeditionszentrum und Erkundungstrupps (Lutz, 22.12.2026, Konzept docs/kontinent.md PR #53).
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

create or replace function public._kontinent_regel(p_name text) returns jsonb
language sql immutable set search_path = '' as $$
  select case p_name
    when 'radius' then '4'::jsonb          -- 4 Ringe um die Hauptsiedlung = 61 Felder
    when 'bekannt_radius' then '1'::jsonb  -- am Anfang bekannt: eigenes Feld und direkte Nachbarn
    -- Gelände nach geglättetem Zufallswert (0 bis 1), von unten nach oben. ❓ Vorschlag von Claude
    when 'gelaende' then '[
      {"name":"See","bis":0.18},
      {"name":"Ebene","bis":0.45},
      {"name":"Wald","bis":0.65},
      {"name":"Hügel","bis":0.82},
      {"name":"Gebirge","bis":1.01}]'::jsonb
    -- Trupps
    when 'trupp_kosten' then '{"Ferrit":300,"Stahl":100}'::jsonb
    when 'trupp_ausbildung' then '1200'::jsonb        -- 20 Minuten Spielzeit; ❓ einer nach dem anderen
    when 'trupps_je_stufe' then '1'::jsonb
    -- Reisen: je Feld Entfernung (hin und zurück zusammen)
    when 'reise_dauer_feld' then '3600'::jsonb        -- 1 Stunde
    when 'reise_versorgung_feld' then '{"Nahrung":100,"Wasser":100}'::jsonb
    when 'reise_arbeiter' then '5'::jsonb             -- fehlen in der Siedlung, solange der Trupp unterwegs ist
    -- Risiko
    when 'risiko_spaet' then '0.15'::jsonb            -- kommt später zurück
    when 'spaet_faktor' then '1.5'::jsonb             -- ❓ dann dauert die Reise 50 % länger
    when 'risiko_verlust_nah' then '0.02'::jsonb      -- Nachbarfeld
    when 'risiko_verlust_weit' then '0.04'::jsonb     -- äußerster Ring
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




-- =====================================================================================
-- Kontinent Schritt 2: Expeditionszentrum, Erkundungstrupps, Reisen mit Bericht und Risiko
-- (Lutz, 22.12.2026, Konzept docs/kontinent.md). Zahlen aus dem Konzept, ❓ = Annahme von Claude.
-- =====================================================================================

-- Forschung „Erkundungstrupps“ (Kolonielabor, Stufe 2 im Baum, braucht K4 Erkundung)
insert into public.forschung_typen (id, name, labor, reihenfolge, baumstufe, hoechststufe, voraussetzungen, beschreibung, wirkung_aktiv)
values ('K7', 'Erkundungstrupps', 'kolonielabor', 7, 2, 1, '{K4}', 'Schaltet das Expeditionszentrum frei', true)
on conflict (id) do nothing;

-- Expeditionszentrum: nur einmal, 1 Trupp je Stufe, höchstens Stufe 5
insert into public.gebaeude_typen (id, name, reihenfolge, kosten, energie, arbeiter, hoechststufe, forschung, einmalig)
values ('expeditionszentrum', 'Expeditionszentrum', 27,
        '{"Ferrit":600,"Gestein":300,"Quarzit":200,"Stahl":50}', -40, 4, 5, 'K7', true)
on conflict (id) do nothing;


-- Trupps: einer pro Zeile. fertig = Spielzeit, ab der er einsatzbereit ist (vorher in Ausbildung)
create table public.trupps (
  id bigint generated always as identity primary key,
  user_id uuid not null references public.spielstaende (user_id) on delete cascade,
  fertig double precision not null,
  kosten jsonb not null
);
create index on public.trupps (user_id);
alter table public.trupps enable row level security;

-- Reisen. Das Ergebnis wird beim Start ausgewürfelt und erst am Ende gezeigt.
create table public.expeditionen (
  id bigint generated always as identity primary key,
  user_id uuid not null references public.spielstaende (user_id) on delete cascade,
  trupp_id bigint references public.trupps (id) on delete set null,
  x int not null,
  y int not null,
  start double precision not null,
  ende double precision not null,
  ergebnis text not null check (ergebnis in ('gut', 'spaet', 'verloren')),
  kosten jsonb not null,
  abgeschlossen boolean not null default false,
  bericht text
);
create index on public.expeditionen (user_id);
alter table public.expeditionen enable row level security;

create or replace function public._feld_abstand(p_x int, p_y int) returns int
language sql immutable set search_path = '' as $$ select (abs(p_x) + abs(p_y) + abs(p_x + p_y)) / 2 $$;

-- Was eine Reise zu einem Feld kostet und wie riskant sie ist
create or replace function public._reise(p_x int, p_y int) returns jsonb
language sql immutable set search_path = '' as $$
  select jsonb_build_object(
    'entfernung', d,
    'dauer', d * (public._kontinent_regel('reise_dauer_feld'))::text::float8,
    'kosten', (select jsonb_object_agg(key, value::numeric * d) from jsonb_each_text(public._kontinent_regel('reise_versorgung_feld'))),
    'arbeiter', public._kontinent_regel('reise_arbeiter'),
    'spaet', public._kontinent_regel('risiko_spaet'),
    'verlust', round((nah + (weit - nah) * (d - 1) / greatest(1, rad - 1))::numeric, 4))
  from (select public._feld_abstand(p_x, p_y) as d,
               (public._kontinent_regel('risiko_verlust_nah'))::text::float8 as nah,
               (public._kontinent_regel('risiko_verlust_weit'))::text::float8 as weit,
               (public._kontinent_regel('radius'))::text::int as rad) w
$$;

create or replace function public._zentrum_stufe(p_user uuid) returns int
language sql stable set search_path = '' as $$
  select coalesce(max(stufe), 0) from public.gebaeude where user_id = p_user and typ = 'expeditionszentrum'
$$;

-- Zurückgekehrte Trupps: Feld aufdecken, Bericht schreiben
create or replace function public._expeditionen_abschliessen(p_user uuid, p_zeit double precision) returns void
language plpgsql set search_path = '' as $$
declare e record; gel text;
begin
  for e in select * from public.expeditionen where user_id = p_user and not abgeschlossen and ende <= p_zeit + 1e-9
           order by ende, id loop
    gel := public._kontinent_gelaende(public._kontinent_seed(p_user), e.x, e.y);
    if e.ergebnis = 'verloren' then
      delete from public.trupps where id = e.trupp_id;
      update public.expeditionen set abgeschlossen = true,
        bericht = 'Der Trupp ist nicht zurückgekehrt (Bodeneinbruch). Das Feld bleibt im Nebel.' where id = e.id;
    else
      insert into public.kontinent_erkundet (user_id, x, y) values (p_user, e.x, e.y) on conflict do nothing;
      update public.expeditionen set abgeschlossen = true,
        bericht = case when e.ergebnis = 'spaet' then 'Der Trupp wurde aufgehalten und kam später zurück. ' else '' end
                  || 'Feld erkundet: ' || gel || '.' where id = e.id;
    end if;
  end loop;
end $$;

-- Teil des Spielstands: Expeditionszentrum, Trupps, Reisen, letzte Berichte
create or replace function public._expedition_stand(p_user uuid) returns jsonb
language sql stable set search_path = '' as $$
  select jsonb_build_object(
    'zentrum', public._zentrum_stufe(p_user),
    'trupps_max', least(5, public._zentrum_stufe(p_user) * (public._kontinent_regel('trupps_je_stufe'))::text::int),
    'trupp_kosten', public._kontinent_regel('trupp_kosten'),
    'trupp_ausbildung', public._kontinent_regel('trupp_ausbildung'),
    'trupps', coalesce((select jsonb_agg(jsonb_build_object('id', t.id, 'fertig', t.fertig,
        'unterwegs', exists (select 1 from public.expeditionen e where e.trupp_id = t.id and not e.abgeschlossen))
        order by t.id) from public.trupps t where t.user_id = p_user), '[]'),
    'reisen', coalesce((select jsonb_agg(jsonb_build_object('id', e.id, 'x', e.x, 'y', e.y, 'start', e.start, 'ende', e.ende)
        order by e.ende) from public.expeditionen e where e.user_id = p_user and not e.abgeschlossen), '[]'),
    'berichte', coalesce((select jsonb_agg(b) from (
        select jsonb_build_object('id', e.id, 'x', e.x, 'y', e.y, 'ende', e.ende, 'ergebnis', e.ergebnis, 'bericht', e.bericht) b
        from public.expeditionen e where e.user_id = p_user and e.abgeschlossen order by e.ende desc, e.id desc limit 5) x), '[]'))
$$;

-- Ist ein Feld bekannt? (Nähe zur Hauptsiedlung oder erkundet)
create or replace function public._kontinent_bekannt(p_user uuid, p_x int, p_y int) returns boolean
language sql stable set search_path = '' as $$
  select public._feld_abstand(p_x, p_y) <= (public._kontinent_regel('bekannt_radius'))::text::int
      or exists (select 1 from public.kontinent_erkundet k where k.user_id = p_user and k.x = p_x and k.y = p_y)
$$;

-- Kontinent für den Browser: alle Felder, Gelände nur bei bekannten; Reiseangaben für erreichbare Felder im Nebel
create or replace function public.spiel_kontinent() returns jsonb
language plpgsql security definer set search_path = '' as $$
declare u uuid := auth.uid(); s text; rad int := (public._kontinent_regel('radius'))::text::int;
begin
  perform public._aktualisieren(u);
  insert into public.orte (user_id) values (u) on conflict (user_id) do nothing;
  s := public._kontinent_seed(u);
  return jsonb_build_object(
    'radius', rad,
    'felder', (select jsonb_agg(jsonb_build_object('x', a.x, 'y', b.y, 'bekannt', k.bekannt,
                 'gelaende', case when k.bekannt then public._kontinent_gelaende(s, a.x, b.y) end,
                 'siedlung', case when a.x = 0 and b.y = 0 then 'Hauptsiedlung' end,
                 -- erreichbar: im Nebel und grenzt an ein bekanntes Feld
                 'reise', case when not k.bekannt and exists (
                     select 1 from (values (1,0),(-1,0),(0,1),(0,-1),(1,-1),(-1,1)) d(dx, dy)
                     where public._kontinent_bekannt(u, a.x + d.dx, b.y + d.dy)) then public._reise(a.x, b.y) end)
                 order by a.x, b.y)
               from generate_series(-rad, rad) a(x), generate_series(-rad, rad) b(y)
               cross join lateral (select public._kontinent_bekannt(u, a.x, b.y) as bekannt) k
               where public._feld_abstand(a.x, b.y) <= rad));
end $$;

-- Trupp ausbilden (Kosten sofort, einer nach dem anderen)
create or replace function public.spiel_trupp_ausbilden() returns jsonb
language plpgsql security definer set search_path = '' as $$
declare u uuid := auth.uid(); st record; k jsonb := public._kontinent_regel('trupp_kosten'); ab float8;
begin
  perform public._aktualisieren(u);
  select * into st from public.spielstaende where user_id = u for update;
  if public._zentrum_stufe(u) < 1 then raise exception 'Erst ein Expeditionszentrum bauen.'; end if;
  if (select count(*) from public.trupps where user_id = u)
     >= least(5, public._zentrum_stufe(u) * (public._kontinent_regel('trupps_je_stufe'))::text::int) then
    raise exception 'Mehr Trupps gehen erst mit einer höheren Stufe des Expeditionszentrums.';
  end if;
  perform public._bezahlen(u, k);
  select greatest(st.spielzeit, coalesce(max(fertig), 0)) into ab from public.trupps where user_id = u;
  insert into public.trupps (user_id, fertig, kosten)
    values (u, ab + (public._kontinent_regel('trupp_ausbildung'))::text::float8, k);
  return public._stand(u);
end $$;

-- Trupp losschicken: Feld im Nebel, das an ein bekanntes grenzt
create or replace function public.spiel_expedition(p_x int, p_y int) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare u uuid := auth.uid(); st record; rs jsonb := public._reise(p_x, p_y); tid bigint; z float8; erg text;
  frei float8;
begin
  perform public._aktualisieren(u);
  select * into st from public.spielstaende where user_id = u for update;
  if public._feld_abstand(p_x, p_y) > (public._kontinent_regel('radius'))::text::int then raise exception 'Dieses Feld gibt es nicht.'; end if;
  if public._kontinent_bekannt(u, p_x, p_y) then raise exception 'Dieses Feld ist schon erkundet.'; end if;
  if not exists (select 1 from (values (1,0),(-1,0),(0,1),(0,-1),(1,-1),(-1,1)) d(dx, dy)
                 where public._kontinent_bekannt(u, p_x + d.dx, p_y + d.dy)) then
    raise exception 'Trupps erreichen nur Felder, die an erkundetes Gebiet grenzen.';
  end if;
  if exists (select 1 from public.expeditionen where user_id = u and x = p_x and y = p_y and not abgeschlossen) then
    raise exception 'Zu diesem Feld ist schon ein Trupp unterwegs.';
  end if;
  select t.id into tid from public.trupps t where t.user_id = u and t.fertig <= st.spielzeit + 1e-9
    and not exists (select 1 from public.expeditionen e where e.trupp_id = t.id and not e.abgeschlossen)
    order by t.id limit 1;
  if tid is null then raise exception 'Kein Trupp bereit.'; end if;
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
  insert into public.expeditionen (user_id, trupp_id, x, y, start, ende, ergebnis, kosten)
    values (u, tid, p_x, p_y, st.spielzeit,
            st.spielzeit + (rs->>'dauer')::float8
              * case when erg = 'spaet' then (public._kontinent_regel('spaet_faktor'))::text::float8 else 1 end,
            erg, rs->'kosten');
  return public._stand(u);
end $$;

-- Neueste Fassungen, ergänzt um die Trupps (kopiert aus 20261222120000_auftragsbedarf_leistung.sql bzw. kacheln_erkunden)
create or replace function public._bilanz(p_user uuid, p_vorrat jsonb) returns jsonb
language plpgsql stable set search_path = '' as $$
declare
  res text[] := array(select jsonb_array_elements_text(public._regel('rohstoffe')));
  gehalt_roh jsonb := public._regel('gehalt_rohstoffe');
  nr int := array_length(res, 1);
  g record; w jsonb;
  ids bigint[] := '{}'; en float8[] := '{}'; arb float8[] := '{}'; pri int[] := '{}';
  erz float8[] := '{}'; ver float8[] := '{}';
  nb int := 0; i int; k int; iter int; p int;
  bew float8 := 0; arb_sum float8 := 0; lager float8 := 0; gas float8 := 0; rest float8;
  arb_t float8[] := array[0,0,0]; wr_t float8[] := array[1,1,1];
  ed_t float8[]; er_t float8[];
  e_prod float8; e_bed float8; base float8; inpmin float8;
  prod float8[]; dem float8[]; inp float8[]; inp_neu float8[];
  bedarf jsonb := public._regel('verbrauch_pro_bewohner'); versorgung float8 := 1;
  effs jsonb := '{}'; raten jsonb := '{}'; erz_j jsonb := '{}'; ver_j jsonb := '{}';
  -- Forschung
  fb float8 := (public._regel('forschung_bonus'))::text::float8;
  f_berg float8 := 1 + fb * public._forschung_stufe(p_user, 'W1');
  f_netz float8 := greatest(0, 1 - fb * public._forschung_stufe(p_user, 'E2'));
  f_wohn float8 := 1 + fb * public._forschung_stufe(p_user, 'K2');
  f_agrar int := public._forschung_stufe(p_user, 'K3');
  grund_roh jsonb := public._regel('vorkommen_rohstoffe');
  labore text[] := array(select distinct labor from public.forschung_typen);
  pkt float8[] := '{}'; f_rate float8 := 0; mult float8;
  -- Umwelt
  u_aus float8 := 0; u_wert float8; u_st jsonb; u_bonus float8; u_arbeit float8; u_ertrag float8;
  u_ertrag_geb jsonb := public._regel('umwelt_ertrag_gebaeude'); u_nb jsonb := public._regel('umwelt_nachbar');
  u_nachbarn int := 0; nb_malus boolean;
  -- Leistung (manuell gedrosselt) und Aufträge, die Arbeiter und Energie brauchen
  lf float8; w_rest float8; e_rest float8; a record; a_arb float8 := 0; a_en float8 := 0;
  -- Erkundungstrupps unterwegs: ihre Arbeitskräfte fehlen in der Siedlung
  reise_arb float8 := (select count(*) from public.expeditionen ex where ex.user_id = p_user and not ex.abgeschlossen)
                      * (public._kontinent_regel('reise_arbeiter'))::text::float8;
  f_aktiv bigint[] := '{}'; f_pause bigint[] := '{}'; e_aktiv bigint[] := '{}'; e_pause bigint[] := '{}';
begin
  -- Umweltbelastung der Siedlung: Ausstoß aller fertigen Gebäude minus Selbstreinigung der Natur (fester Wert, wie Energie)
  select coalesce(sum((public._werte(g2.typ, g2.stufe)->>'umwelt')::float8 * g2.leistung / 100.0), 0) into u_aus
    from public.gebaeude g2 where g2.user_id = p_user and g2.stufe >= 1;
  u_aus := u_aus * greatest(0, 1 - (public._regel('forschung_bonus'))::text::float8 * public._forschung_stufe(p_user, 'U1'));
  u_wert := greatest(0, u_aus - (public._regel('umwelt_natur'))::text::float8);
  select s into u_st from jsonb_array_elements(public._regel('umwelt_stufen')) s
    where (s->>'ab')::float8 <= u_wert order by (s->>'ab')::float8 desc limit 1;
  u_bonus := (u_st->>'bonus')::float8; u_arbeit := (u_st->>'arbeit')::float8; u_ertrag := (u_st->>'ertrag')::float8;

  for g in select g2.id, g2.typ, g2.stufe, g2.prioritaet, g2.q, g2.r, g2.leistung, t.braucht_vorkommen
           from public.gebaeude g2
           join public.gebaeude_typen t on t.id = g2.typ
           where g2.user_id = p_user and g2.stufe >= 1 order by g2.id loop
    w := public._werte(g.typ, g.stufe);
    lf := g.leistung / 100.0;   -- manuell gedrosselt: Produktion, Verbrauch, Arbeiter und Energie sinken gleich stark
    nb := nb + 1;
    ids := ids || g.id;
    pri := pri || g.prioritaet::int;
    en  := en  || lf * case when (w->>'energie')::float8 < 0 then (w->>'energie')::float8 * f_netz
                       else (w->>'energie')::float8 * (1 + u_bonus) end;
    -- Nachbarschaft: Wohngebäude direkt neben einem Kohlekraftwerk hat weniger Bewohner
    nb_malus := g.typ = u_nb->>'ziel' and exists (select 1 from public.gebaeude n2 where n2.user_id = p_user
      and n2.typ = u_nb->>'quelle' and n2.stufe >= 1
      and (abs(n2.q - g.q) + abs(n2.r - g.r) + abs(n2.q + n2.r - g.q - g.r)) / 2 = 1);
    if nb_malus then u_nachbarn := u_nachbarn + 1; end if;
    arb := arb || (w->>'arbeiter')::float8 * lf;
    bew := bew + (w->>'bewohner')::float8 * case when g.typ = 'wohngebaeude' then f_wohn else 1 end
                 * case when nb_malus then 1 - (u_nb->>'malus')::float8 else 1 end;
    pkt := pkt || case when g.typ = any(labore) then 10 * power(1.32, g.stufe - 1) * lf else 0 end;
    arb_sum := arb_sum + (w->>'arbeiter')::float8 * lf;
    arb_t[g.prioritaet] := arb_t[g.prioritaet] + (w->>'arbeiter')::float8 * lf;
    lager := lager + (w->>'lagerplatz')::float8;
    gas := gas + (w->>'gasplatz')::float8;
    for k in 1..nr loop
      mult := 1;
      if grund_roh ? res[k] then mult := f_berg; end if;
      if g.typ = 'treibhaus' and res[k] = 'Nahrung' then mult := 1 + fb * f_agrar; end if;
      mult := mult * (1 + u_bonus) * case when u_ertrag_geb ? g.typ then 1 - u_ertrag else 1 end;
      erz := erz || case when w->'erzeugt' ? res[k] then (w->'erzeugt'->>res[k])::float8 * mult * lf
                    * case when gehalt_roh ? res[k] and g.braucht_vorkommen is null
                           then public._gehalt(p_user, g.q, g.r, res[k]) else 1 end
                    else 0 end;
      ver := ver || coalesce((w->'verbraucht'->>res[k])::float8, 0) * lf
                    * case when g.typ = 'treibhaus' and res[k] = 'Wasser' then greatest(0, 1 - fb * f_agrar) else 1 end;
    end loop;
  end loop;

  inp := array_fill(1::float8, array[nr]);
  for iter in 1..10 loop
    -- Versorgung der Bewohner: Fehlt Nahrung oder Wasser, arbeiten entsprechend weniger
    versorgung := 1;
    for k in 1..nr loop
      if bedarf ? res[k] then versorgung := least(versorgung, inp[k]); end if;
    end loop;
    -- Arbeitskräfte nach Priorität verteilen
    wr_t := array[1,1,1]; rest := greatest(0, bew * versorgung * (1 - u_arbeit) - reise_arb);
    for p in 1..3 loop
      if arb_t[p] > 0 then
        wr_t[p] := least(1, rest / arb_t[p]);
        rest := greatest(0, rest - arb_t[p] * wr_t[p]);
      end if;
    end loop;
    -- Energie erzeugen
    e_prod := 0; e_bed := 0; ed_t := array[0,0,0];
    for i in 1..nb loop
      inpmin := 1;
      for k in 1..nr loop
        if ver[(i-1)*nr+k] > 0 then inpmin := least(inpmin, inp[k]); end if;
      end loop;
      base := case when arb[i] > 0 then wr_t[pri[i]] else 1 end;
      if en[i] > 0 then e_prod := e_prod + en[i] * base * inpmin;
      elsif en[i] < 0 then e_bed := e_bed - en[i]; ed_t[pri[i]] := ed_t[pri[i]] - en[i]; end if;
    end loop;
    -- Energie nach Priorität verteilen
    er_t := array[1,1,1]; rest := e_prod;
    for p in 1..3 loop
      if ed_t[p] > 0 then
        er_t[p] := least(1, rest / ed_t[p]);
        rest := greatest(0, rest - ed_t[p] * er_t[p]);
      end if;
    end loop;

    prod := array_fill(0::float8, array[nr]); dem := array_fill(0::float8, array[nr]);
    for i in 1..nb loop
      base := case when arb[i] > 0 then wr_t[pri[i]] else 1 end;
      if en[i] < 0 then base := least(base, er_t[pri[i]]); end if;
      inpmin := 1;
      for k in 1..nr loop
        if ver[(i-1)*nr+k] > 0 then inpmin := least(inpmin, inp[k]); end if;
      end loop;
      for k in 1..nr loop
        prod[k] := prod[k] + erz[(i-1)*nr+k] * base * inpmin;
        dem[k]  := dem[k]  + ver[(i-1)*nr+k] * base;
      end loop;
    end loop;
    -- Bewohner essen und trinken
    for k in 1..nr loop
      if bedarf ? res[k] then dem[k] := dem[k] + bew * (bedarf->>res[k])::float8; end if;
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

  for i in 1..nb loop
    base := case when arb[i] > 0 then wr_t[pri[i]] else 1 end;
    if en[i] < 0 then base := least(base, er_t[pri[i]]); end if;
    inpmin := 1;
    for k in 1..nr loop
      if ver[(i-1)*nr+k] > 0 then inpmin := least(inpmin, inp[k]); end if;
    end loop;
    effs := effs || jsonb_build_object(ids[i]::text, base * inpmin);
    f_rate := f_rate + pkt[i] * base * inpmin;
  end loop;

  -- Laufende Forschungen und Erkundungen bekommen, was die Gebäude übrig lassen (alles oder nichts, in Startreihenfolge).
  -- Reicht es nicht, pausieren sie.
  w_rest := bew * versorgung * (1 - u_arbeit) - reise_arb;
  for p in 1..3 loop w_rest := w_rest - arb_t[p] * wr_t[p]; end loop;
  e_rest := e_prod;
  for p in 1..3 loop e_rest := e_rest - ed_t[p] * er_t[p]; end loop;
  w_rest := greatest(0, w_rest); e_rest := greatest(0, e_rest);
  for a in select x.art, x.id, x.b from (
      select 'f' as art, fa.id, fa.start, public._forschung_bedarf(fa.forschung, fa.ziel_stufe) as b
        from public.forschungsauftraege fa where fa.user_id = p_user and fa.start is not null
      union all
      select 'e', ea.id, ea.start, public._regel('erkundung_bedarf')
        from public.erkundungen ea where ea.user_id = p_user and ea.start is not null) x
    order by x.start, x.art, x.id loop
    if (a.b->>'arbeiter')::float8 <= w_rest + 1e-9 and (a.b->>'energie')::float8 * f_netz <= e_rest + 1e-9 then
      w_rest := w_rest - (a.b->>'arbeiter')::float8; e_rest := e_rest - (a.b->>'energie')::float8 * f_netz;
      a_arb := a_arb + (a.b->>'arbeiter')::float8; a_en := a_en + (a.b->>'energie')::float8 * f_netz;
      if a.art = 'f' then f_aktiv := f_aktiv || a.id; else e_aktiv := e_aktiv || a.id; end if;
    else
      if a.art = 'f' then f_pause := f_pause || a.id; else e_pause := e_pause || a.id; end if;
    end if;
  end loop;

  for k in 1..nr loop
    erz_j := erz_j || jsonb_build_object(res[k], prod[k]);
    ver_j := ver_j || jsonb_build_object(res[k], dem[k] * inp[k]);
    raten := raten || jsonb_build_object(res[k], prod[k] - dem[k] * inp[k]);
  end loop;

  return jsonb_build_object(
    'raten', raten, 'erzeugt', erz_j, 'verbraucht', ver_j,
    'energie_erzeugt', e_prod, 'energie_bedarf', e_bed + a_en,
    'energie_anteil', case when e_bed <= 0 then 1 else least(1, e_prod / e_bed) end,
    'bewohner', bew, 'arbeiter_bedarf', arb_sum + a_arb + reise_arb, 'reise_arbeiter', reise_arb,
    'auftraege_bedarf', jsonb_build_object('arbeiter', a_arb, 'energie', a_en),
    'frei', jsonb_build_object('arbeiter', w_rest, 'energie', e_rest),
    'forschung_aktiv', to_jsonb(f_aktiv), 'forschung_pausiert', to_jsonb(f_pause),
    'erkundung_aktiv', to_jsonb(e_aktiv), 'erkundung_pausiert', to_jsonb(e_pause),
    'arbeiter_anteil', case when arb_sum <= 0 then 1 else least(1, bew / arb_sum) end,
    'lagerplatz', lager, 'gasplatz', gas, 'versorgung', versorgung, 'leistung', effs,
    'forschung_rate', f_rate,
    'umwelt', jsonb_build_object('wert', u_wert, 'ausstoss', u_aus, 'natur', public._regel('umwelt_natur'),
      'stufe', u_st, 'nachbarn', u_nachbarn));
end $$;

create or replace function public._fortschreiben(p_user uuid, p_bis double precision) returns void
language plpgsql set search_path = '' as $$
declare
  res text[] := array(select jsonb_array_elements_text(public._regel('rohstoffe')));
  t float8; v jsonb; bil jsonb; cap float8; cap_lager float8; cap_gas float8; tn float8; tb float8;
  rate float8; s float8; neu float8; k int; runde int := 0;
  fp float8; fmax float8; tf float8; te float8; fpause bigint[]; epause bigint[];
begin
  loop
    runde := runde + 1;
    select spielzeit, vorrat, forschungspunkte into t, v, fp from public.spielstaende where user_id = p_user for update;
    bil := public._bilanz(p_user, v);
    cap_lager := (bil->>'lagerplatz')::float8;
    cap_gas := (bil->>'gasplatz')::float8;
    tn := p_bis;
    select min(bau_ende) into tb from public.bauauftraege where user_id = p_user and bau_ende is not null;
    if tb is not null then tn := least(tn, greatest(tb, t)); end if;
    fpause := array(select jsonb_array_elements_text(bil->'forschung_pausiert'))::bigint[];
    epause := array(select jsonb_array_elements_text(bil->'erkundung_pausiert'))::bigint[];
    select min(ende) into tf from public.forschungsauftraege where user_id = p_user and ende is not null and id <> all(fpause);
    if tf is not null then tn := least(tn, greatest(tf, t)); end if;
    select min(ende) into te from public.erkundungen where user_id = p_user and ende is not null and id <> all(epause);
    if te is not null then tn := least(tn, greatest(te, t)); end if;
    select min(ende) into te from public.expeditionen where user_id = p_user and not abgeschlossen;
    if te is not null then tn := least(tn, greatest(te, t)); end if;
    for k in 1..array_length(res, 1) loop
      cap := case when public._regel('tank_rohstoffe') ? res[k] then cap_gas else cap_lager end;
      rate := (bil->'raten'->>res[k])::float8 / 3600;
      s := coalesce((v->>res[k])::float8, 0);
      if rate < 0 and s > 1e-6 then tn := least(tn, t + s / -rate); end if;
      if rate > 0 and s < cap - 1e-6 then tn := least(tn, t + (cap - s) / rate); end if;
    end loop;
    if tn < t then tn := t; end if;

    for k in 1..array_length(res, 1) loop
      cap := case when public._regel('tank_rohstoffe') ? res[k] then cap_gas else cap_lager end;
      rate := (bil->'raten'->>res[k])::float8 / 3600;
      s := coalesce((v->>res[k])::float8, 0);
      neu := s + rate * (tn - t);
      if rate > 0 then neu := least(neu, greatest(cap, s)); end if;
      if neu < 1e-6 then neu := 0; end if;
      if abs(neu - cap) < 1e-6 then neu := cap; end if;
      v := v || jsonb_build_object(res[k], neu);
    end loop;

    -- Forschungspunkte: wachsen bis zum Vorrat (ein höherer Stand bleibt, sinkt aber nicht durch das Limit)
    fmax := public._forschung_vorrat_max(p_user);
    if fp < fmax then fp := least(fmax, fp + (bil->>'forschung_rate')::float8 / 3600 * (tn - t)); end if;

    update public.spielstaende set vorrat = v, spielzeit = tn, forschungspunkte = fp where user_id = p_user;
    -- Pausierte Forschungen und Erkundungen (zu wenig Arbeiter oder Energie): ihre Zeit läuft nicht weiter
    if tn > t then
      update public.forschungsauftraege set start = start + (tn - t), ende = ende + (tn - t) where id = any(fpause);
      update public.erkundungen set start = start + (tn - t), ende = ende + (tn - t) where id = any(epause);
    end if;
    perform public._auftraege_abschliessen(p_user, tn);
    perform public._forschung_abschliessen(p_user, tn);
    perform public._erkundung_abschliessen(p_user, tn);
    perform public._expeditionen_abschliessen(p_user, tn);

    exit when tn >= p_bis or runde > 5000;
  end loop;
end $$;

create or replace function public._stand(p_user uuid) returns jsonb
language sql stable set search_path = '' as $$
  select jsonb_build_object(
    'spielzeit', s.spielzeit, 'zeitfaktor', s.zeitfaktor, 'ringe', s.ringe, 'vorrat', s.vorrat,
    'bilanz', public._bilanz(p_user, s.vorrat),
    'leistung_stufen', public._regel('leistung_stufen'),
    'expedition', public._expedition_stand(p_user),
    'bauliste_plaetze', jsonb_build_object(
      'gleichzeitig', public._regel('auftraege_gleichzeitig'), 'warteplaetze', public._regel('auftraege_warteplaetze')),
    'abriss_erstattung', public._regel('abriss_erstattung'),
    'vorkommen_bonus', public._regel('vorkommen_bonus'),
    'verbrauch_pro_bewohner', public._regel('verbrauch_pro_bewohner'),
    'tank_rohstoffe', public._regel('tank_rohstoffe'),
    'gehalt_rohstoffe', public._regel('gehalt_rohstoffe'),
    'gehalt_stufen', public._regel('gehalt_stufen'),
    -- Gehalt nur für bekannte Kacheln; unerkundete zeigen nur den Rohstoff, den eine Mine dort abbaut
    'gehalt', (
      select jsonb_agg(jsonb_build_object('q', a.q, 'r', b.r, 'voll', k.voll, 'g', coalesce((
        select jsonb_object_agg(roh, public._gehalt(p_user, a.q, b.r, roh))
        from jsonb_array_elements_text(public._regel('gehalt_rohstoffe')) as roh
        where k.voll or exists (select 1 from public.gebaeude g join public.gebaeude_typen t on t.id = g.typ
                                where g.user_id = p_user and g.q = a.q and g.r = b.r and t.erzeugt ? roh
                                  and t.braucht_vorkommen is null)), '{}')))
      from generate_series(-s.ringe, s.ringe) as a(q), generate_series(-s.ringe, s.ringe) as b(r)
      cross join lateral (select public._kachel_bekannt(p_user, a.q, b.r) as voll) k
      where (abs(a.q) + abs(b.r) + abs(a.q + b.r)) / 2 between 1 and s.ringe),
    'erkundung', jsonb_build_object(
      'bekannt_bis', public._regel('erkundung_bekannt_bis'),
      'stufe', public._forschung_stufe(p_user, 'K4'),
      'gleichzeitig', public._forschung_stufe(p_user, 'K4'),
      'warteplaetze', public._regel('erkundung_warteplaetze'),
      'kosten', public._regel('erkundung_kosten'), 'punkte', public._regel('erkundung_punkte'),
      'kosten_faktor', public._regel('erkundung_kosten_faktor'), 'bedarf', public._regel('erkundung_bedarf'),
      'auftraege', coalesce((select jsonb_agg(jsonb_build_object('id', e.id, 'q', e.q, 'r', e.r,
          'start', e.start, 'ende', e.ende, 'dauer', public._erkundung_dauer(p_user, e.q, e.r))
          order by (e.start is null), e.ende, e.id)
        from public.erkundungen e where e.user_id = p_user), '[]')),
    'forschung', jsonb_build_object(
      'punkte', s.forschungspunkte,
      'vorrat_max', public._forschung_vorrat_max(p_user),
      'warteplaetze', (select count(distinct g.typ) + 1 from public.gebaeude g where g.user_id = p_user and g.stufe >= 1
                       and g.typ in (select distinct labor from public.forschung_typen)),
      'labore', (select jsonb_agg(jsonb_build_object('typ', l.labor, 'name', t.name,
                   'stufe', public._labor_stufe(p_user, l.labor),
                   'freischaltung', t.freischaltung) order by t.reihenfolge)
                 from (select distinct labor from public.forschung_typen) l join public.gebaeude_typen t on t.id = l.labor),
      'liste', (select jsonb_agg(jsonb_build_object(
          'id', f.id, 'name', f.name, 'labor', f.labor, 'beschreibung', f.beschreibung,
          'wirkung_aktiv', f.wirkung_aktiv, 'stufe', public._forschung_stufe(p_user, f.id), 'hoechststufe', f.hoechststufe,
          'voraussetzungen', (select coalesce(jsonb_agg(jsonb_build_object('id', v, 'name', t.name,
              'fertig', public._forschung_stufe(p_user, v) >= 1)), '[]')
            from unnest(f.voraussetzungen) v join public.forschung_typen t on t.id = v),
          'baumstufe', f.baumstufe,
          'naechste', case when n.stufe <= f.hoechststufe then
            public._forschung_kosten(f.id, n.stufe) || jsonb_build_object('stufe', n.stufe,
              'bedarf', public._forschung_bedarf(f.id, n.stufe),
              'dauer', public._forschung_dauer(p_user, f.id, n.stufe)) end,
          'sperre', public._forschung_sperre(p_user, f.id)) order by f.labor, f.reihenfolge)
        from public.forschung_typen f cross join lateral (select public._forschung_naechste(p_user, f.id) as stufe) n),
      'auftraege', coalesce((select jsonb_agg(jsonb_build_object(
          'id', a.id, 'forschung', a.forschung, 'name', f.name, 'ziel_stufe', a.ziel_stufe, 'labor', a.labor,
          'start', a.start, 'ende', a.ende, 'kosten', a.kosten, 'punkte', a.punkte,
          'dauer', public._forschung_dauer(p_user, a.forschung, a.ziel_stufe),
          'bedarf', public._forschung_bedarf(a.forschung, a.ziel_stufe),
          'abbrechbar', a.ziel_stufe = (select max(a2.ziel_stufe) from public.forschungsauftraege a2
                                        where a2.user_id = p_user and a2.forschung = a.forschung))
          order by (a.start is null), a.ende, a.id)
        from public.forschungsauftraege a join public.forschung_typen f on f.id = a.forschung
        where a.user_id = p_user), '[]')),
    'gebaeude', coalesce((
      select jsonb_agg(jsonb_build_object(
        'id', g.id, 'typ', g.typ, 'name', t.name, 'q', g.q, 'r', g.r, 'stufe', g.stufe,
        'prioritaet', g.prioritaet, 'leistung', g.leistung,
        'werte', case when g.stufe > 0 then public._werte(g.typ, g.stufe) end,
        'naechste', case when n.stufe <= t.hoechststufe then jsonb_build_object(
          'stufe', n.stufe, 'kosten', public._kosten(g.typ, n.stufe),
          'bauzeit', public._bauzeit(n.stufe), 'werte', public._werte(g.typ, n.stufe)) end,
        'abriss', case when g.typ <> 'arche' and g.stufe >= 1 then (
          select jsonb_object_agg(key, round(value::numeric * (public._regel('abriss_erstattung'))::text::numeric))
          from jsonb_each_text(public._kosten(g.typ, g.stufe))) end,
        'umzug', case when g.typ <> 'arche' and g.stufe >= 1 then (
          select jsonb_object_agg(key, round(value::numeric * (public._regel('umzug_kosten'))::text::numeric))
          from jsonb_each_text(public._kosten(g.typ, g.stufe))) end,
        'braucht_vorkommen', t.braucht_vorkommen
      ) order by g.id)
      from public.gebaeude g
      join public.gebaeude_typen t on t.id = g.typ
      cross join lateral (select public._naechste_stufe(g.id) as stufe) n
      where g.user_id = p_user), '[]'),
    'auftraege', coalesce((
      select jsonb_agg(jsonb_build_object(
        'id', b.id, 'gebaeude_id', b.gebaeude_id, 'name', t.name, 'q', g.q, 'r', g.r,
        'ziel_stufe', b.ziel_stufe, 'kosten', b.kosten, 'bau_start', b.bau_start, 'bau_ende', b.bau_ende,
        'bauzeit', public._bauzeit(b.ziel_stufe),
        'abbrechbar', b.ziel_stufe = (select max(b2.ziel_stufe) from public.bauauftraege b2 where b2.gebaeude_id = b.gebaeude_id)
      ) order by (b.bau_ende is null), b.bau_ende, b.id)
      from public.bauauftraege b
      join public.gebaeude g on g.id = b.gebaeude_id
      join public.gebaeude_typen t on t.id = g.typ
      where b.user_id = p_user), '[]'),
    'vorkommen', coalesce((
      select jsonb_agg(jsonb_build_object('q', v.q, 'r', v.r, 'rohstoff', v.rohstoff))
      from public.vorkommen v where v.user_id = p_user
        and (public._kachel_bekannt(p_user, v.q, v.r) or exists (select 1 from public.gebaeude g
             join public.gebaeude_typen t on t.id = g.typ
             where g.user_id = p_user and g.q = v.q and g.r = v.r and t.braucht_vorkommen = v.rohstoff))), '[]'),
    'bauliste', (
      select jsonb_agg(jsonb_build_object(
        'typ', t.id, 'name', t.name, 'kosten', public._kosten(t.id, 1),
        'bauzeit', public._bauzeit(1), 'werte', public._werte(t.id, 1),
        'frei', public._freigeschaltet(p_user, t.id),
        'freischaltung', case when t.freischaltung is not null then jsonb_build_object(
          'name', (select t2.name from public.gebaeude_typen t2 where t2.id = t.freischaltung->>'typ'),
          'stufe', t.freischaltung->'stufe') end,
        'forschung', case when t.forschung is not null then jsonb_build_object(
          'id', t.forschung, 'name', (select f.name from public.forschung_typen f where f.id = t.forschung),
          'fertig', public._forschung_stufe(p_user, t.forschung) >= 1) end,
        'einmalig_gebaut', t.einmalig and exists (select 1 from public.gebaeude g2 where g2.user_id = p_user and g2.typ = t.id),
        'braucht_vorkommen', t.braucht_vorkommen) order by t.reihenfolge)
      from public.gebaeude_typen t where t.baubar))
  from public.spielstaende s where s.user_id = p_user
$$;

create or replace function public.spiel_bauen(p_typ text, p_q int, p_r int) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare u uuid := auth.uid(); st record; gid bigint; k jsonb;
begin
  perform public._aktualisieren(u);
  select * into st from public.spielstaende where user_id = u;
  if not exists (select 1 from public.gebaeude_typen where id = p_typ and baubar) then
    raise exception 'Unbekanntes Gebäude';
  end if;
  if exists (select 1 from public.gebaeude_typen t where t.id = p_typ and t.einmalig)
     and exists (select 1 from public.gebaeude where user_id = u and typ = p_typ) then
    raise exception 'Dieses Gebäude gibt es nur einmal. Baue es lieber aus.';
  end if;
  if not public._freigeschaltet(u, p_typ) then
    raise exception 'Dieses Gebäude ist noch nicht freigeschaltet.';
  end if;
  if exists (select 1 from public.gebaeude_typen t where t.id = p_typ and t.braucht_vorkommen is not null)
     and not public._kachel_bekannt(u, p_q, p_r) then
    raise exception 'Diese Kachel ist noch nicht erkundet.';
  end if;
  if exists (select 1 from public.gebaeude_typen t where t.id = p_typ and t.braucht_vorkommen is not null
             and not exists (select 1 from public.vorkommen v where v.user_id = u and v.q = p_q and v.r = p_r
                             and v.rohstoff = t.braucht_vorkommen)) then
    raise exception 'Dieses Gebäude geht nur auf einem passenden Vorkommen-Feld.';
  end if;
  if (abs(p_q) + abs(p_r) + abs(p_q + p_r)) / 2 > st.ringe then
    raise exception 'Diese Kachel ist noch nicht bebaubar';
  end if;
  if exists (select 1 from public.gebaeude where user_id = u and q = p_q and r = p_r) then
    raise exception 'Kachel ist schon belegt';
  end if;
  perform public._platz_in_bauliste(u);
  k := public._kosten(p_typ, 1);
  perform public._bezahlen(u, k);
  insert into public.gebaeude (user_id, typ, q, r, stufe) values (u, p_typ, p_q, p_r, 0) returning id into gid;
  insert into public.bauauftraege (user_id, gebaeude_id, ziel_stufe, kosten) values (u, gid, 1, k);
  perform public._auftraege_starten(u, st.spielzeit);
  return public._stand(u);
end $$;

revoke execute on function public._kontinent_regel(text), public._kontinent_seed(uuid),
  public._kontinent_gelaende(text, int, int), public._kontinent_bekannt(uuid, int, int),
  public._feld_abstand(int, int), public._reise(int, int), public._zentrum_stufe(uuid),
  public._expeditionen_abschliessen(uuid, double precision), public._expedition_stand(uuid)
  from public, anon, authenticated;
grant execute on function public.spiel_kontinent(), public.spiel_trupp_ausbilden(), public.spiel_expedition(int, int)
  to authenticated;
