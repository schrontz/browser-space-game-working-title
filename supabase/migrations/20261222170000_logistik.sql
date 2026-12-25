-- Kontinent Schritt 6: Logistikzentrum, einzelne Lieferungen und feste Routen (Lutz, 22.12.2026, Konzept docs/kontinent.md).
-- - Logistikzentrum: 500 Ferrit, 300 Gestein, 100 Stahl; −30 Energie, 4 Arbeiter; 1 Transporter je Stufe,
--   Ladung 1.000, +32 % je Stufe. Freigeschaltet mit der Forschung Siedlerkapsel. Jede Siedlung braucht ihr eigenes.
-- - Fahrzeit 30 Minuten pro Feld. Unterwegs bindet ein Transporter 10 Arbeiter (Lutz) und ❓ 20 Energie der Startsiedlung.
-- - ❓ Der Transporter fährt danach leer zurück (gleiche Zeit) und ist erst dann wieder frei.
-- - Feste Routen: alle X Stunden eine Ladung. ❓ Fehlt etwas, fällt die Fahrt aus und es wird beim nächsten Mal neu versucht.
-- - Es geht nichts verloren. Energie und Bewohner lassen sich nicht verschicken.

insert into public.gebaeude_typen (id, name, reihenfolge, kosten, energie, arbeiter, hoechststufe, forschung)
values ('logistikzentrum', 'Logistikzentrum', 28, '{"Ferrit":500,"Gestein":300,"Stahl":100}', -30, 4, 10, 'K5')
on conflict (id) do nothing;

-- Regeln: kopiert aus der jüngsten Fassung, ergänzt um die Transporte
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
    -- Höhlen
    when 'hoehle_anteil' then '0.25'::jsonb           -- ❓ etwa jedes vierte Feld (nicht auf See)
    when 'hoehle_verlust' then '0.08'::jsonb          -- ersetzt das normale Risiko der Reise
    when 'hoehle_menge_min' then '500'::jsonb
    when 'hoehle_menge_max' then '1500'::jsonb
    when 'hoehle_rohstoffe' then '["Ferrit","Quarzit","Gestein","Kohle"]'::jsonb  -- ❓
    -- Siedlungen
    when 'siedlungen_max' then '4'::jsonb
    when 'kacheln_max' then '610'::jsonb              -- alle freigeschalteten Ringe aller Siedlungen zusammen
    when 'ringe_max' then '10'::jsonb                 -- Arche höchstens 8 Ringe, mit Landvermessung 10
    when 'kapsel_kosten' then '{"Ferrit":5000,"Gestein":3000,"Stahl":500}'::jsonb  -- jede weitere das Doppelte
    when 'kapsel_bauzeit' then '14400'::jsonb         -- 4 Stunden; ❓ eine nach der anderen
    when 'kapsel_reise_feld' then '3600'::jsonb       -- 1 Stunde pro Feld
    -- Transporte
    when 'transport_ladung' then '1000'::jsonb        -- Stufe 1, +32 % je Stufe
    when 'transport_fahrt_feld' then '1800'::jsonb    -- 30 Minuten pro Feld
    when 'transport_arbeiter' then '10'::jsonb        -- unterwegs gebunden (Lutz)
    when 'transport_energie' then '20'::jsonb         -- ❓ unterwegs gebunden
    when 'siedlungsplatz_anteil' then '0.5'::jsonb    -- ❓ etwa jedes zweite Feld mit Ebene, Wald oder Hügel
  end
$$;

create table public.transporte (
  id bigint generated always as identity primary key,
  user_id uuid not null references public.spielstaende (user_id) on delete cascade,  -- Startsiedlung
  ort_nach uuid not null references public.spielstaende (user_id) on delete cascade,
  ladung jsonb not null,
  start double precision not null,
  ankunft double precision not null,
  zurueck double precision not null,
  geliefert boolean not null default false,
  frei boolean not null default false,        -- Transporter wieder zu Hause
  route_id bigint
);
create index on public.transporte (user_id);
create index on public.transporte (ort_nach);
alter table public.transporte enable row level security;

create table public.routen (
  id bigint generated always as identity primary key,
  user_id uuid not null references public.spielstaende (user_id) on delete cascade,  -- Startsiedlung
  ort_nach uuid not null references public.spielstaende (user_id) on delete cascade,
  rohstoff text not null,
  menge double precision not null check (menge > 0),
  intervall double precision not null check (intervall > 0),   -- Spielsekunden
  naechste double precision not null,
  meldung text
);
create index on public.routen (user_id);
alter table public.routen enable row level security;

create or replace function public._logistik_stufe(p_ort uuid) returns int
language sql stable set search_path = '' as $$
  select coalesce(max(stufe), 0) from public.gebaeude where user_id = p_ort and typ = 'logistikzentrum'
$$;

create or replace function public._transport_ladung_max(p_ort uuid) returns double precision
language sql stable set search_path = '' as $$
  select case when public._logistik_stufe(p_ort) < 1 then 0
    else (public._kontinent_regel('transport_ladung'))::text::float8 * power(1.32, public._logistik_stufe(p_ort) - 1) end
$$;

-- Einen Transport starten; gibt null zurück, wenn es klappt, sonst den Grund
create or replace function public._transport_starten(p_von uuid, p_nach uuid, p_ladung jsonb, p_zeit double precision, p_route bigint)
returns text language plpgsql set search_path = '' as $$
declare v jsonb; fr jsonb; d int; kv record; summe float8 := 0; a int[]; b int[];
begin
  if p_von = p_nach then return 'Start und Ziel sind dieselbe Siedlung.'; end if;
  if public._spieler(p_von) <> public._spieler(p_nach) then return 'Diese Siedlung gehört dir nicht.'; end if;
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
end $$;

-- Ankommende Lieferungen, heimkehrende Transporter, fällige Routen (jeweils in der Zeit der betroffenen Siedlung)
create or replace function public._transporte_abschliessen(p_ort uuid, p_zeit double precision) returns void
language plpgsql set search_path = '' as $$
declare t record; ro record; grund text;
begin
  for t in select * from public.transporte where ort_nach = p_ort and not geliefert and ankunft <= p_zeit + 1e-9 order by ankunft, id loop
    perform public._gutschreiben(p_ort, t.ladung);
    update public.transporte set geliefert = true where id = t.id;
  end loop;
  update public.transporte set frei = true where user_id = p_ort and not frei and zurueck <= p_zeit + 1e-9;
  delete from public.transporte where user_id = p_ort and frei and geliefert;
  for ro in select * from public.routen where user_id = p_ort and naechste <= p_zeit + 1e-9 order by naechste, id loop
    grund := public._transport_starten(p_ort, ro.ort_nach, jsonb_build_object(ro.rohstoff, ro.menge), ro.naechste, ro.id);
    update public.routen set naechste = ro.naechste + ro.intervall,
      meldung = case when grund is null then null else 'Letzte Fahrt fiel aus: ' || grund end where id = ro.id;
  end loop;
end $$;

-- Transporte und Routen einer Siedlung für die Anzeige
create or replace function public._logistik_stand(p_ort uuid) returns jsonb
language sql stable set search_path = '' as $$
  select jsonb_build_object(
    'stufe', public._logistik_stufe(p_ort),
    'ladung_max', public._transport_ladung_max(p_ort),
    'fahrt_feld', public._kontinent_regel('transport_fahrt_feld'),
    'arbeiter', public._kontinent_regel('transport_arbeiter'),
    'energie', public._kontinent_regel('transport_energie'),
    'unterwegs', coalesce((select jsonb_agg(jsonb_build_object('id', t.id, 'von', t.user_id, 'nach', t.ort_nach, 'ladung', t.ladung,
        'start', t.start, 'ankunft', t.ankunft, 'zurueck', t.zurueck, 'geliefert', t.geliefert, 'route', t.route_id) order by t.ankunft)
      from public.transporte t where (t.user_id = p_ort and not t.frei) or (t.ort_nach = p_ort and not t.geliefert)), '[]'),
    'routen', coalesce((select jsonb_agg(jsonb_build_object('id', r.id, 'nach', r.ort_nach, 'rohstoff', r.rohstoff, 'menge', r.menge,
        'intervall', r.intervall, 'naechste', r.naechste, 'meldung', r.meldung) order by r.id)
      from public.routen r where r.user_id = p_ort), '[]'))
$$;

-- Einzelne Lieferung
create or replace function public.spiel_liefern(p_nach uuid, p_rohstoff text, p_menge double precision) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare u uuid := public._ort(); st record; grund text;
begin
  perform public._alle_aktualisieren(public._spieler(u));
  select * into st from public.spielstaende where user_id = u for update;
  grund := public._transport_starten(u, p_nach, jsonb_build_object(p_rohstoff, p_menge), st.spielzeit, null);
  if grund is not null then raise exception '%', grund; end if;
  return public._stand(u);
end $$;

-- Feste Route anlegen (erste Fahrt sofort) oder löschen
create or replace function public.spiel_route(p_nach uuid, p_rohstoff text, p_menge double precision, p_stunden double precision) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare u uuid := public._ort(); st record;
begin
  perform public._alle_aktualisieren(public._spieler(u));
  select * into st from public.spielstaende where user_id = u for update;
  if not (p_nach = any(public._siedlungen(public._spieler(u)))) or p_nach = u then raise exception 'Ungültiges Ziel.'; end if;
  if not (public._regel('rohstoffe') ? p_rohstoff) then raise exception 'Unbekannter Rohstoff.'; end if;
  if p_menge <= 0 or p_menge > public._transport_ladung_max(u) + 1e-9 then
    raise exception 'Menge zwischen 1 und % (so viel fasst ein Transporter).', round(public._transport_ladung_max(u));
  end if;
  if p_stunden < 1 then raise exception 'Höchstens eine Fahrt pro Stunde.'; end if;
  insert into public.routen (user_id, ort_nach, rohstoff, menge, intervall, naechste)
    values (u, p_nach, p_rohstoff, p_menge, p_stunden * 3600, st.spielzeit);
  perform public._transporte_abschliessen(u, st.spielzeit);
  return public._stand(u);
end $$;

create or replace function public.spiel_route_loeschen(p_route bigint) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare u uuid := public._ort();
begin
  perform public._alle_aktualisieren(public._spieler(u));
  delete from public.routen where id = p_route and user_id = u;
  return public._stand(u);
end $$;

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
  reise_arb float8 := case when p_user = public._expeditionsort(public._spieler(p_user)) then
                      (select count(*) from public.expeditionen ex where ex.user_id = public._spieler(p_user) and not ex.abgeschlossen)
                      * (public._kontinent_regel('reise_arbeiter'))::text::float8 else 0 end;
  -- Transporter unterwegs: binden Arbeiter und Energie der Startsiedlung
  tr_n float8 := (select count(*) from public.transporte tr where tr.user_id = p_user and not tr.frei);
  tr_arb float8 := tr_n * (public._kontinent_regel('transport_arbeiter'))::text::float8;
  tr_en float8 := tr_n * (public._kontinent_regel('transport_energie'))::text::float8;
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
    wr_t := array[1,1,1]; rest := greatest(0, bew * versorgung * (1 - u_arbeit) - reise_arb - tr_arb);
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
    er_t := array[1,1,1]; rest := greatest(0, e_prod - tr_en);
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
  w_rest := bew * versorgung * (1 - u_arbeit) - reise_arb - tr_arb;
  for p in 1..3 loop w_rest := w_rest - arb_t[p] * wr_t[p]; end loop;
  e_rest := e_prod - tr_en;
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
    'energie_erzeugt', e_prod, 'energie_bedarf', e_bed + a_en + tr_en,
    'energie_anteil', case when e_bed <= 0 then 1 else least(1, e_prod / e_bed) end,
    'bewohner', bew, 'arbeiter_bedarf', arb_sum + a_arb + reise_arb + tr_arb, 'reise_arbeiter', reise_arb,
    'transport_bedarf', jsonb_build_object('arbeiter', tr_arb, 'energie', tr_en),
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
    select min(ende) into te from public.expeditionen where user_id = public._spieler(p_user) and not abgeschlossen
      and p_user = public._expeditionsort(public._spieler(p_user));
    if te is not null then tn := least(tn, greatest(te, t)); end if;
    -- Transporte: Ankunft hier, Rückkehr hierher, fällige Routen von hier
    select min(x) into te from (
      select min(ankunft) x from public.transporte where ort_nach = p_user and not geliefert
      union all select min(zurueck) from public.transporte where user_id = p_user and not frei
      union all select min(naechste) from public.routen where user_id = p_user) z;
    if te is not null then tn := least(tn, greatest(te, t)); end if;
    select min(ende) into te from public.kapseln where user_id = public._spieler(p_user) and ende is not null
      and p_user = public._expeditionsort(public._spieler(p_user));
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
    perform public._kapseln_abschliessen(p_user, tn, p_bis);
    perform public._transporte_abschliessen(p_user, tn);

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
    -- Siedlungen des Spielers und gemeinsamer Kachelvorrat
    'siedlung', p_user,
    'siedlungen', (select jsonb_agg(jsonb_build_object('id', o, 'x', (public._ort_lage(o))[1], 'y', (public._ort_lage(o))[2],
        'name', coalesce((select name from public.siedlungen where id = o), 'Hauptsiedlung'),
        'ringe', (select ringe from public.spielstaende where user_id = o)) order by i)
      from unnest(public._siedlungen(public._spieler(p_user))) with ordinality u(o, i)),
    'logistik', public._logistik_stand(p_user),
    'kacheln', jsonb_build_object('genutzt', public._kacheln_genutzt(public._spieler(p_user)),
      'max', public._kontinent_regel('kacheln_max')),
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
    'forschung', public._forschung_stand(public._forschungsort(public._spieler(p_user))),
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
        'einmalig_gebaut', t.einmalig and exists (select 1 from public.gebaeude g2
          where g2.user_id = any(public._siedlungen(public._spieler(p_user))) and g2.typ = t.id),
        'braucht_vorkommen', t.braucht_vorkommen) order by t.reihenfolge)
      from public.gebaeude_typen t where t.baubar))
  from public.spielstaende s where s.user_id = p_user
$$;

revoke execute on function public._logistik_stufe(uuid), public._transport_ladung_max(uuid),
  public._transport_starten(uuid, uuid, jsonb, double precision, bigint), public._transporte_abschliessen(uuid, double precision),
  public._logistik_stand(uuid) from public, anon, authenticated;
grant execute on function public.spiel_liefern(uuid, text, double precision),
  public.spiel_route(uuid, text, double precision, double precision), public.spiel_route_loeschen(bigint) to authenticated;
