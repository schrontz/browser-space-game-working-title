-- Stromtrassen und Wege (Konzept docs/trassen-wege.md, PR 58; Go von Lutz nach Absprache mit Jan, 22.12.2026).
-- - Strom ist nötig: Ein Gebäude arbeitet nur, wenn Strom auf seiner Kachel ankommt. Ohne Strom steht es still
--   (keine Produktion, kein Verbrauch, keine Arbeiter; Kraftwerke liefern nichts, Wohngebäude und Lager wirken nicht).
-- - Die Arche versorgt ihre 6 Nachbarfelder. Eine Trasse auf einem versorgten Feld versorgt ihr Feld und die Nachbarn
--   (Hochspannung: 2 Felder weit). Trassen dürfen auf Kacheln mit Gebäude oder Weg liegen.
-- - Wege belegen eine freie Kachel. Ist ein Weg über andere Wege mit der Arche oder einem Lager verbunden, arbeiten
--   Produktionsgebäude und Labore direkt daneben besser (Weg 10 %, Straße 15 %, Magnetbahn 20 %; der beste zählt,
--   Arche und Lager zusammen zählen nicht doppelt). ❓ Das Lager muss fertig sein und Strom haben; der Gastank zählt nicht.
-- - Gebaut wird sofort, ohne Bauliste. Abriss gibt die Hälfte zurück.
-- - Umspannwerk (Vorschlag aus dem Projektchat, Go von Lutz 22.12.2026): Trassen funktionieren nur bis 5 Felder um die
--   Arche oder um ein angeschlossenes Umspannwerk. Das Umspannwerk belegt eine Kachel, wird per Trasse angeschlossen,
--   versorgt seine Nachbarn wie die Arche und reicht je Stufe ein Feld weiter. ❓ Kosten 400 Ferrit, 200 Quarzit, 100 Stahl.
-- - ❓ Ab Spielbeginn nötig (Regel strom_ab_arche_stufe = 1). Höher gesetzt, läuft alles darunter ohne Trassen.
-- - Bestehende Spielstände: Jedes Gebäude bekommt kostenlos Trassen bis zur Arche, wo nötig auch ein Umspannwerk,
--   damit nichts stillsteht.
-- Nichts davon gehört zur Welt (alles baut der Spieler), darum kein Seed.

create table public.netz (
  user_id uuid not null references public.spielstaende (user_id) on delete cascade,  -- Siedlung
  q int not null,
  r int not null,
  trasse int not null default 0 check (trasse between 0 and 2),  -- 0 keine, 1 Stromtrasse, 2 Hochspannung
  weg int not null default 0 check (weg between 0 and 3),        -- 0 keiner, 1 Weg, 2 Straße, 3 Magnetbahn
  primary key (user_id, q, r)
);
alter table public.netz enable row level security;
create policy "Eigenes Netz lesen" on public.netz
  for select to authenticated using ((select auth.uid()) = user_id);

-- Regeln. Alle Zahlen ❓ Vorschlag von Claude (docs/trassen-wege.md)
create or replace function public._netz_regel(p_name text) returns jsonb
language sql immutable set search_path = '' as $$
  select case p_name
    when 'strom_ab_arche_stufe' then '1'::jsonb   -- ❓ 1 = ab Spielbeginn; z. B. 3 = erst ab Arche-Stufe 3
    when 'arche_reichweite' then '1'::jsonb       -- die Arche (und jedes Umspannwerk) versorgt ihre direkten Nachbarn
    when 'quelle_reichweite' then '5'::jsonb      -- Trassen funktionieren bis so weit um Arche oder Umspannwerk
    when 'umspannwerk_plus_stufe' then '1'::jsonb -- ab Stufe 2 je Stufe ein Feld weiter
    -- Kosten je Stufe kommen zu den Kosten der Stufen davor dazu
    when 'trasse' then '[
      {"stufe":1,"name":"Stromtrasse","kosten":{"Ferrit":20,"Quarzit":10},"reichweite":1,"forschung":null},
      {"stufe":2,"name":"Hochspannung","kosten":{"Stahl":10},"reichweite":2,"forschung":"E7"}]'::jsonb
    when 'weg' then '[
      {"stufe":1,"name":"Weg","kosten":{"Gestein":30},"bonus":0.10,"forschung":null},
      {"stufe":2,"name":"Straße","kosten":{"Beton":20},"bonus":0.15,"forschung":"W8"},
      {"stufe":3,"name":"Magnetbahn","kosten":{"Stahl":20,"Seltene Erden":10},"bonus":0.20,"forschung":"W9"}]'::jsonb
    when 'felder_max' then '100'::jsonb           -- höchstens so viele Kacheln auf einmal bauen
  end
$$;

-- Umspannwerk: belegt eine Kachel, braucht selbst keine Energie und keine Arbeiter. ❓ Kosten, höchstens Stufe 5
insert into public.gebaeude_typen (id, name, reihenfolge, kosten, hoechststufe)
values ('umspannwerk', 'Umspannwerk', 29, '{"Ferrit":400,"Quarzit":200,"Stahl":100}', 5)
on conflict (id) do nothing;

-- Forschungen für den Ausbau (Laborstufen-Regel: Baumstufe 2 = Labor 3, Baumstufe 3 = Labor 6)
insert into public.forschung_typen (id, name, labor, reihenfolge, baumstufe, hoechststufe, voraussetzungen, beschreibung, wirkung_aktiv) values
  ('E7', 'Hochspannung', 'energielabor',     6, 2, 1, '{W2}',    'Stromtrassen reichen 2 Felder weit (Ausbau je Kachel)', true),
  ('W8', 'Straßenbau',   'wirtschaftslabor', 8, 2, 1, '{W3}',    'Wege zu Straßen ausbauen: +15 % statt +10 %', true),
  ('W9', 'Magnetbahn',   'wirtschaftslabor', 9, 3, 1, '{W8,W4}', 'Straßen zu Magnetbahnen ausbauen: +20 %', true)
on conflict (id) do nothing;

-- Kacheln im Umkreis d um (q, r), als 'q,r'
create or replace function public._umkreis(p_q int, p_r int, p_d int) returns text[]
language sql immutable set search_path = '' as $$
  select array(select (p_q + a.dq) || ',' || (p_r + b.dr) from generate_series(-p_d, p_d) a(dq), generate_series(-p_d, p_d) b(dr)
               where (abs(a.dq) + abs(b.dr) + abs(a.dq + b.dr)) / 2 <= p_d)
$$;

-- Netz einer Siedlung: wo Strom ankommt, welche Trassen und Wege verbunden sind, Wege-Bonus je Kachel
create or replace function public._netz(p_user uuid) returns jsonb
language plpgsql stable set search_path = '' as $$
declare
  aq int; ar int; ast int;
  stufen_t jsonb := public._netz_regel('trasse'); stufen_w jsonb := public._netz_regel('weg');
  strom text[]; vt text[] := '{}'; vw text[] := '{}'; neu boolean; n record; k text; b float8;
  bonus jsonb := '{}'; lager text[];
  -- Quellen: Arche und angeschlossene Umspannwerke, je mit Reichweite für Trassen
  qq int[]; qr int[]; qw int[]; uw text[] := '{}';
  rw int := (public._netz_regel('quelle_reichweite'))::text::int;
  plus int := (public._netz_regel('umspannwerk_plus_stufe'))::text::int;
  nah int := (public._netz_regel('arche_reichweite'))::text::int;
begin
  select g.q, g.r, g.stufe into aq, ar, ast from public.gebaeude g where g.user_id = p_user and g.typ = 'arche' limit 1;
  aq := coalesce(aq, 0); ar := coalesce(ar, 0);
  -- Strom: Umkreis der Arche, dann jede Trasse auf versorgtem Gebiet mit ihrer Reichweite, sofern sie nicht weiter als
  -- quelle_reichweite von der Arche oder einem angeschlossenen Umspannwerk entfernt ist
  strom := public._umkreis(aq, ar, nah);
  qq := array[aq]; qr := array[ar]; qw := array[rw];
  loop
    neu := false;
    for n in select g.q, g.r, g.stufe from public.gebaeude g where g.user_id = p_user and g.typ = 'umspannwerk' and g.stufe >= 1
             order by g.q, g.r loop
      k := n.q || ',' || n.r;
      if k = any(strom) and not k = any(uw) then
        uw := uw || k; neu := true;
        strom := strom || public._umkreis(n.q, n.r, nah);
        qq := qq || n.q; qr := qr || n.r; qw := qw || (rw + plus * (n.stufe - 1));
      end if;
    end loop;
    for n in select x.q, x.r, x.trasse from public.netz x where x.user_id = p_user and x.trasse > 0 order by x.q, x.r loop
      k := n.q || ',' || n.r;
      if k = any(strom) and not k = any(vt)
         and exists (select 1 from generate_subscripts(qq, 1) i where public._feld_abstand(n.q - qq[i], n.r - qr[i]) <= qw[i]) then
        vt := vt || k;
        strom := strom || public._umkreis(n.q, n.r, (stufen_t->(n.trasse - 1)->>'reichweite')::int);
        neu := true;
      end if;
    end loop;
    exit when not neu;
  end loop;
  -- Lager mit Strom: dort dürfen Wege auch anfangen (Wunsch von Lutz)
  lager := array(select g.q || ',' || g.r from public.gebaeude g where g.user_id = p_user and g.typ = 'lager' and g.stufe >= 1
                 and (coalesce(ast, 0) < (public._netz_regel('strom_ab_arche_stufe'))::text::int or (g.q || ',' || g.r) = any(strom)));
  -- Wege: verbunden, wenn sie an die Arche, an ein Lager oder an einen verbundenen Weg grenzen
  loop
    neu := false;
    for n in select x.q, x.r from public.netz x where x.user_id = p_user and x.weg > 0 order by x.q, x.r loop
      k := n.q || ',' || n.r;
      if not k = any(vw) and (public._feld_abstand(n.q - aq, n.r - ar) = 1
          or exists (select 1 from unnest(public._umkreis(n.q, n.r, 1)) u where u = any(vw) or u = any(lager))) then
        vw := vw || k; neu := true;
      end if;
    end loop;
    exit when not neu;
  end loop;
  -- Bonus für die Nachbarn verbundener Wege (der beste zählt)
  for n in select x.q, x.r, x.weg from public.netz x where x.user_id = p_user and x.weg > 0 and (x.q || ',' || x.r) = any(vw) loop
    b := (stufen_w->(n.weg - 1)->>'bonus')::float8;
    foreach k in array public._umkreis(n.q, n.r, 1) loop
      if coalesce((bonus->>k)::float8, 0) < b then bonus := bonus || jsonb_build_object(k, b); end if;
    end loop;
  end loop;
  return jsonb_build_object(
    'aktiv', coalesce(ast, 0) >= (public._netz_regel('strom_ab_arche_stufe'))::text::int,
    'strom', to_jsonb(array(select distinct s from unnest(strom) s order by s)),
    'trassen_verbunden', to_jsonb(vt), 'wege_verbunden', to_jsonb(vw), 'bonus', bonus, 'umspannwerke', to_jsonb(uw),
    'felder', coalesce((select jsonb_agg(jsonb_build_object('q', x.q, 'r', x.r, 'trasse', x.trasse, 'weg', x.weg) order by x.q, x.r)
                        from public.netz x where x.user_id = p_user), '[]'));
end $$;

-- Für die Anzeige: Netz plus Regeln (mit "frei" = Forschung vorhanden)
create or replace function public._netz_stand(p_user uuid) returns jsonb
language sql stable set search_path = '' as $$
  select public._netz(p_user) || jsonb_build_object(
    'trasse', (select jsonb_agg(s || jsonb_build_object('frei', s->>'forschung' is null or public._forschung_stufe(p_user, s->>'forschung') >= 1,
                 'forschung_name', (select f.name from public.forschung_typen f where f.id = s->>'forschung')) order by i)
               from jsonb_array_elements(public._netz_regel('trasse')) with ordinality e(s, i)),
    'weg', (select jsonb_agg(s || jsonb_build_object('frei', s->>'forschung' is null or public._forschung_stufe(p_user, s->>'forschung') >= 1,
                 'forschung_name', (select f.name from public.forschung_typen f where f.id = s->>'forschung')) order by i)
               from jsonb_array_elements(public._netz_regel('weg')) with ordinality e(s, i)),
    'ab_arche_stufe', public._netz_regel('strom_ab_arche_stufe'),
    'quelle_reichweite', public._netz_regel('quelle_reichweite'), 'umspannwerk_plus_stufe', public._netz_regel('umspannwerk_plus_stufe'),
    'felder_max', public._netz_regel('felder_max'),
    'erstattung', public._regel('abriss_erstattung'))
$$;

-- Kosten für eine Kachel von Stufe p_von auf p_bis (Summe der Stufen dazwischen)
create or replace function public._netz_kosten(p_art text, p_von int, p_bis int) returns jsonb
language sql immutable set search_path = '' as $$
  select coalesce(jsonb_object_agg(key, menge), '{}') from (
    select key, sum(value::numeric) as menge
    from jsonb_array_elements(public._netz_regel(p_art)) with ordinality e(s, i), jsonb_each_text(s->'kosten')
    where i > p_von and i <= p_bis group by key) k
$$;

-- Trasse oder Weg auf mehreren Kacheln bauen oder ausbauen (bis Stufe p_stufe). p_felder: [{"q":1,"r":0}, ...]
create or replace function public.spiel_netz_bauen(p_art text, p_stufe int, p_felder jsonb) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare u uuid := public._ort(); st record; f record; stufen jsonb; kosten jsonb := '{}'; alt int; n int := 0; fo text;
begin
  perform public._aktualisieren(u);
  select * into st from public.spielstaende where user_id = u;
  if p_art not in ('trasse', 'weg') then raise exception 'Unbekannte Art'; end if;
  stufen := public._netz_regel(p_art);
  if p_stufe is null or p_stufe < 1 or p_stufe > jsonb_array_length(stufen) then raise exception 'Unbekannte Stufe'; end if;
  fo := stufen->(p_stufe - 1)->>'forschung';
  if fo is not null and public._forschung_stufe(u, fo) < 1 then
    raise exception 'Dafür fehlt die Forschung %.', (select name from public.forschung_typen where id = fo);
  end if;
  if jsonb_typeof(p_felder) <> 'array' or jsonb_array_length(p_felder) = 0 then raise exception 'Keine Kachel gewählt'; end if;
  if jsonb_array_length(p_felder) > (public._netz_regel('felder_max'))::text::int then raise exception 'Zu viele Kacheln auf einmal'; end if;
  for f in select distinct (e->>'q')::int as q, (e->>'r')::int as r from jsonb_array_elements(p_felder) e loop
    if public._feld_abstand(f.q, f.r) > st.ringe then raise exception 'Diese Kachel ist noch nicht bebaubar'; end if;
    if p_art = 'weg' and exists (select 1 from public.gebaeude g where g.user_id = u and g.q = f.q and g.r = f.r) then
      raise exception 'Auf Kachel %,% steht ein Gebäude. Ein Weg braucht eine freie Kachel.', f.q, f.r;
    end if;
    alt := coalesce((select case when p_art = 'trasse' then x.trasse else x.weg end from public.netz x
                     where x.user_id = u and x.q = f.q and x.r = f.r), 0);
    if alt < p_stufe then
      n := n + 1;
      kosten := (select coalesce(jsonb_object_agg(key, menge), '{}') from (select key, sum(value::numeric) as menge
                 from (select * from jsonb_each_text(kosten) union all select * from jsonb_each_text(public._netz_kosten(p_art, alt, p_stufe))) a
                 group by key) b);
      insert into public.netz (user_id, q, r, trasse, weg)
        values (u, f.q, f.r, case when p_art = 'trasse' then p_stufe else 0 end, case when p_art = 'weg' then p_stufe else 0 end)
        on conflict (user_id, q, r) do update
        set trasse = case when p_art = 'trasse' then p_stufe else public.netz.trasse end,
            weg = case when p_art = 'weg' then p_stufe else public.netz.weg end;
    end if;
  end loop;
  if n = 0 then raise exception 'Hier liegt schon alles.'; end if;
  perform public._bezahlen(u, kosten);
  perform public._aktualisieren(u);
  return public._stand(u);
end $$;

-- Trasse oder Weg auf einer Kachel abreißen: die Hälfte aller Stufen zurück
create or replace function public.spiel_netz_abreissen(p_art text, p_q int, p_r int) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare u uuid := public._ort(); alt int;
begin
  perform public._aktualisieren(u);
  if p_art not in ('trasse', 'weg') then raise exception 'Unbekannte Art'; end if;
  alt := coalesce((select case when p_art = 'trasse' then x.trasse else x.weg end from public.netz x
                   where x.user_id = u and x.q = p_q and x.r = p_r), 0);
  if alt = 0 then raise exception 'Hier liegt nichts zum Abreißen.'; end if;
  update public.netz set trasse = case when p_art = 'trasse' then 0 else trasse end,
                         weg = case when p_art = 'weg' then 0 else weg end
    where user_id = u and q = p_q and r = p_r;
  delete from public.netz where user_id = u and q = p_q and r = p_r and trasse = 0 and weg = 0;
  perform public._gutschreiben(u, (select jsonb_object_agg(key, round(value::numeric * (public._regel('abriss_erstattung'))::text::numeric))
                                   from jsonb_each_text(public._netz_kosten(p_art, 0, alt))));
  perform public._aktualisieren(u);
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
  -- Schwerpunkt und reiche Lage der Siedlung
  sp_art text := public._schwerpunkt_aktiv(p_user);
  sp_typen jsonb := coalesce(public._kontinent_regel('schwerpunkte')->sp_art, '[]');
  sp_bonus float8 := (public._kontinent_regel('schwerpunkt_bonus'))::text::float8;
  reich text := public._ort_reich(p_user);
  reich_bonus float8 := (public._kontinent_regel('lage_bonus'))::text::float8;
  -- Strom und Wege (Trassen und Wege)
  netz jsonb := public._netz(p_user); an float8; wb float8; ohne bigint[] := '{}';
  f_aktiv bigint[] := '{}'; f_pause bigint[] := '{}'; e_aktiv bigint[] := '{}'; e_pause bigint[] := '{}';
begin
  -- Umweltbelastung der Siedlung: Ausstoß aller fertigen Gebäude minus Selbstreinigung der Natur (fester Wert, wie Energie)
  select coalesce(sum((public._werte(g2.typ, g2.stufe)->>'umwelt')::float8 * g2.leistung / 100.0), 0) into u_aus
    from public.gebaeude g2 where g2.user_id = p_user and g2.stufe >= 1
      and (not (netz->>'aktiv')::boolean or g2.typ = 'arche' or (netz->'strom') ? (g2.q || ',' || g2.r));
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
    -- Ohne Strom steht das Gebäude still: nichts wirkt
    an := case when not (netz->>'aktiv')::boolean or g.typ = 'arche' or (netz->'strom') ? (g.q || ',' || g.r) then 1 else 0 end;
    if an = 0 then ohne := ohne || g.id; end if;
    lf := lf * an;
    -- Verbundener Weg daneben: Produktion und Forschung besser
    wb := coalesce((netz->'bonus'->>(g.q || ',' || g.r))::float8, 0);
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
    bew := bew + an * (w->>'bewohner')::float8 * case when g.typ = 'wohngebaeude' then f_wohn else 1 end
                 * case when nb_malus then 1 - (u_nb->>'malus')::float8 else 1 end;
    pkt := pkt || case when g.typ = any(labore) then 10 * power(1.32, g.stufe - 1) * lf * (1 + wb) else 0 end;
    arb_sum := arb_sum + (w->>'arbeiter')::float8 * lf;
    arb_t[g.prioritaet] := arb_t[g.prioritaet] + (w->>'arbeiter')::float8 * lf;
    lager := lager + an * (w->>'lagerplatz')::float8;
    gas := gas + an * (w->>'gasplatz')::float8;
    for k in 1..nr loop
      mult := 1;
      if grund_roh ? res[k] then mult := f_berg; end if;
      if g.typ = 'treibhaus' and res[k] = 'Nahrung' then mult := 1 + fb * f_agrar; end if;
      mult := mult * (1 + u_bonus) * case when u_ertrag_geb ? g.typ then 1 - u_ertrag else 1 end;
      if sp_typen ? g.typ then mult := mult * (1 + sp_bonus); end if;
      if reich = res[k] then mult := mult * (1 + reich_bonus); end if;
      mult := mult * (1 + wb);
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
    'forschung_rate', f_rate, 'ohne_strom', to_jsonb(ohne),
    'umwelt', jsonb_build_object('wert', u_wert, 'ausstoss', u_aus, 'natur', public._regel('umwelt_natur'),
      'stufe', u_st, 'nachbarn', u_nachbarn));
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
    'schwerpunkt', public._schwerpunkt_stand(p_user),
    'netz', public._netz_stand(p_user),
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

create or replace function public.spiel_bauen(p_typ text, p_q int, p_r int) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare u uuid := public._ort(); st record; gid bigint; k jsonb;
begin
  perform public._aktualisieren(u);
  select * into st from public.spielstaende where user_id = u;
  if not exists (select 1 from public.gebaeude_typen where id = p_typ and baubar) then
    raise exception 'Unbekanntes Gebäude';
  end if;
  if exists (select 1 from public.gebaeude_typen t where t.id = p_typ and t.einmalig)
     and exists (select 1 from public.gebaeude where user_id = any(public._siedlungen(public._spieler(u))) and typ = p_typ) then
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
  if exists (select 1 from public.netz x where x.user_id = u and x.q = p_q and x.r = p_r and x.weg > 0) then
    raise exception 'Hier liegt ein Weg. Reiß ihn zuerst ab.';
  end if;
  perform public._platz_in_bauliste(u);
  k := public._kosten(p_typ, 1);
  perform public._bezahlen(u, k);
  insert into public.gebaeude (user_id, typ, q, r, stufe) values (u, p_typ, p_q, p_r, 0) returning id into gid;
  insert into public.bauauftraege (user_id, gebaeude_id, ziel_stufe, kosten) values (u, gid, 1, k);
  perform public._auftraege_starten(u, st.spielzeit);
  return public._stand(u);
end $$;

create or replace function public.spiel_umziehen(p_gebaeude bigint, p_q int, p_r int) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare u uuid := public._ort(); st record; g record;
begin
  perform public._aktualisieren(u);
  select * into st from public.spielstaende where user_id = u;
  select g2.*, t.braucht_vorkommen into g from public.gebaeude g2 join public.gebaeude_typen t on t.id = g2.typ
    where g2.id = p_gebaeude and g2.user_id = u;
  if not found then raise exception 'Gebäude nicht gefunden'; end if;
  if g.typ = 'arche' then raise exception 'Die Arche kann nicht umziehen.'; end if;
  if g.stufe < 1 then raise exception 'Das Gebäude ist noch nicht fertig.'; end if;
  if exists (select 1 from public.bauauftraege where gebaeude_id = g.id) then
    raise exception 'Bitte zuerst die Bauaufträge für dieses Gebäude abbrechen.';
  end if;
  if (abs(p_q) + abs(p_r) + abs(p_q + p_r)) / 2 > st.ringe then
    raise exception 'Diese Kachel ist noch nicht bebaubar';
  end if;
  if exists (select 1 from public.gebaeude where user_id = u and q = p_q and r = p_r) then
    raise exception 'Kachel ist schon belegt';
  end if;
  if exists (select 1 from public.netz x where x.user_id = u and x.q = p_q and x.r = p_r and x.weg > 0) then
    raise exception 'Hier liegt ein Weg. Reiß ihn zuerst ab.';
  end if;
  if g.braucht_vorkommen is not null and not exists (
       select 1 from public.vorkommen v where v.user_id = u and v.q = p_q and v.r = p_r and v.rohstoff = g.braucht_vorkommen) then
    raise exception 'Dieses Gebäude geht nur auf ein %-Feld.', g.braucht_vorkommen;
  end if;
  perform public._bezahlen(u, (
    select jsonb_object_agg(key, round(value::numeric * (public._regel('umzug_kosten'))::text::numeric))
    from jsonb_each_text(public._kosten(g.typ, g.stufe))));
  update public.gebaeude set q = p_q, r = p_r where id = g.id;
  return public._stand(u);
end $$;

-- Bestehende Spielstände: jedes Gebäude ohne Strom bekommt kostenlos eine Kette von Trassen bis zur Arche
do $$
declare o record; g record; aq int; ar int; ri int; vq int; vr int; nq int; nr int; d int; kette text[]; ziel text; versuch int;
begin
  for o in select s.user_id, s.ringe from public.spielstaende s loop
    select x.q, x.r into aq, ar from public.gebaeude x where x.user_id = o.user_id and x.typ = 'arche' limit 1;
    continue when aq is null;
    for g in select x.q, x.r from public.gebaeude x where x.user_id = o.user_id and x.typ <> 'arche'
             order by public._feld_abstand(x.q - aq, x.r - ar), x.q, x.r loop
      continue when (public._netz(o.user_id)->'strom') ? (g.q || ',' || g.r);
      vq := g.q; vr := g.r; kette := array[g.q || ',' || g.r];
      loop
        d := public._feld_abstand(vq - aq, vr - ar);
        exit when d <= 1;
        -- ein Feld näher zur Arche, am liebsten eins, auf dem schon eine Trasse liegt
        select vq + v.dq, vr + v.dr into nq, nr from (values (1,0),(-1,0),(0,1),(0,-1),(1,-1),(-1,1)) v(dq, dr)
          where public._feld_abstand(vq + v.dq - aq, vr + v.dr - ar) = d - 1
          order by exists (select 1 from public.netz x where x.user_id = o.user_id and x.q = vq + v.dq and x.r = vr + v.dr) desc, v.dq, v.dr
          limit 1;
        insert into public.netz (user_id, q, r, trasse) values (o.user_id, nq, nr, 1)
          on conflict (user_id, q, r) do update set trasse = greatest(public.netz.trasse, 1);
        vq := nq; vr := nr; kette := kette || (nq || ',' || nr);
      end loop;
      -- Weiter als 5 Felder von der Arche: kostenloses Umspannwerk an der Kette, so weit draußen wie möglich
      versuch := 0;
      while not ((public._netz(o.user_id)->'strom') ? (g.q || ',' || g.r)) and versuch < 4 loop
        versuch := versuch + 1;
        select c into ziel from (select distinct u as c from unnest(kette) k, unnest(public._umkreis(split_part(k, ',', 1)::int, split_part(k, ',', 2)::int, 1)) u) z
          where (public._netz(o.user_id)->'strom') ? c
            and public._feld_abstand(split_part(c, ',', 1)::int, split_part(c, ',', 2)::int) <= o.ringe
            and not exists (select 1 from public.gebaeude x where x.user_id = o.user_id and x.q = split_part(c, ',', 1)::int and x.r = split_part(c, ',', 2)::int)
            and not exists (select 1 from public.netz x where x.user_id = o.user_id and x.q = split_part(c, ',', 1)::int and x.r = split_part(c, ',', 2)::int and x.weg > 0)
          order by public._feld_abstand(split_part(c, ',', 1)::int - aq, split_part(c, ',', 2)::int - ar) desc, c limit 1;
        exit when ziel is null;
        insert into public.gebaeude (user_id, typ, q, r, stufe) values (o.user_id, 'umspannwerk', split_part(ziel, ',', 1)::int, split_part(ziel, ',', 2)::int, 1);
      end loop;
      if not ((public._netz(o.user_id)->'strom') ? (g.q || ',' || g.r)) then
        raise notice 'Ohne Strom geblieben: % bei %,%', o.user_id, g.q, g.r;
      end if;
    end loop;
  end loop;
end $$;

revoke execute on function public._netz_regel(text), public._umkreis(int, int, int), public._netz(uuid),
  public._netz_stand(uuid), public._netz_kosten(text, int, int) from public, anon, authenticated;
grant execute on function public.spiel_netz_bauen(text, int, jsonb), public.spiel_netz_abreissen(text, int, int) to authenticated;
