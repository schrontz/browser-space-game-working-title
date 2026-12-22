-- Umwelt (Lutz, 21.12.2026). Eigene Migration, damit man sie als Ganzes zurücknehmen kann.
-- Ein Wert für die ganze Siedlung: Ausstoß der Gebäude minus Selbstreinigung der Natur (fester Wert wie Energie).
-- Verursacher (Lutz): Kohlekraftwerk stark; Kohlemine, Stahlwerk, Kunststoffwerk mittel;
-- Gaskraftwerk, Ölbohrturm, Ferritmine leicht; alle anderen sauber.
-- Folgen (Lutz): keine Zufriedenheit, sondern Einbußen: Bewohner arbeiten schlechter, Treibhaus und
-- Wasserpumpe bringen weniger. Saubere Siedlung: +10 % Leistung. Wohngebäude neben Kohlekraftwerk: Malus.
-- Zahlen sind Annahmen von Claude (siehe docs/testversion.md).

alter table public.gebaeude_typen add column umwelt double precision not null default 0;  -- Ausstoß pro Stunde, Stufe 1
update public.gebaeude_typen set umwelt = 10 where id = 'kohlekraftwerk';
update public.gebaeude_typen set umwelt = 5  where id in ('kohlemine', 'stahlwerk', 'kunststoffwerk');
update public.gebaeude_typen set umwelt = 2  where id in ('gaskraftwerk', 'oelbohrturm', 'ferritmine');

-- Nachhaltigkeit (U1) wirkt jetzt: −5 % Ausstoß je Stufe
update public.forschung_typen set wirkung_aktiv = true, beschreibung = '−5 % Umweltbelastung je Stufe' where id = 'U1';

create or replace function public._regel(p_name text) returns jsonb
language sql immutable set search_path = '' as $$
  select case p_name
    when 'rohstoffe'  then '["Ferrit","Gestein","Quarzit","Wasser","Kohle","Nahrung","Stahl","Beton","Glas","Gas","Öl","Seltene Erden","Plastik","Silizium"]'::jsonb
    when 'startvorrat' then '{"Ferrit":4400,"Gestein":2600,"Quarzit":1000,"Wasser":200,"Kohle":0,"Nahrung":200,"Stahl":0,"Beton":0,"Glas":0,"Gas":0,"Öl":0,"Seltene Erden":0,"Plastik":0,"Silizium":0}'::jsonb
    when 'vorkommen_rohstoffe' then '["Ferrit","Quarzit","Gestein","Kohle","Wasser","Gas","Öl","Seltene Erden"]'::jsonb
    when 'vorkommen_start' then '2'::jsonb        -- je Rohstoff in den ersten 3 Ringen
    when 'vorkommen_pro_ring' then '1'::jsonb     -- je Rohstoff in jedem neuen Ring
    when 'vorkommen_bonus' then '1.5'::jsonb      -- passendes Gebäude fördert +50 %
    when 'auftraege_gleichzeitig' then '2'::jsonb
    when 'auftraege_warteplaetze' then '5'::jsonb
    when 'abriss_erstattung' then '0.5'::jsonb
    when 'vorkommen_selten' then '["Öl","Seltene Erden"]'::jsonb   -- seltener: halb so viele Felder (mindestens 1)
    when 'tank_rohstoffe' then '["Gas","Öl"]'::jsonb                -- lagern im Tank statt im Lager
    when 'verbrauch_pro_bewohner' then '{"Nahrung":8,"Wasser":10}'::jsonb  -- pro Stunde
    when 'umzug_kosten' then '0.25'::jsonb
    when 'gehalt_rohstoffe' then '["Ferrit","Quarzit","Gestein","Kohle","Wasser"]'::jsonb
    -- Gehalt jeder Kachel: kaum/wenig/normal per Zufall (Anteil in %), reich = Vorkommen-Feld
    when 'gehalt_stufen' then '[{"name":"kaum","faktor":0.25,"anteil":20},{"name":"wenig","faktor":0.6,"anteil":30},{"name":"normal","faktor":1,"anteil":40},{"name":"reich","faktor":1.5}]'::jsonb
    -- Forschung: Kosten und Dauer (Labor Stufe 1) je Stufe im Baum
    when 'forschung_baumstufen' then '[
      {"punkte":100,"dauer":1800,"kosten":{"Ferrit":300,"Quarzit":200}},
      {"punkte":400,"dauer":7200,"kosten":{"Ferrit":1000,"Quarzit":600,"Stahl":200}},
      {"punkte":1500,"dauer":28800,"kosten":{"Ferrit":1000,"Quarzit":600,"Stahl":200,"Silizium":200,"Plastik":200}},
      {"punkte":5000,"dauer":86400,"kosten":{"Ferrit":1000,"Quarzit":600,"Stahl":200,"Silizium":200,"Plastik":200,"Seltene Erden":200}}]'::jsonb
    when 'forschung_bonus' then '0.05'::jsonb      -- je Stufe von W1, E2, K2, K3
    -- Umwelt: Selbstreinigung der Natur pro Stunde und Belastungsstufen (ab Wert)
    when 'umwelt_natur' then '10'::jsonb
    when 'umwelt_stufen' then '[
      {"name":"sauber","ab":0,"bonus":0.10,"arbeit":0,"ertrag":0},
      {"name":"belastet","ab":10,"bonus":0,"arbeit":0,"ertrag":0},
      {"name":"verschmutzt","ab":30,"bonus":0,"arbeit":0.10,"ertrag":0.20},
      {"name":"kritisch","ab":60,"bonus":0,"arbeit":0.25,"ertrag":0.50}]'::jsonb
    when 'umwelt_ertrag_gebaeude' then '["treibhaus","wasserpumpe"]'::jsonb  -- leiden unter Verschmutzung
    when 'umwelt_nachbar' then '{"quelle":"kohlekraftwerk","ziel":"wohngebaeude","malus":0.2}'::jsonb
  end
$$;

create or replace function public._werte(p_typ text, n int) returns jsonb
language sql stable set search_path = '' as $$
  select jsonb_build_object(
    'erzeugt',    (select coalesce(jsonb_object_agg(key, value::float8 * power(1.32, n - 1)), '{}') from jsonb_each_text(t.erzeugt)),
    'verbraucht', (select coalesce(jsonb_object_agg(key, value::float8 * power(1.32, n - 1)), '{}') from jsonb_each_text(t.verbraucht)),
    'energie',    t.energie  * power(1.32, n - 1),
    'arbeiter',   round(t.arbeiter * power(1.2, n - 1)),
    'bewohner',   round(t.bewohner * power(1.32, n - 1)),
    'lagerplatz', case when t.id = 'arche' then t.lagerplatz else round(t.lagerplatz * power(1.5, n - 1)) end,
    'gasplatz',   round(t.gasplatz * power(1.5, n - 1)),
    'umwelt',     t.umwelt * power(1.32, n - 1))
  from public.gebaeude_typen t where t.id = p_typ
$$;

-- Umwelt in der Bilanz: Bonus bei sauberer Siedlung, Einbußen bei Verschmutzung, Nachbarschafts-Malus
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
begin
  -- Umweltbelastung der Siedlung: Ausstoß aller fertigen Gebäude minus Selbstreinigung der Natur (fester Wert, wie Energie)
  select coalesce(sum((public._werte(g2.typ, g2.stufe)->>'umwelt')::float8), 0) into u_aus
    from public.gebaeude g2 where g2.user_id = p_user and g2.stufe >= 1;
  u_aus := u_aus * greatest(0, 1 - (public._regel('forschung_bonus'))::text::float8 * public._forschung_stufe(p_user, 'U1'));
  u_wert := greatest(0, u_aus - (public._regel('umwelt_natur'))::text::float8);
  select s into u_st from jsonb_array_elements(public._regel('umwelt_stufen')) s
    where (s->>'ab')::float8 <= u_wert order by (s->>'ab')::float8 desc limit 1;
  u_bonus := (u_st->>'bonus')::float8; u_arbeit := (u_st->>'arbeit')::float8; u_ertrag := (u_st->>'ertrag')::float8;

  for g in select g2.id, g2.typ, g2.stufe, g2.prioritaet, g2.q, g2.r, t.braucht_vorkommen
           from public.gebaeude g2
           join public.gebaeude_typen t on t.id = g2.typ
           where g2.user_id = p_user and g2.stufe >= 1 order by g2.id loop
    w := public._werte(g.typ, g.stufe);
    nb := nb + 1;
    ids := ids || g.id;
    pri := pri || g.prioritaet::int;
    en  := en  || case when (w->>'energie')::float8 < 0 then (w->>'energie')::float8 * f_netz
                       else (w->>'energie')::float8 * (1 + u_bonus) end;
    -- Nachbarschaft: Wohngebäude direkt neben einem Kohlekraftwerk hat weniger Bewohner
    nb_malus := g.typ = u_nb->>'ziel' and exists (select 1 from public.gebaeude n2 where n2.user_id = p_user
      and n2.typ = u_nb->>'quelle' and n2.stufe >= 1
      and (abs(n2.q - g.q) + abs(n2.r - g.r) + abs(n2.q + n2.r - g.q - g.r)) / 2 = 1);
    if nb_malus then u_nachbarn := u_nachbarn + 1; end if;
    arb := arb || (w->>'arbeiter')::float8;
    bew := bew + (w->>'bewohner')::float8 * case when g.typ = 'wohngebaeude' then f_wohn else 1 end
                 * case when nb_malus then 1 - (u_nb->>'malus')::float8 else 1 end;
    pkt := pkt || case when g.typ = any(labore) then 10 * power(1.32, g.stufe - 1) else 0 end;
    arb_sum := arb_sum + (w->>'arbeiter')::float8;
    arb_t[g.prioritaet] := arb_t[g.prioritaet] + (w->>'arbeiter')::float8;
    lager := lager + (w->>'lagerplatz')::float8;
    gas := gas + (w->>'gasplatz')::float8;
    for k in 1..nr loop
      mult := 1;
      if grund_roh ? res[k] then mult := f_berg; end if;
      if g.typ = 'treibhaus' and res[k] = 'Nahrung' then mult := 1 + fb * f_agrar; end if;
      mult := mult * (1 + u_bonus) * case when u_ertrag_geb ? g.typ then 1 - u_ertrag else 1 end;
      erz := erz || case when w->'erzeugt' ? res[k] then (w->'erzeugt'->>res[k])::float8 * mult
                    * case when gehalt_roh ? res[k] and g.braucht_vorkommen is null
                           then public._gehalt(p_user, g.q, g.r, res[k]) else 1 end
                    else 0 end;
      ver := ver || coalesce((w->'verbraucht'->>res[k])::float8, 0)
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
    wr_t := array[1,1,1]; rest := bew * versorgung * (1 - u_arbeit);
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

  for k in 1..nr loop
    erz_j := erz_j || jsonb_build_object(res[k], prod[k]);
    ver_j := ver_j || jsonb_build_object(res[k], dem[k] * inp[k]);
    raten := raten || jsonb_build_object(res[k], prod[k] - dem[k] * inp[k]);
  end loop;

  return jsonb_build_object(
    'raten', raten, 'erzeugt', erz_j, 'verbraucht', ver_j,
    'energie_erzeugt', e_prod, 'energie_bedarf', e_bed,
    'energie_anteil', case when e_bed <= 0 then 1 else least(1, e_prod / e_bed) end,
    'bewohner', bew, 'arbeiter_bedarf', arb_sum,
    'arbeiter_anteil', case when arb_sum <= 0 then 1 else least(1, bew / arb_sum) end,
    'lagerplatz', lager, 'gasplatz', gas, 'versorgung', versorgung, 'leistung', effs,
    'forschung_rate', f_rate,
    'umwelt', jsonb_build_object('wert', u_wert, 'ausstoss', u_aus, 'natur', public._regel('umwelt_natur'),
      'stufe', u_st, 'nachbarn', u_nachbarn));
end $$;
