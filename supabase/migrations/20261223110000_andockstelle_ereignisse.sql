-- Andockstelle „Ereignisse“ (#48, Schritt 4a)
-- _fortschreiben rechnet die Zeit in Abschnitten vorwärts. Jeder Abschnitt endet beim nächsten Ereignis
-- (Bau fertig, Forschung fertig, Transport kommt an …). Bisher fragte _fortschreiben jede Tabelle selbst ab.
-- Jetzt meldet jedes Modul sein nächstes Ereignis über _ereignis_<modul>, und _ereignisse_abschliessen ruft die
-- Abschluss-Funktionen aller Module auf. Ein neues Modul trägt sich dort mit einer Zeile ein; _fortschreiben
-- selbst bleibt unverändert. Am Ergebnis ändert sich nichts.

create or replace function public._ereignis_gebaeude(p_user uuid, p_zeit float8, p_bilanz jsonb) returns float8
language sql stable set search_path = '' as $$
  -- Gebäude: nächster fertiger Bauauftrag
  select min(bau_ende) from public.bauauftraege where user_id = p_user and bau_ende is not null
$$;

create or replace function public._ereignis_forschung(p_user uuid, p_zeit float8, p_bilanz jsonb) returns float8
language sql stable set search_path = '' as $$
  -- Forschung: nächste fertige Forschung (pausierte zählen nicht, ihre Zeit läuft nicht)
  select min(ende) from public.forschungsauftraege where user_id = p_user and ende is not null
    and id <> all(array(select jsonb_array_elements_text(p_bilanz->'forschung_pausiert'))::bigint[])
$$;

create or replace function public._ereignis_erkundung(p_user uuid, p_zeit float8, p_bilanz jsonb) returns float8
language sql stable set search_path = '' as $$
  -- Erkundung: nächste fertige Erkundung (pausierte zählen nicht)
  select min(ende) from public.erkundungen where user_id = p_user and ende is not null
    and id <> all(array(select jsonb_array_elements_text(p_bilanz->'erkundung_pausiert'))::bigint[])
$$;

create or replace function public._ereignis_kontinent(p_user uuid, p_zeit float8, p_bilanz jsonb) returns float8
language sql stable set search_path = '' as $$
  -- Kontinent: nächste Rückkehr einer Expedition (nur in der Siedlung mit dem Expeditionszentrum)
  select min(ende) from public.expeditionen where user_id = public._spieler(p_user) and not abgeschlossen
    and p_user = public._expeditionsort(public._spieler(p_user))
$$;

create or replace function public._ereignis_siedlungen(p_user uuid, p_zeit float8, p_bilanz jsonb) returns float8
language sql stable set search_path = '' as $$
  -- Siedlungen: Ende einer Schwerpunkt-Umstellung und nächste fertige Siedlerkapsel
  select least(
    (select schwerpunkt_ab from public.spielstaende where user_id = p_user and schwerpunkt_ab > p_zeit),
    (select min(ende) from public.kapseln where user_id = public._spieler(p_user) and ende is not null
       and p_user = public._expeditionsort(public._spieler(p_user))))
$$;

create or replace function public._ereignis_logistik(p_user uuid, p_zeit float8, p_bilanz jsonb) returns float8
language sql stable set search_path = '' as $$
  -- Logistik: Ankunft hier, Rückkehr hierher, fällige Routen von hier
  select least(
    (select min(ankunft) from public.transporte where ort_nach = p_user and not geliefert),
    (select min(zurueck) from public.transporte where user_id = p_user and not frei),
    (select min(naechste) from public.routen where user_id = p_user))
$$;

create or replace function public._naechstes_ereignis(p_user uuid, p_zeit float8, p_bilanz jsonb) returns float8
language sql stable set search_path = '' as $$
  -- Kern: frühestes Ereignis aller Module (null = keins). Neues Modul: eine Zeile ergänzen.
  select least(
    public._ereignis_gebaeude(p_user, p_zeit, p_bilanz),
    public._ereignis_forschung(p_user, p_zeit, p_bilanz),
    public._ereignis_erkundung(p_user, p_zeit, p_bilanz),
    public._ereignis_kontinent(p_user, p_zeit, p_bilanz),
    public._ereignis_siedlungen(p_user, p_zeit, p_bilanz),
    public._ereignis_logistik(p_user, p_zeit, p_bilanz))
$$;

create or replace function public._ereignisse_abschliessen(p_user uuid, p_zeit float8, p_bis float8) returns void
language plpgsql set search_path = '' as $$
  -- Kern: alle fälligen Ereignisse bis p_zeit abschließen. Neues Modul: eine Zeile ergänzen (Reihenfolge zählt).
begin
  perform public._auftraege_abschliessen(p_user, p_zeit);
  perform public._forschung_abschliessen(p_user, p_zeit);
  perform public._erkundung_abschliessen(p_user, p_zeit);
  perform public._expeditionen_abschliessen(p_user, p_zeit);
  perform public._kapseln_abschliessen(p_user, p_zeit, p_bis);
  perform public._transporte_abschliessen(p_user, p_zeit);
end $$;

CREATE OR REPLACE FUNCTION public._fortschreiben(p_user uuid, p_bis double precision) RETURNS void
    LANGUAGE plpgsql
    SET search_path TO ''
    AS $$
declare
  res text[] := array(select jsonb_array_elements_text(public._regel('rohstoffe')));
  t float8; v jsonb; bil jsonb; cap float8; cap_lager float8; cap_gas float8; tn float8; te float8;
  rate float8; s float8; neu float8; k int; runde int := 0;
  fp float8; fmax float8; fpause bigint[]; epause bigint[];
begin
  loop
    runde := runde + 1;
    select spielzeit, vorrat, forschungspunkte into t, v, fp from public.spielstaende where user_id = p_user for update;
    bil := public._bilanz(p_user, v);
    cap_lager := (bil->>'lagerplatz')::float8;
    cap_gas := (bil->>'gasplatz')::float8;
    -- Abschnitt endet beim nächsten Ereignis eines Moduls …
    tn := p_bis;
    te := public._naechstes_ereignis(p_user, t, bil);
    if te is not null then tn := least(tn, greatest(te, t)); end if;
    -- … oder wenn ein Lager leer oder voll wird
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
      fpause := array(select jsonb_array_elements_text(bil->'forschung_pausiert'))::bigint[];
      epause := array(select jsonb_array_elements_text(bil->'erkundung_pausiert'))::bigint[];
      update public.forschungsauftraege set start = start + (tn - t), ende = ende + (tn - t) where id = any(fpause);
      update public.erkundungen set start = start + (tn - t), ende = ende + (tn - t) where id = any(epause);
    end if;
    perform public._ereignisse_abschliessen(p_user, tn, p_bis);

    exit when tn >= p_bis or runde > 5000;
  end loop;
end $$;

revoke execute on function
  public._ereignis_gebaeude(uuid, float8, jsonb), public._ereignis_forschung(uuid, float8, jsonb),
  public._ereignis_erkundung(uuid, float8, jsonb), public._ereignis_kontinent(uuid, float8, jsonb),
  public._ereignis_siedlungen(uuid, float8, jsonb), public._ereignis_logistik(uuid, float8, jsonb),
  public._naechstes_ereignis(uuid, float8, jsonb), public._ereignisse_abschliessen(uuid, float8, float8)
  from public, anon, authenticated;
