-- Modul lore: Funktionen und ihre Rechte.
-- Aktueller Stand. Bei Änderungen diese Datei anpassen UND eine Migration anlegen;
-- die Prüfung module_pruefen.sh stellt sicher, dass beides dasselbe ergibt.

CREATE FUNCTION public._fund_anzeigen(p_fund public.lore_funde) RETURNS jsonb
    LANGUAGE sql STABLE
    SET search_path TO ''
    AS $$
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
$$;

CREATE FUNCTION public._fund_aus_hoehle(p_spieler uuid, p_nr integer, p_x integer, p_y integer) RETURNS void
    LANGUAGE plpgsql
    SET search_path TO ''
    AS $$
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
end $$;

CREATE FUNCTION public._lore_forschung_offen(p_user uuid, p_forschung text) RETURNS boolean
    LANGUAGE sql STABLE
    SET search_path TO ''
    AS $$
  -- „Alte Sprache“ erscheint erst mit dem ersten lückenhaften Fund, alle anderen Forschungen immer
  select p_forschung <> 'K8' or exists (select 1 from public.lore_funde f where f.user_id = public._spieler(p_user) and f.stufe = 4)
$$;

CREATE FUNCTION public._lore_lesbar(p_text text, p_sprache integer) RETURNS text
    LANGUAGE plpgsql IMMUTABLE
    SET search_path TO ''
    AS $$
  -- wort{3} wird ab Sprachstufe 3 zu „wort“, vorher zu Kästchen in derselben Länge
declare t text := p_text; m text[];
begin
  loop
    m := regexp_match(t, '([^[:space:]{}„“»«(]+)\{([0-9])\}');
    exit when m is null;
    t := replace(t, m[1] || '{' || m[2] || '}', case when m[2]::int <= p_sprache then m[1] else repeat('▒', length(m[1])) end);
  end loop;
  return t;
end $$;

CREATE FUNCTION public._lore_regel(p_name text) RETURNS jsonb
    LANGUAGE sql STABLE
    SET search_path TO ''
    AS $$
  select wert from public.regeln where bereich = 'lore' and name = p_name
$$;

CREATE FUNCTION public._lore_wissen(p_spieler uuid) RETURNS double precision
    LANGUAGE sql STABLE
    SET search_path TO ''
    AS $$
  -- Wie viel Prozent der Geschichte der Spieler kennt
  select coalesce(sum((public._lore_regel('stufen')->(f.stufe - 1)->>'wissen')::float8), 0) from public.lore_funde f where f.user_id = p_spieler
$$;

CREATE FUNCTION public._stand_lore(p_user uuid) RETURNS jsonb
    LANGUAGE sql STABLE
    SET search_path TO ''
    AS $$
  -- Nur das Nötigste, damit der Stand klein bleibt; die ganze Liste holt spiel_funde. Ohne Fund steht nichts darin.
  select coalesce((select jsonb_build_object('funde', jsonb_build_object(
      'neu', (select count(*) from public.lore_funde n where n.user_id = f.user_id and not n.gelesen),
      'letzter', public._fund_anzeigen(f)))
    from public.lore_funde f where f.user_id = public._spieler(p_user) order by f.id desc limit 1), '{}')
$$;

CREATE FUNCTION public._technik_auswerten(p_fund bigint) RETURNS void
    LANGUAGE plpgsql
    SET search_path TO ''
    AS $$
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
end $$;

CREATE FUNCTION public._technik_forschung(p_nummer integer) RETURNS text
    LANGUAGE sql STABLE
    SET search_path TO ''
    AS $$
  select public._lore_regel('technik')->'forschung'->>(p_nummer - 1)
$$;

CREATE FUNCTION public._technik_rabatt(p_user uuid, p_forschung text) RETURNS bigint
    LANGUAGE sql STABLE
    SET search_path TO ''
    AS $$
  -- Der Fund, dessen Rabatt für diese Forschung noch offen ist, sonst leer
  select f.id from public.lore_funde f
  where f.user_id = public._spieler(p_user) and f.stufe = 3 and f.rabatt_stufe is null and f.punkte is null
    and public._technik_forschung(f.nummer) = p_forschung
$$;

CREATE FUNCTION public.spiel_fund_gelesen(p_id bigint) RETURNS void
    LANGUAGE sql SECURITY DEFINER
    SET search_path TO ''
    AS $$
  update public.lore_funde set gelesen = true where id = p_id and user_id = auth.uid()
$$;

CREATE FUNCTION public.spiel_funde() RETURNS jsonb
    LANGUAGE sql STABLE SECURITY DEFINER
    SET search_path TO ''
    AS $$
  -- Alles für die Ansicht „Funde“, neueste zuerst
  select jsonb_build_object(
    'wissen', public._lore_wissen(auth.uid()),
    'gesamt', (select jsonb_agg(z.anzahl order by z.stufe) from (select s.stufe, count(*) as anzahl from public.lore_schnipsel s group by s.stufe) z),
    'liste', coalesce((select jsonb_agg(public._fund_anzeigen(f) order by f.id desc) from public.lore_funde f where f.user_id = auth.uid()), '[]'))
$$;

REVOKE ALL ON FUNCTION public._fund_anzeigen(p_fund public.lore_funde) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._fund_aus_hoehle(p_spieler uuid, p_nr integer, p_x integer, p_y integer) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._lore_forschung_offen(p_user uuid, p_forschung text) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._lore_lesbar(p_text text, p_sprache integer) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._lore_regel(p_name text) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._lore_wissen(p_spieler uuid) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._stand_lore(p_user uuid) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._technik_auswerten(p_fund bigint) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._technik_forschung(p_nummer integer) FROM PUBLIC;

REVOKE ALL ON FUNCTION public._technik_rabatt(p_user uuid, p_forschung text) FROM PUBLIC;

REVOKE ALL ON FUNCTION public.spiel_fund_gelesen(p_id bigint) FROM PUBLIC;
GRANT ALL ON FUNCTION public.spiel_fund_gelesen(p_id bigint) TO authenticated;

REVOKE ALL ON FUNCTION public.spiel_funde() FROM PUBLIC;
GRANT ALL ON FUNCTION public.spiel_funde() TO authenticated;
