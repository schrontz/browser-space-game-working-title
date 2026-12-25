-- Kontinent Schritt 3: Höhlen und Entscheidungen unterwegs (Lutz, 22.12.2026, Konzept docs/kontinent.md).
-- - Manche Felder haben eine Höhle (aus dem Seed). Kommt ein Trupp dort an, fragt er: untersuchen oder weiterziehen?
-- - Untersuchen: 8 % Verlustrisiko statt des normalen Risikos der Reise, dafür 500 bis 1.500 eines Rohstoffs.
-- - Wer nicht antwortet, bekommt die sichere Variante (weiterziehen, normales Risiko).

alter table public.expeditionen add column entscheidung text check (entscheidung in ('untersuchen', 'weiterziehen'));

-- Regeln: kopiert aus 20261222130000_kontinent.sql, ergänzt um die Höhlen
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
  end
$$;

-- Höhle auf einem Feld (aus dem Seed): Rohstoff und Menge, sonst null. Nie auf See und nie auf dem Siedlungsfeld.
create or replace function public._kontinent_hoehle(p_seed text, p_x int, p_y int) returns jsonb
language sql immutable set search_path = '' as $$
  select case when (p_x <> 0 or p_y <> 0)
      and public._kontinent_gelaende(p_seed, p_x, p_y) <> 'See'
      and public._zufall(p_seed, 'hoehle', p_x, p_y) < (public._kontinent_regel('hoehle_anteil'))::text::float8
    then jsonb_build_object(
      'rohstoff', public._kontinent_regel('hoehle_rohstoffe')->>floor(public._zufall(p_seed, 'hoehle_rohstoff', p_x, p_y)
                    * jsonb_array_length(public._kontinent_regel('hoehle_rohstoffe')))::int,
      'menge', round(((public._kontinent_regel('hoehle_menge_min'))::text::numeric
                 + public._zufall(p_seed, 'hoehle_menge', p_x, p_y)::numeric
                 * ((public._kontinent_regel('hoehle_menge_max'))::text::numeric - (public._kontinent_regel('hoehle_menge_min'))::text::numeric)) / 100) * 100)
  end
$$;

-- Ankunft am Ziel: nach der Hälfte der normalen Reisezeit
create or replace function public._reise_ankunft(p_start double precision, p_x int, p_y int) returns double precision
language sql immutable set search_path = '' as $$ select p_start + (public._reise(p_x, p_y)->>'dauer')::float8 / 2 $$;

-- Zurückgekehrte Trupps: Feld aufdecken, Höhlenfund gutschreiben, Bericht schreiben
create or replace function public._expeditionen_abschliessen(p_user uuid, p_zeit double precision) returns void
language plpgsql set search_path = '' as $$
declare e record; s text := public._kontinent_seed(p_user); gel text; h jsonb; txt text;
begin
  for e in select * from public.expeditionen where user_id = p_user and not abgeschlossen and ende <= p_zeit + 1e-9
           order by ende, id loop
    gel := public._kontinent_gelaende(s, e.x, e.y);
    h := public._kontinent_hoehle(s, e.x, e.y);
    if e.ergebnis = 'verloren' then
      delete from public.trupps where id = e.trupp_id;
      txt := case when e.entscheidung = 'untersuchen'
        then 'Der Trupp ist bei der Untersuchung der Höhle verschüttet worden. Das Feld bleibt im Nebel.'
        else 'Der Trupp ist nicht zurückgekehrt (Bodeneinbruch). Das Feld bleibt im Nebel.' end;
    else
      insert into public.kontinent_erkundet (user_id, x, y) values (p_user, e.x, e.y) on conflict do nothing;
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

-- Teil des Spielstands: Expeditionszentrum, Trupps, Reisen (mit Höhle, sobald der Trupp dort ist), letzte Berichte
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
        order by t.id) from public.trupps t where t.user_id = p_user), '[]'),
    'reisen', coalesce((select jsonb_agg(jsonb_build_object('id', e.id, 'x', e.x, 'y', e.y, 'start', e.start, 'ende', e.ende,
          'trupp_id', e.trupp_id, 'ankunft', public._reise_ankunft(e.start, e.x, e.y), 'entscheidung', e.entscheidung,
          -- Höhle erst zeigen, wenn der Trupp angekommen ist (der Seed bleibt auf dem Server)
          'hoehle', st.spielzeit + 1e-9 >= public._reise_ankunft(e.start, e.x, e.y)
                    and public._kontinent_hoehle(public._kontinent_seed(p_user), e.x, e.y) is not null)
        order by e.ende) from public.expeditionen e, public.spielstaende st
        where e.user_id = p_user and not e.abgeschlossen and st.user_id = p_user), '[]'),
    'berichte', coalesce((select jsonb_agg(b) from (
        select jsonb_build_object('id', e.id, 'x', e.x, 'y', e.y, 'ende', e.ende, 'ergebnis', e.ergebnis, 'bericht', e.bericht) b
        from public.expeditionen e where e.user_id = p_user and e.abgeschlossen order by e.ende desc, e.id desc limit 5) x), '[]'))
$$;

-- Entscheidung an der Höhle
create or replace function public.spiel_hoehle(p_reise bigint, p_untersuchen boolean) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare u uuid := auth.uid(); st record; e record;
begin
  perform public._aktualisieren(u);
  select * into st from public.spielstaende where user_id = u;
  select * into e from public.expeditionen where id = p_reise and user_id = u and not abgeschlossen for update;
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
  return public._stand(u);
end $$;

revoke execute on function public._kontinent_hoehle(text, int, int), public._reise_ankunft(double precision, int, int)
  from public, anon, authenticated;
grant execute on function public.spiel_hoehle(bigint, boolean) to authenticated;
