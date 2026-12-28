-- Funde aus Höhlen, Schritt 4: Jeder Fund der Stufe „Technik“ macht eine passende Forschung einmalig billiger. Ist sie schon
-- fertig, gibt es Forschungspunkte.
-- Erzeugt mit werkzeuge/migration_erzeugen.py aus den Modul-Dateien, die Spalten und der Nachtrag sind von Hand ergänzt.

set check_function_bodies = off;

alter table public.lore_funde add column rabatt_stufe integer, add column punkte integer;

CREATE OR REPLACE FUNCTION public._forschung_preis(p_user uuid, p_forschung text, n integer)
 RETURNS jsonb
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
  -- Was der Spieler für seine nächste Stufe zahlt: die Kosten, mit einem offenen Fund der Stufe Technik um den Rabatt billiger.
  -- Die Dauer bleibt gleich.
  select case when public._technik_rabatt(p_user, p_forschung) is null then k else k || jsonb_build_object('rabatt', r,
      'punkte', round((k->>'punkte')::numeric * (1 - r)),
      'kosten', (select jsonb_object_agg(key, round(value::numeric * (1 - r))) from jsonb_each_text(k->'kosten'))) end
  from (select public._forschung_kosten(p_forschung, n) as k, (public._lore_regel('technik')->>'rabatt')::numeric as r) x
$function$;
revoke execute on function public._forschung_preis(uuid,text,integer) from public, anon, authenticated;

CREATE OR REPLACE FUNCTION public._forschung_stand(p_user uuid)
 RETURNS jsonb
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
  select jsonb_build_object(
      'punkte', (select s.forschungspunkte from public.spielstaende s where s.user_id = p_user),
      'vorrat_max', public._basis(p_user)->'vorrat_max',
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
            public._forschung_preis(p_user, f.id, n.stufe) || jsonb_build_object('stufe', n.stufe,
              'bedarf', public._forschung_bedarf(f.id, n.stufe),
              'dauer', public._forschung_dauer(p_user, f.id, n.stufe)) end,
          'sperre', public._forschung_sperre(p_user, f.id)) order by f.labor, f.reihenfolge)
        from public.forschung_typen f cross join lateral (select public._forschung_naechste(p_user, f.id) as stufe) n
        where public._lore_forschung_offen(p_user, f.id)),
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
$function$;
revoke execute on function public._forschung_stand(uuid) from public, anon, authenticated;

CREATE OR REPLACE FUNCTION public._fund_anzeigen(p_fund lore_funde)
 RETURNS jsonb
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
  -- Ein Fund, wie ihn der Browser zeigen darf. Unlesbare Wörter ersetzt schon der Server.
  -- Wie viel lesbar ist, bestimmt die Forschung K8 „Alte Sprache“, auch bei alten Funden.
  select jsonb_build_object('id', p_fund.id, 'stufe', p_fund.stufe, 'nummer', p_fund.nummer,
    'nr', p_fund.nr, 'x', p_fund.x, 'y', p_fund.y, 'gelesen', p_fund.gelesen,
    'titel', public._lore_lesbar(s.titel, k.stufe), 'quelle', public._lore_lesbar(s.quelle, k.stufe), 'text', public._lore_lesbar(s.text, k.stufe))
    || case when p_fund.stufe <> 3 then '{}' else jsonb_build_object('hilft', jsonb_build_object(
      'forschung', (select t.name from public.forschung_typen t where t.id = public._technik_forschung(p_fund.nummer)),
      'zustand', case when p_fund.punkte is not null then 'punkte' when p_fund.rabatt_stufe is not null then 'genutzt' else 'offen' end,
      'punkte', p_fund.punkte)) end
  from public.lore_schnipsel s cross join (select public._forschung_stufe(p_fund.user_id, 'K8') as stufe) k
  where s.stufe = p_fund.stufe and s.nummer = p_fund.nummer
$function$;
revoke execute on function public._fund_anzeigen(lore_funde) from public, anon, authenticated;

CREATE OR REPLACE FUNCTION public._fund_aus_hoehle(p_spieler uuid, p_nr integer, p_x integer, p_y integer)
 RETURNS void
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
  -- Aufrufen, sobald eine Höhle erfolgreich untersucht und der Trupp zurück ist. Jede Höhle gibt höchstens einen Fund,
  -- jeder Schnipsel kommt je Spieler einmal vor. Sind alle gefunden, passiert nichts.
declare neu bigint;
begin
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
  returning id into neu;
  perform public._technik_auswerten(neu);
end $function$;
revoke execute on function public._fund_aus_hoehle(uuid,integer,integer,integer) from public, anon, authenticated;

CREATE OR REPLACE FUNCTION public._technik_auswerten(p_fund bigint)
 RETURNS void
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
  -- Neuer Fund der Stufe Technik: Ist seine Forschung schon fertig oder bis zur höchsten Stufe beauftragt, gibt es
  -- Forschungspunkte. Sonst bleibt der Rabatt offen, bis der Spieler die nächste Stufe in Auftrag gibt.
declare f record; t record; ort uuid; pkt int;
begin
  select * into f from public.lore_funde where id = p_fund and stufe = 3 and punkte is null and rabatt_stufe is null;
  if not found then return; end if;
  select * into t from public.forschung_typen where id = public._technik_forschung(f.nummer);
  ort := public._forschungsort(f.user_id);
  if public._forschung_naechste(ort, t.id) <= t.hoechststufe then return; end if;
  pkt := round((public._forschung_kosten(t.id, t.hoechststufe)->>'punkte')::numeric * (public._lore_regel('technik')->>'rabatt')::numeric);
  update public.spielstaende set forschungspunkte = forschungspunkte + pkt where user_id = ort;
  update public.lore_funde set punkte = pkt where id = f.id;
end $function$;
revoke execute on function public._technik_auswerten(bigint) from public, anon, authenticated;

CREATE OR REPLACE FUNCTION public._technik_forschung(p_nummer integer)
 RETURNS text
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
  select public._lore_regel('technik')->'forschung'->>(p_nummer - 1)
$function$;
revoke execute on function public._technik_forschung(integer) from public, anon, authenticated;

CREATE OR REPLACE FUNCTION public._technik_rabatt(p_user uuid, p_forschung text)
 RETURNS bigint
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
  -- Der Fund, dessen Rabatt für diese Forschung noch offen ist, sonst leer
  select f.id from public.lore_funde f
  where f.user_id = public._spieler(p_user) and f.stufe = 3 and f.rabatt_stufe is null and f.punkte is null
    and public._technik_forschung(f.nummer) = p_forschung
$function$;
revoke execute on function public._technik_rabatt(uuid,text) from public, anon, authenticated;

CREATE OR REPLACE FUNCTION public.spiel_forschen(p_forschung text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare u uuid := public._forschungsort(public._spieler(public._ort())); st record; f record; n int; k jsonb; sperre text; wartend int; plaetze int;
begin
  perform public._aktualisieren(u);
  select * into st from public.spielstaende where user_id = u for update;
  select * into f from public.forschung_typen where id = p_forschung;
  if not found then raise exception 'Unbekannte Forschung'; end if;
  sperre := public._forschung_sperre(u, p_forschung);
  if sperre is not null then raise exception '%', sperre; end if;
  n := public._forschung_naechste(u, p_forschung);
  if p_forschung = 'K1' then
    -- Landvermessung bringt einen Ring in der Siedlung mit dem Kolonielabor: passt er in den Kachelvorrat?
    perform public._ring_pruefen(o, public._ringe_geplant(o) + 1)
      from (select coalesce((select g.user_id from public.gebaeude g where g.typ = 'kolonielabor'
              and g.user_id = any(public._siedlungen(public._spieler(u))) limit 1), u) as o) x;
  end if;
  k := public._forschung_preis(u, p_forschung, n);
  if st.forschungspunkte < (k->>'punkte')::float8 then
    raise exception 'Nicht genug Forschungspunkte (% von % da).', floor(st.forschungspunkte), k->>'punkte';
  end if;
  perform public._bezahlen(u, k->'kosten');
  update public.spielstaende set forschungspunkte = forschungspunkte - (k->>'punkte')::float8 where user_id = u;
  insert into public.forschungsauftraege (user_id, forschung, ziel_stufe, labor, kosten, punkte)
    values (u, p_forschung, n, f.labor, k->'kosten', (k->>'punkte')::float8);
  -- Der Rabatt aus einem Fund gilt einmal, beim Abbrechen kommt er zurück
  update public.lore_funde set rabatt_stufe = n where id = public._technik_rabatt(u, p_forschung);
  perform public._forschung_starten(u, st.spielzeit);
  select count(*) into wartend from public.forschungsauftraege where user_id = u and start is null;
  select count(distinct typ) + 1 into plaetze from public.gebaeude where user_id = u and stufe >= 1
    and typ in (select distinct labor from public.forschung_typen);
  if wartend > plaetze then
    raise exception 'Die Forschungs-Warteliste ist voll (% Plätze).', plaetze;
  end if;
  perform public._aktualisieren(public._ort());
  return public._stand(public._ort());
end $function$;
revoke execute on function public.spiel_forschen(text) from public, anon, authenticated;
grant execute on function public.spiel_forschen(text) to authenticated;

CREATE OR REPLACE FUNCTION public.spiel_forschung_abbrechen(p_auftrag bigint)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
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
  update public.lore_funde set rabatt_stufe = null
    where user_id = public._spieler(u) and stufe = 3 and rabatt_stufe = a.ziel_stufe and public._technik_forschung(nummer) = a.forschung;
  perform public._forschung_starten(u, st.spielzeit);
  perform public._aktualisieren(public._ort());
  return public._stand(public._ort());
end $function$;
revoke execute on function public.spiel_forschung_abbrechen(bigint) from public, anon, authenticated;
grant execute on function public.spiel_forschung_abbrechen(bigint) to authenticated;

insert into public.regeln (bereich, name, modul, wert, beschreibung) values
  ('lore', 'technik', 'lore', '{"rabatt": 0.2, "forschung": ["U3", "U2", "E2", "W4", "K2", "K3", "E3", "U1", "K1", "E4", "U5", "U4"]}', 'Funde der Stufe Technik: Fund Nummer n macht die n-te Forschung der Liste einmalig um den Rabatt billiger. Gibt es dort nichts mehr zu erforschen, kommt derselbe Anteil der Punkte ihrer höchsten Stufe')
  on conflict (bereich, name) do update
  set modul = excluded.modul, wert = excluded.wert, beschreibung = excluded.beschreibung;

-- Nachtrag: Wer schon einen Technik-Fund hat, dessen Forschung fertig ist, bekommt die Punkte jetzt
select public._technik_auswerten(id) from public.lore_funde where stufe = 3 order by id;
