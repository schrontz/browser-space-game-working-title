-- Kontinent Schritt 4: Umbau im Hintergrund (Lutz, 22.12.2026, Konzept docs/kontinent.md, Issue #49).
-- Gebäude, Lager und Aufträge gehören zu einer Siedlung (einem "Ort") statt direkt zum Spieler.
-- Für die Spieler ändert sich nichts. Technische Entscheidung (Claude):
-- - Die Spalte user_id in spielstaende, gebaeude, bauauftraege, vorkommen, erkundet, erkundungen, orte und
--   forschungsauftraege meint ab jetzt die Siedlung. Die Hauptsiedlung hat dieselbe Kennung wie der Spieler,
--   darum bleiben alle bestehenden Spielstände, wie sie sind.
-- - Weitere Siedlungen (ab Schritt 5) stehen in der Tabelle siedlungen und bekommen eine eigene Kennung.
-- - Was dem Spieler gehört, bleibt beim Spieler: Forschungen (Ergebnisse), Kontinent, Trupps und Reisen.
-- - Forschungsaufträge und Forschungspunkte liegen in der Siedlung mit den Laboren, Trupps und Reisen
--   brauchen Arbeitskräfte und Vorräte der Siedlung mit dem Expeditionszentrum.

create table public.siedlungen (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.spielstaende (user_id) on delete cascade,  -- Spieler
  x int not null,
  y int not null,
  name text not null,
  unique (user_id, x, y)
);
alter table public.siedlungen enable row level security;

-- Spielstände gibt es jetzt je Siedlung. Sie hängen nicht mehr direkt am Benutzerkonto, sondern über die neue
-- Spalte spieler. Die Tabellen einer Siedlung hängen an ihrem Spielstand (Löschen räumt alles mit ab).
alter table public.spielstaende add column spieler uuid references auth.users (id) on delete cascade;
update public.spielstaende set spieler = user_id;
alter table public.spielstaende alter column spieler set not null;
alter table public.spielstaende drop constraint spielstaende_user_id_fkey;
alter table public.gebaeude drop constraint gebaeude_user_id_fkey,
  add constraint gebaeude_user_id_fkey foreign key (user_id) references public.spielstaende (user_id) on delete cascade;
alter table public.bauauftraege drop constraint bauauftraege_user_id_fkey,
  add constraint bauauftraege_user_id_fkey foreign key (user_id) references public.spielstaende (user_id) on delete cascade;
alter table public.vorkommen drop constraint vorkommen_user_id_fkey,
  add constraint vorkommen_user_id_fkey foreign key (user_id) references public.spielstaende (user_id) on delete cascade;
alter table public.erkundet drop constraint erkundet_user_id_fkey,
  add constraint erkundet_user_id_fkey foreign key (user_id) references public.spielstaende (user_id) on delete cascade;
alter table public.erkundungen drop constraint erkundungen_user_id_fkey,
  add constraint erkundungen_user_id_fkey foreign key (user_id) references public.spielstaende (user_id) on delete cascade;
alter table public.forschungsauftraege drop constraint forschungsauftraege_user_id_fkey,
  add constraint forschungsauftraege_user_id_fkey foreign key (user_id) references public.spielstaende (user_id) on delete cascade;

-- Welche Siedlung der Spieler gerade ansieht
create table public.spieler_wahl (
  user_id uuid primary key references public.spielstaende (user_id) on delete cascade,
  ort uuid not null
);
alter table public.spieler_wahl enable row level security;

-- Spieler einer Siedlung (Hauptsiedlung: Kennung = Spieler)
create or replace function public._spieler(p_ort uuid) returns uuid
language sql stable set search_path = '' as $$
  select coalesce((select s.user_id from public.siedlungen s where s.id = p_ort), p_ort)
$$;

-- Alle Siedlungen eines Spielers, die Hauptsiedlung zuerst
create or replace function public._siedlungen(p_spieler uuid) returns uuid[]
language sql stable set search_path = '' as $$
  select array[p_spieler] || coalesce(array(select s.id from public.siedlungen s where s.user_id = p_spieler order by s.id), '{}')
$$;

-- Die Siedlung, die der eingeloggte Spieler gerade ansieht
create or replace function public._ort() returns uuid
language sql stable set search_path = '' as $$
  select coalesce((select w.ort from public.spieler_wahl w where w.user_id = auth.uid()
                   and w.ort = any(public._siedlungen(auth.uid()))), auth.uid())
$$;

-- Siedlung mit den Laboren (bei mehreren die mit den meisten, sonst die Hauptsiedlung)
create or replace function public._forschungsort(p_spieler uuid) returns uuid
language sql stable set search_path = '' as $$
  select coalesce((select g.user_id from public.gebaeude g
                   where g.user_id = any(public._siedlungen(p_spieler))
                     and g.typ in (select distinct labor from public.forschung_typen)
                   group by g.user_id order by count(*) desc, (g.user_id <> p_spieler) limit 1), p_spieler)
$$;

-- Siedlung mit dem Expeditionszentrum (sonst die Hauptsiedlung)
create or replace function public._expeditionsort(p_spieler uuid) returns uuid
language sql stable set search_path = '' as $$
  select coalesce((select g.user_id from public.gebaeude g
                   where g.user_id = any(public._siedlungen(p_spieler)) and g.typ = 'expeditionszentrum'
                   order by g.stufe desc limit 1), p_spieler)
$$;

create or replace function public._aktualisieren(p_user uuid) returns void
language plpgsql set search_path = '' as $$
declare st record;
begin
  if p_user is null then raise exception 'Nicht eingeloggt'; end if;
  insert into public.spielstaende (user_id, vorrat, spieler) values (p_user, public._regel('startvorrat'), public._spieler(p_user))
    on conflict (user_id) do nothing;
  insert into public.gebaeude (user_id, typ, q, r, stufe) values (p_user, 'arche', 0, 0, 1)
    on conflict (user_id, q, r) do nothing;
  select * into st from public.spielstaende where user_id = p_user for update;
  if not exists (select 1 from public.vorkommen where user_id = p_user) then
    perform public._vorkommen_verteilen(p_user, 1, st.ringe, (public._regel('vorkommen_start'))::text::int);
  end if;
  perform public._fortschreiben(p_user,
    st.spielzeit + extract(epoch from (now() - st.echtzeit)) * st.zeitfaktor);
  update public.spielstaende set echtzeit = now() where user_id = p_user;
end $$;

create or replace function public._forschung_stufe(p_user uuid, p_forschung text) returns int
language sql stable set search_path = '' as $$
  select coalesce((select stufe from public.forschungen where user_id = public._spieler(p_user) and forschung = p_forschung), 0)
$$;

create or replace function public._forschung_abschliessen(p_user uuid, p_zeit double precision) returns void
language plpgsql set search_path = '' as $$
declare a record; alt int;
begin
  for a in select * from public.forschungsauftraege
           where user_id = p_user and ende is not null and ende <= p_zeit + 1e-9 order by ende, id loop
    insert into public.forschungen (user_id, forschung, stufe) values (public._spieler(p_user), a.forschung, a.ziel_stufe)
      on conflict (user_id, forschung) do update set stufe = greatest(public.forschungen.stufe, excluded.stufe);
    if a.forschung = 'K1' then
      select ringe into alt from public.spielstaende where user_id = p_user;
      update public.spielstaende set ringe = alt + 1 where user_id = p_user;
      perform public._vorkommen_verteilen(p_user, alt + 1, alt + 1, (public._regel('vorkommen_pro_ring'))::text::int);
    end if;
    delete from public.forschungsauftraege where id = a.id;
  end loop;
  perform public._forschung_starten(p_user, p_zeit);
end $$;

create or replace function public._kontinent_seed(p_user uuid) returns text
language sql stable set search_path = '' as $$
  select public._seed_ableiten(o.seed, 'kontinent', 0, 0) from public.orte o where o.user_id = public._spieler(p_user)
$$;

create or replace function public._kontinent_bekannt(p_user uuid, p_x int, p_y int) returns boolean
language sql stable set search_path = '' as $$
  select public._feld_abstand(p_x, p_y) <= (public._kontinent_regel('bekannt_radius'))::text::int
      or exists (select 1 from public.kontinent_erkundet k where k.user_id = public._spieler(p_user) and k.x = p_x and k.y = p_y)
$$;

create or replace function public._zentrum_stufe(p_user uuid) returns int
language sql stable set search_path = '' as $$
  select coalesce(max(stufe), 0) from public.gebaeude where user_id = any(public._siedlungen(public._spieler(p_user))) and typ = 'expeditionszentrum'
$$;

create or replace function public._expeditionen_abschliessen(p_user uuid, p_zeit double precision) returns void
language plpgsql set search_path = '' as $$
declare e record; s text := public._kontinent_seed(p_user); gel text; h jsonb; txt text;
begin
  -- Reisen laufen in der Zeit der Siedlung mit dem Expeditionszentrum
  if p_user <> public._expeditionsort(public._spieler(p_user)) then return; end if;
  for e in select * from public.expeditionen where user_id = public._spieler(p_user) and not abgeschlossen and ende <= p_zeit + 1e-9
           order by ende, id loop
    gel := public._kontinent_gelaende(s, e.x, e.y);
    h := public._kontinent_hoehle(s, e.x, e.y);
    if e.ergebnis = 'verloren' then
      delete from public.trupps where id = e.trupp_id;
      txt := case when e.entscheidung = 'untersuchen'
        then 'Der Trupp ist bei der Untersuchung der Höhle verschüttet worden. Das Feld bleibt im Nebel.'
        else 'Der Trupp ist nicht zurückgekehrt (Bodeneinbruch). Das Feld bleibt im Nebel.' end;
    else
      insert into public.kontinent_erkundet (user_id, x, y) values (public._spieler(p_user), e.x, e.y) on conflict do nothing;
      txt := case when e.ergebnis = 'spaet' then 'Der Trupp wurde aufgehalten und kam später zurück. ' else '' end
             || 'Feld erkundet: ' || gel || '.';
      if h is not null and e.entscheidung = 'untersuchen' then
        perform public._gutschreiben(p_user, jsonb_build_object(h->>'rohstoff', (h->>'menge')::float8));
        txt := txt || ' Höhle untersucht: ' || replace(to_char((h->>'menge')::numeric, 'FM999,999'), ',', '.') || ' ' || (h->>'rohstoff') || ' mitgebracht.';
      elsif h is not null then
        txt := txt || ' Eine Höhle wurde nicht untersucht.';
      end if;
    end if;
    update public.expeditionen set abgeschlossen = true, bericht = txt where id = e.id;
  end loop;
end $$;

create or replace function public._expedition_stand(p_user uuid) returns jsonb
language sql stable set search_path = '' as $$
  select jsonb_build_object(
    'zentrum', public._zentrum_stufe(p_user),
    'trupps_max', least(5, public._zentrum_stufe(p_user) * (public._kontinent_regel('trupps_je_stufe'))::text::int),
    'trupp_kosten', public._kontinent_regel('trupp_kosten'),
    'trupp_ausbildung', public._kontinent_regel('trupp_ausbildung'),
    'hoehle_verlust', public._kontinent_regel('hoehle_verlust'),
    'hoehle_menge', jsonb_build_array(public._kontinent_regel('hoehle_menge_min'), public._kontinent_regel('hoehle_menge_max')),
    'trupps', coalesce((select jsonb_agg(jsonb_build_object('id', t.id, 'fertig', t.fertig,
        'unterwegs', exists (select 1 from public.expeditionen e where e.trupp_id = t.id and not e.abgeschlossen))
        order by t.id) from public.trupps t where t.user_id = public._spieler(p_user)), '[]'),
    'reisen', coalesce((select jsonb_agg(jsonb_build_object('id', e.id, 'x', e.x, 'y', e.y, 'start', e.start, 'ende', e.ende,
          'trupp_id', e.trupp_id, 'ankunft', public._reise_ankunft(e.start, e.x, e.y), 'entscheidung', e.entscheidung,
          -- Höhle erst zeigen, wenn der Trupp angekommen ist (der Seed bleibt auf dem Server)
          'hoehle', st.spielzeit + 1e-9 >= public._reise_ankunft(e.start, e.x, e.y)
                    and public._kontinent_hoehle(public._kontinent_seed(p_user), e.x, e.y) is not null)
        order by e.ende) from public.expeditionen e, public.spielstaende st
        where e.user_id = public._spieler(p_user) and not e.abgeschlossen
          and st.user_id = public._expeditionsort(public._spieler(p_user))), '[]'),
    'berichte', coalesce((select jsonb_agg(b) from (
        select jsonb_build_object('id', e.id, 'x', e.x, 'y', e.y, 'ende', e.ende, 'ergebnis', e.ergebnis, 'bericht', e.bericht) b
        from public.expeditionen e where e.user_id = public._spieler(p_user) and e.abgeschlossen order by e.ende desc, e.id desc limit 5) x), '[]'))
$$;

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
    select min(ende) into te from public.expeditionen where user_id = public._spieler(p_user) and not abgeschlossen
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

    exit when tn >= p_bis or runde > 5000;
  end loop;
end $$;

-- Forschungsteil des Spielstands, aus Sicht der Siedlung mit den Laboren
create or replace function public._forschung_stand(p_user uuid) returns jsonb
language sql stable set search_path = '' as $$
  select jsonb_build_object(
      'punkte', (select s.forschungspunkte from public.spielstaende s where s.user_id = p_user),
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
        where a.user_id = p_user), '[]'))
$$;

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
  perform public._platz_in_bauliste(u);
  k := public._kosten(p_typ, 1);
  perform public._bezahlen(u, k);
  insert into public.gebaeude (user_id, typ, q, r, stufe) values (u, p_typ, p_q, p_r, 0) returning id into gid;
  insert into public.bauauftraege (user_id, gebaeude_id, ziel_stufe, kosten) values (u, gid, 1, k);
  perform public._auftraege_starten(u, st.spielzeit);
  return public._stand(u);
end $$;

create or replace function public.spiel_ausbauen(p_gebaeude bigint) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare u uuid := public._ort(); st record; g record; n int; k jsonb;
begin
  perform public._aktualisieren(u);
  select * into st from public.spielstaende where user_id = u;
  select g2.*, t.hoechststufe into g from public.gebaeude g2 join public.gebaeude_typen t on t.id = g2.typ
    where g2.id = p_gebaeude and g2.user_id = u;
  if not found then raise exception 'Gebäude nicht gefunden'; end if;
  n := public._naechste_stufe(p_gebaeude);
  if n > g.hoechststufe then raise exception 'Höchststufe erreicht'; end if;
  perform public._platz_in_bauliste(u);
  k := public._kosten(g.typ, n);
  perform public._bezahlen(u, k);
  insert into public.bauauftraege (user_id, gebaeude_id, ziel_stufe, kosten) values (u, p_gebaeude, n, k);
  perform public._auftraege_starten(u, st.spielzeit);
  return public._stand(u);
end $$;

create or replace function public.spiel_abbrechen(p_auftrag bigint) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare u uuid := public._ort(); st record; a record;
begin
  perform public._aktualisieren(u);
  select * into st from public.spielstaende where user_id = u;
  select * into a from public.bauauftraege where id = p_auftrag and user_id = u;
  if not found then raise exception 'Auftrag nicht gefunden'; end if;
  if exists (select 1 from public.bauauftraege where gebaeude_id = a.gebaeude_id and ziel_stufe > a.ziel_stufe) then
    raise exception 'Bitte zuerst den späteren Ausbau dieses Gebäudes abbrechen.';
  end if;
  perform public._gutschreiben(u, a.kosten);
  delete from public.bauauftraege where id = a.id;
  delete from public.gebaeude where id = a.gebaeude_id and stufe = 0
    and not exists (select 1 from public.bauauftraege where gebaeude_id = a.gebaeude_id);
  perform public._auftraege_starten(u, st.spielzeit);
  return public._stand(u);
end $$;

create or replace function public.spiel_abreissen(p_gebaeude bigint) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare u uuid := public._ort(); g record;
begin
  perform public._aktualisieren(u);
  select * into g from public.gebaeude where id = p_gebaeude and user_id = u;
  if not found then raise exception 'Gebäude nicht gefunden'; end if;
  if g.typ = 'arche' then raise exception 'Die Arche kann man nicht abreißen.'; end if;
  if exists (select 1 from public.bauauftraege where gebaeude_id = g.id) then
    raise exception 'Bitte zuerst die Bauaufträge für dieses Gebäude abbrechen.';
  end if;
  perform public._gutschreiben(u, (
    select jsonb_object_agg(key, round(value::numeric * (public._regel('abriss_erstattung'))::text::numeric))
    from jsonb_each_text(public._kosten(g.typ, g.stufe))));
  delete from public.gebaeude where id = g.id;
  return public._stand(u);
end $$;

create or replace function public.spiel_prioritaet(p_gebaeude bigint, p_prioritaet int) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare u uuid := public._ort();
begin
  perform public._aktualisieren(u);
  if p_prioritaet not between 1 and 3 then raise exception 'Priorität muss 1, 2 oder 3 sein'; end if;
  update public.gebaeude set prioritaet = p_prioritaet where id = p_gebaeude and user_id = u;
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

create or replace function public.spiel_leistung(p_gebaeude bigint, p_leistung int) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare u uuid := public._ort(); st record;
begin
  perform public._aktualisieren(u);
  if not (public._regel('leistung_stufen') @> to_jsonb(p_leistung)) then raise exception 'Leistung muss 0, 25, 50, 75 oder 100 sein'; end if;
  update public.gebaeude set leistung = p_leistung where id = p_gebaeude and user_id = u;
  select * into st from public.spielstaende where user_id = u;
  perform public._forschung_starten(u, st.spielzeit);
  perform public._erkundung_starten(u, st.spielzeit);
  return public._stand(u);
end $$;

create or replace function public.spiel_erkundung_abbrechen(p_auftrag bigint) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare u uuid := public._ort(); fo uuid := public._forschungsort(public._spieler(public._ort())); st record; a record;
begin
  perform public._aktualisieren(u);
  select * into st from public.spielstaende where user_id = u;
  select * into a from public.erkundungen where id = p_auftrag and user_id = u;
  if not found then raise exception 'Erkundung nicht gefunden'; end if;
  perform public._gutschreiben(u, a.kosten);
  update public.spielstaende set forschungspunkte = forschungspunkte + a.punkte where user_id = fo;
  delete from public.erkundungen where id = a.id;
  perform public._erkundung_starten(u, st.spielzeit);
  return public._stand(u);
end $$;

create or replace function public.spiel_erkunden(p_q int, p_r int) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare u uuid := public._ort(); fo uuid := public._forschungsort(public._spieler(public._ort())); st record; ek jsonb := public._erkundung_kosten(p_q, p_r);
  k jsonb := ek->'kosten'; pkt float8 := (ek->>'punkte')::float8; wartend int;
begin
  perform public._aktualisieren(u);
  select * into st from public.spielstaende where user_id = u for update;
  if public._forschung_stufe(u, 'K4') < 1 then raise exception 'Erst die Forschung Erkundung erforschen.'; end if;
  if (abs(p_q) + abs(p_r) + abs(p_q + p_r)) / 2 > st.ringe then raise exception 'Diese Kachel liegt noch außerhalb.'; end if;
  if public._kachel_bekannt(u, p_q, p_r) then raise exception 'Diese Kachel ist schon erkundet.'; end if;
  if exists (select 1 from public.erkundungen where user_id = u and q = p_q and r = p_r) then
    raise exception 'Diese Kachel wird schon erkundet.';
  end if;
  perform public._aktualisieren(fo);
  if (select forschungspunkte from public.spielstaende where user_id = fo) < pkt then raise exception 'Nicht genug Forschungspunkte (% nötig).', pkt; end if;
  perform public._bezahlen(u, k);
  update public.spielstaende set forschungspunkte = forschungspunkte - pkt where user_id = fo;
  insert into public.erkundungen (user_id, q, r, kosten, punkte) values (u, p_q, p_r, k, pkt);
  perform public._erkundung_starten(u, st.spielzeit);
  select count(*) into wartend from public.erkundungen where user_id = u and start is null;
  if wartend > (public._regel('erkundung_warteplaetze'))::text::int then
    raise exception 'Die Erkundungsliste ist voll.';
  end if;
  return public._stand(u);
end $$;

create or replace function public.spiel_laden() returns jsonb
language plpgsql security definer set search_path = '' as $$
begin
  perform public._aktualisieren(public._ort());
  return public._stand(public._ort());
end $$;

create or replace function public.spiel_zeitfaktor(p_faktor int) returns jsonb
language plpgsql security definer set search_path = '' as $$
begin
  perform public._aktualisieren(public._ort());
  update public.spielstaende set zeitfaktor = p_faktor where user_id = public._ort();
  return public._stand(public._ort());
end $$;

create or replace function public.spiel_forschen(p_forschung text) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare u uuid := public._forschungsort(public._spieler(public._ort())); st record; f record; n int; k jsonb; sperre text; wartend int; plaetze int;
begin
  perform public._aktualisieren(u);
  select * into st from public.spielstaende where user_id = u for update;
  select * into f from public.forschung_typen where id = p_forschung;
  if not found then raise exception 'Unbekannte Forschung'; end if;
  sperre := public._forschung_sperre(u, p_forschung);
  if sperre is not null then raise exception '%', sperre; end if;
  n := public._forschung_naechste(u, p_forschung);
  k := public._forschung_kosten(p_forschung, n);
  if st.forschungspunkte < (k->>'punkte')::float8 then
    raise exception 'Nicht genug Forschungspunkte (% von % da).', floor(st.forschungspunkte), k->>'punkte';
  end if;
  perform public._bezahlen(u, k->'kosten');
  update public.spielstaende set forschungspunkte = forschungspunkte - (k->>'punkte')::float8 where user_id = u;
  insert into public.forschungsauftraege (user_id, forschung, ziel_stufe, labor, kosten, punkte)
    values (u, p_forschung, n, f.labor, k->'kosten', (k->>'punkte')::float8);
  perform public._forschung_starten(u, st.spielzeit);
  select count(*) into wartend from public.forschungsauftraege where user_id = u and start is null;
  select count(distinct typ) + 1 into plaetze from public.gebaeude where user_id = u and stufe >= 1
    and typ in (select distinct labor from public.forschung_typen);
  if wartend > plaetze then
    raise exception 'Die Forschungs-Warteliste ist voll (% Plätze).', plaetze;
  end if;
  perform public._aktualisieren(public._ort());
  return public._stand(public._ort());
end $$;

create or replace function public.spiel_forschung_abbrechen(p_auftrag bigint) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare u uuid := public._forschungsort(public._spieler(public._ort())); st record; a record;
begin
  perform public._aktualisieren(u);
  select * into st from public.spielstaende where user_id = u;
  select * into a from public.forschungsauftraege where id = p_auftrag and user_id = u;
  if not found then raise exception 'Auftrag nicht gefunden'; end if;
  if exists (select 1 from public.forschungsauftraege where user_id = u and forschung = a.forschung and ziel_stufe > a.ziel_stufe) then
    raise exception 'Bitte zuerst die höhere Stufe dieser Forschung abbrechen.';
  end if;
  perform public._gutschreiben(u, a.kosten);
  update public.spielstaende set forschungspunkte = forschungspunkte + a.punkte where user_id = u;
  delete from public.forschungsauftraege where id = a.id;
  perform public._forschung_starten(u, st.spielzeit);
  perform public._aktualisieren(public._ort());
  return public._stand(public._ort());
end $$;

create or replace function public.spiel_trupp_ausbilden() returns jsonb
language plpgsql security definer set search_path = '' as $$
declare u uuid := public._expeditionsort(public._spieler(public._ort())); st record; k jsonb := public._kontinent_regel('trupp_kosten'); ab float8;
begin
  perform public._aktualisieren(u);
  select * into st from public.spielstaende where user_id = u for update;
  if public._zentrum_stufe(u) < 1 then raise exception 'Erst ein Expeditionszentrum bauen.'; end if;
  if (select count(*) from public.trupps where user_id = public._spieler(u))
     >= least(5, public._zentrum_stufe(u) * (public._kontinent_regel('trupps_je_stufe'))::text::int) then
    raise exception 'Mehr Trupps gehen erst mit einer höheren Stufe des Expeditionszentrums.';
  end if;
  perform public._bezahlen(u, k);
  select greatest(st.spielzeit, coalesce(max(fertig), 0)) into ab from public.trupps where user_id = public._spieler(u);
  insert into public.trupps (user_id, fertig, kosten)
    values (public._spieler(u), ab + (public._kontinent_regel('trupp_ausbildung'))::text::float8, k);
  perform public._aktualisieren(public._ort());
  return public._stand(public._ort());
end $$;

create or replace function public.spiel_expedition(p_x int, p_y int) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare u uuid := public._expeditionsort(public._spieler(public._ort())); st record; rs jsonb := public._reise(p_x, p_y); tid bigint; z float8; erg text;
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
  if exists (select 1 from public.expeditionen where user_id = public._spieler(u) and x = p_x and y = p_y and not abgeschlossen) then
    raise exception 'Zu diesem Feld ist schon ein Trupp unterwegs.';
  end if;
  select t.id into tid from public.trupps t where t.user_id = public._spieler(u) and t.fertig <= st.spielzeit + 1e-9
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
    values (public._spieler(u), tid, p_x, p_y, st.spielzeit,
            st.spielzeit + (rs->>'dauer')::float8
              * case when erg = 'spaet' then (public._kontinent_regel('spaet_faktor'))::text::float8 else 1 end,
            erg, rs->'kosten');
  perform public._aktualisieren(public._ort());
  return public._stand(public._ort());
end $$;

create or replace function public.spiel_hoehle(p_reise bigint, p_untersuchen boolean) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare u uuid := public._expeditionsort(public._spieler(public._ort())); st record; e record;
begin
  perform public._aktualisieren(u);
  select * into st from public.spielstaende where user_id = u;
  select * into e from public.expeditionen where id = p_reise and user_id = public._spieler(u) and not abgeschlossen for update;
  if not found then raise exception 'Diese Reise gibt es nicht mehr.'; end if;
  if e.entscheidung is not null then raise exception 'Das ist schon entschieden.'; end if;
  if st.spielzeit + 1e-9 < public._reise_ankunft(e.start, e.x, e.y)
     or public._kontinent_hoehle(public._kontinent_seed(u), e.x, e.y) is null then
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
end $$;

create or replace function public.spiel_kontinent() returns jsonb
language plpgsql security definer set search_path = '' as $$
declare u uuid := auth.uid();  /* Spieler: der Kontinent gehört ihm */ s text; rad int := (public._kontinent_regel('radius'))::text::int;
begin
  perform public._aktualisieren(public._expeditionsort(u));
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

create or replace function public.spiel_neustart() returns jsonb
language plpgsql security definer set search_path = '' as $$
begin
  if auth.uid() is null then raise exception 'Nicht eingeloggt'; end if;
  -- Weitere Siedlungen zuerst (ihre Spielstände), dann die Hauptsiedlung
  delete from public.bauauftraege where user_id in (select id from public.siedlungen where user_id = auth.uid());
  delete from public.forschungsauftraege where user_id in (select id from public.siedlungen where user_id = auth.uid());
  delete from public.erkundungen where user_id in (select id from public.siedlungen where user_id = auth.uid());
  delete from public.erkundet where user_id in (select id from public.siedlungen where user_id = auth.uid());
  delete from public.vorkommen where user_id in (select id from public.siedlungen where user_id = auth.uid());
  delete from public.gebaeude where user_id in (select id from public.siedlungen where user_id = auth.uid());
  delete from public.orte where user_id in (select id from public.siedlungen where user_id = auth.uid());
  delete from public.spielstaende where user_id in (select id from public.siedlungen where user_id = auth.uid());
  delete from public.bauauftraege where user_id = auth.uid();
  delete from public.forschungsauftraege where user_id = auth.uid();
  delete from public.forschungen where user_id = auth.uid();
  delete from public.erkundungen where user_id = auth.uid();
  delete from public.erkundet where user_id = auth.uid();
  delete from public.vorkommen where user_id = auth.uid();
  delete from public.gebaeude where user_id = auth.uid();
  delete from public.spielstaende where user_id = auth.uid();
  return public.spiel_laden();
end $$;

revoke execute on function public._spieler(uuid), public._siedlungen(uuid), public._ort(),
  public._forschungsort(uuid), public._expeditionsort(uuid), public._forschung_stand(uuid)
  from public, anon, authenticated;
