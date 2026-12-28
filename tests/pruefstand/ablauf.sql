-- Fester Spielablauf für den Prüfstand. Jeder Schritt landet mit seinem Ergebnis in pruefstand.protokoll.
-- Ziel: möglichst viele Teile der Spiellogik einmal durchlaufen (Bauen, Engpässe, Forschung, Umwelt, Netz,
-- Kontinent, Transporte). Wo der normale Spielweg zu lang wäre, helfen Abkürzungen (geben, forschung).
-- Fehlermeldungen sind auch Ergebnisse: Sie müssen nach einem Umbau genauso kommen.
-- Läuft in einer einzigen Transaktion, dadurch steht now() still und nur pruefstand.warten() lässt Zeit vergehen.

begin;
select setseed(0.4242);
insert into auth.users (id, email) values ('00000000-0000-0000-0000-00000000a001', 'pruefstand@test');
set local test.uid = '00000000-0000-0000-0000-00000000a001';

-- Start und erste Gebäude
select pruefstand.tun('neustart', 'public.spiel_neustart()');
select pruefstand.bauen('ferritmine', 'Ferrit');
select pruefstand.bauen('steinbruch', 'Gestein');
select pruefstand.bauen('quarzitbohrer', 'Quarzit');
select pruefstand.bauen('wasserpumpe', 'Wasser');
select pruefstand.bauen('treibhaus');
select pruefstand.bauen('wohngebaeude');
select pruefstand.tun('auftrag abbrechen (unbekannt)', 'public.spiel_abbrechen(-1)');
select pruefstand.warten(60);
select pruefstand.warten(600);
select pruefstand.bauen('windrad');
select pruefstand.bauen('kohlemine', 'Kohle');
select pruefstand.bauen('lager');
select pruefstand.warten(3600);

-- Ausbauen, Zeitfaktor, Priorität, Leistung
select pruefstand.geben('{"Ferrit": 20000, "Gestein": 15000, "Quarzit": 8000}');
select pruefstand.ausbauen('ferritmine');
select pruefstand.ausbauen('steinbruch');
select pruefstand.ausbauen('quarzitbohrer');
select pruefstand.ausbauen('arche');
select pruefstand.warten(7200);
select pruefstand.ausbauen('ferritmine');
select pruefstand.ausbauen('steinbruch');
select pruefstand.ausbauen('arche');
select pruefstand.tun('zeitfaktor 10', 'public.spiel_zeitfaktor(10)');
select pruefstand.warten(3600);
select pruefstand.tun('zeitfaktor 1', 'public.spiel_zeitfaktor(1)');
select pruefstand.tun('priorität windrad', format('public.spiel_prioritaet(%s, 1)', pruefstand.gid('windrad')));
select pruefstand.tun('leistung kohlemine 50', format('public.spiel_leistung(%s, 50)', pruefstand.gid('kohlemine')));
select pruefstand.warten(1800);
select pruefstand.tun('kontinent', 'public.spiel_kontinent()', true);

-- Strom überall, dann Energie und Umwelt: Kohlekraftwerk mit Wohngebäude daneben, dann zu viele Verbraucher
select pruefstand.geben('{"Ferrit": 30000, "Gestein": 20000, "Quarzit": 10000, "Kohle": 2000, "Stahl": 3000}');
select pruefstand.tun('trassen überall', format('public.spiel_netz_bauen(''trasse'', 1, %L)', pruefstand.alle_kacheln()));
select pruefstand.bauen('windrad');
select pruefstand.bauen('windrad');
select pruefstand.bauen('kohlekraftwerk');
select pruefstand.bauen('wohngebaeude');
select pruefstand.bauen('wohngebaeude');
select pruefstand.warten(7200);
select pruefstand.ausbauen('ferritmine');
select pruefstand.ausbauen('steinbruch');
select pruefstand.ausbauen('kohlemine');
select pruefstand.ausbauen('arche');
select pruefstand.warten(86400);

-- Mehr Bewohner und Energie, damit Labore laufen
select pruefstand.geben('{"Ferrit": 40000, "Gestein": 30000, "Quarzit": 20000, "Stahl": 2000, "Kohle": 20000, "Nahrung": 20000, "Wasser": 20000}');
select pruefstand.bauen('wohngebaeude');
select pruefstand.bauen('wohngebaeude');
select pruefstand.bauen('wohngebaeude');
select pruefstand.bauen('treibhaus');
select pruefstand.bauen('wasserpumpe', 'Wasser');
select pruefstand.bauen('kohlekraftwerk');
select pruefstand.bauen('windrad');
select pruefstand.bauen('windrad');
select pruefstand.warten(7200);
select pruefstand.ausbauen('kohlekraftwerk');
select pruefstand.ausbauen('wohngebaeude');
select pruefstand.warten(7200);

-- Forschung: Labore, Forschen, Abbrechen, Erkunden
select pruefstand.geben('{"Ferrit": 40000, "Gestein": 30000, "Quarzit": 20000, "Stahl": 2000}');
select pruefstand.bauen('wirtschaftslabor');
select pruefstand.bauen('kolonielabor');
select pruefstand.bauen('umweltlabor');
select pruefstand.bauen('energielabor');
select pruefstand.warten(3600);
select pruefstand.warten(7200);
select pruefstand.tun('forschen W1', 'public.spiel_forschen(''W1'')');
select pruefstand.tun('forschen K4', 'public.spiel_forschen(''K4'')');
select pruefstand.tun('forschen U1', 'public.spiel_forschen(''U1'')');
select pruefstand.warten(7200);
select pruefstand.tun('forschen K2', 'public.spiel_forschen(''K2'')');
select pruefstand.tun('forschung abbrechen', format('public.spiel_forschung_abbrechen(%s)',
  coalesce((select max(id) from public.forschungsauftraege), -1)));
select pruefstand.forschung('K4', 1);
select pruefstand.forschung('W1', 2);
select pruefstand.forschung('E2', 1);
select pruefstand.forschung('K3', 1);
select pruefstand.forschung('U1', 1);
select pruefstand.warten(3600);
select pruefstand.tun('erkunden', format('public.spiel_erkunden(%s)', pruefstand.unbekannt()));
select pruefstand.tun('erkunden', format('public.spiel_erkunden(%s)', pruefstand.unbekannt()));
select pruefstand.warten(7200);

-- Umziehen und Abreißen
select pruefstand.tun('umziehen treibhaus', format('public.spiel_umziehen(%s, %s)', pruefstand.gid('treibhaus'), pruefstand.frei()));
select pruefstand.tun('abreißen lager', format('public.spiel_abreissen(%s)', pruefstand.gid('lager')));
select pruefstand.warten(600);

-- Strom und Wege
select pruefstand.geben('{"Ferrit": 5000, "Quarzit": 3000, "Gestein": 3000, "Stahl": 500}');
select pruefstand.tun('weg', format('public.spiel_netz_bauen(''weg'', 1, %L)',
  (select jsonb_build_array(jsonb_build_object('q', split_part(pruefstand.frei(), ', ', 1)::int, 'r', split_part(pruefstand.frei(), ', ', 2)::int)))));
select pruefstand.tun('weg', format('public.spiel_netz_bauen(''weg'', 1, %L)',
  (select jsonb_build_array(jsonb_build_object('q', split_part(pruefstand.frei(), ', ', 1)::int, 'r', split_part(pruefstand.frei(), ', ', 2)::int)))));
select pruefstand.bauen('umspannwerk');
select pruefstand.warten(3600);
select pruefstand.tun('trasse abreißen', 'public.spiel_netz_abreissen(''trasse'', -3, 0)');
select pruefstand.warten(1800);

-- Kontinent: Expeditionszentrum, Trupp, Reise, Höhle
select pruefstand.forschung('K7', 1);
select pruefstand.geben('{"Ferrit": 20000, "Gestein": 10000, "Quarzit": 5000, "Stahl": 2000, "Nahrung": 20000, "Wasser": 20000}');
select pruefstand.bauen('wohngebaeude');
select pruefstand.bauen('wohngebaeude');
select pruefstand.bauen('wohngebaeude');
select pruefstand.bauen('expeditionszentrum');
select pruefstand.warten(3600);
select pruefstand.tun('kontinent', 'public.spiel_kontinent()', true);
select pruefstand.tun('trupp ausbilden', 'public.spiel_trupp_ausbilden()');
select pruefstand.warten(7200);
select pruefstand.tun('expedition', format('public.spiel_expedition(%s)', coalesce(pruefstand.expeditionsziel(), '0, 0')));
select pruefstand.warten(3600);
select pruefstand.tun('höhle', format('public.spiel_hoehle(%s, true)', coalesce((select max(id) from public.expeditionen), -1)));
select pruefstand.warten(86400);
select pruefstand.tun('kontinent', 'public.spiel_kontinent()', true);

-- Zweite Siedlung, Logistik, Schwerpunkt
select pruefstand.forschung('K1', 1);
select pruefstand.forschung('K5', 1);
select pruefstand.geben('{"Ferrit": 30000, "Gestein": 20000, "Stahl": 3000}');
select pruefstand.tun('kapsel bauen', 'public.spiel_kapsel_bauen()');
select pruefstand.warten(86400);
select pruefstand.tun('kapsel senden', format('public.spiel_kapsel_senden(%s)', pruefstand.siedlungsplatz()));
select pruefstand.warten(172800);
select pruefstand.tun('kontinent', 'public.spiel_kontinent()', true);
select pruefstand.bauen('logistikzentrum');
select pruefstand.warten(3600);
select pruefstand.tun('liefern', format('public.spiel_liefern(%L, ''Ferrit'', 500)',
  coalesce((select id from public.siedlungen where user_id = auth.uid() and id <> public._ort() order by id limit 1),
           '00000000-0000-0000-0000-000000000000')));
select pruefstand.tun('route', format('public.spiel_route(%L, ''Gestein'', 200, 2)',
  coalesce((select id from public.siedlungen where user_id = auth.uid() and id <> public._ort() order by id limit 1),
           '00000000-0000-0000-0000-000000000000')));
select pruefstand.tun('schwerpunkt (zu groß)', 'public.spiel_schwerpunkt(''Bergbau'')');
select pruefstand.warten(7200);
select pruefstand.tun('siedlung wählen', format('public.spiel_siedlung_waehlen(%L)',
  coalesce((select id from public.siedlungen where user_id = auth.uid() and id <> public._ort() order by id limit 1),
           '00000000-0000-0000-0000-000000000000')));
select pruefstand.bauen('ferritmine', 'Ferrit');
select pruefstand.tun('schwerpunkt', 'public.spiel_schwerpunkt(''Bergbau'')');
select pruefstand.warten(14400);
select pruefstand.tun('route löschen', format('public.spiel_route_loeschen(%s)', coalesce((select max(id) from public.routen), -1)));
select pruefstand.warten(86400);
select pruefstand.tun('kontinent', 'public.spiel_kontinent()', true);

-- Planet: Steckbrief der Heimat und Lage aller Kontinente aus dem Seed
select pruefstand.tun('planet', 'public.spiel_planet()', true);
select pruefstand.tun('kontinente des planeten', '(select jsonb_agg(to_jsonb(k)) from public._planet_kontinente(public._planet_seed(auth.uid())) k)', true);

-- Raumfahrt (Planet Schritt 2): Labor erst ab Arche 5, Forschungen, Raffinerie macht aus Gas Treibstoff im Gastank
select pruefstand.tun('siedlung wählen', 'public.spiel_siedlung_waehlen(auth.uid())');
select pruefstand.geben('{"Ferrit": 5000, "Gestein": 3000, "Quarzit": 2000, "Stahl": 500, "Gas": 1200}');
select pruefstand.bauen('raumfahrtlabor');
select pruefstand.bauen('raffinerie');
update public.gebaeude set stufe = 5 where user_id = public._ort() and typ = 'arche';
update public.gebaeude set stufe = 8 where id = pruefstand.gid('windrad');   -- genug Energie für Forschung und Raffinerie
update public.gebaeude set stufe = 3 where id = pruefstand.gid('kohlemine');  -- schaltet den Gastank frei
update public.spielstaende set forschungspunkte = 500 where user_id = public._ort();
select pruefstand.bauen('raumfahrtlabor');
select pruefstand.warten(3600);
select pruefstand.bauen('raumfahrtlabor');
select pruefstand.forschung('W7', 1);
select pruefstand.tun('forschen R2 (gesperrt)', 'public.spiel_forschen(''R2'')');
select pruefstand.tun('forschen R1', 'public.spiel_forschen(''R1'')');
select pruefstand.warten(7200);
select pruefstand.bauen('raffinerie');
select pruefstand.bauen('gastank');
select pruefstand.warten(3600);
select pruefstand.warten(36000);

-- Raumfahrt (Planet Schritte 3 bis 5): Startrampe, Satellit, Landefähre, Siedlung auf einem anderen Kontinent
select pruefstand.forschung('W5', 1);
select pruefstand.forschung('R2', 1);
select pruefstand.forschung('R3', 1);
select pruefstand.forschung('R5', 2);
select pruefstand.geben('{"Ferrit": 60000, "Gestein": 40000, "Beton": 2000, "Stahl": 8000, "Silizium": 2000, "Plastik": 2000, "Treibstoff": 4000, "Nahrung": 900000, "Wasser": 900000}');
select pruefstand.tun('sonnensystem ohne satellit', 'public.spiel_sonnensystem()');
select pruefstand.tun('satellit ohne rampe', 'public.spiel_satellit()');
select pruefstand.bauen('startrampe');
select pruefstand.warten(3600);
update public.gebaeude set stufe = 2 where user_id = public._ort() and typ in ('startrampe', 'expeditionszentrum');
update public.gebaeude set stufe = 14 where id in (pruefstand.gid('wohngebaeude'), pruefstand.gid('windrad'));
select pruefstand.tun('satellit', 'public.spiel_satellit()');
select pruefstand.tun('satellit (zweiter)', 'public.spiel_satellit()');
select pruefstand.tun('trupp ausbilden', 'public.spiel_trupp_ausbilden()');
select pruefstand.tun('fähre ohne forschung', 'public.spiel_faehre(1)');
select pruefstand.forschung('R4', 1);
select pruefstand.forschung('R6', 1);
select pruefstand.warten(86400);
select pruefstand.tun('planet (halb aufgedeckt)', 'public.spiel_planet()', true);
select pruefstand.warten(86400);
select pruefstand.tun('planet', 'public.spiel_planet()', true);
-- Sonnensystem: mit dem Satelliten sichtbar, zweimal gefragt = dasselbe System
select pruefstand.tun('sonnensystem', 'public.spiel_sonnensystem()', true);
select pruefstand.tun('sonnensystem (gleich geblieben)', '(select public.spiel_sonnensystem() = public.spiel_sonnensystem())', true);
select pruefstand.tun('fähre', 'public.spiel_faehre(1)');
select pruefstand.warten(7200);
select pruefstand.tun('kontinent 1', 'public.spiel_kontinent(1)', true);
select pruefstand.tun('expedition auf kontinent 1', format('public.spiel_expedition(%s)', coalesce(pruefstand.expeditionsziel_auf(1), '0, 0, 1')));
select pruefstand.tun('kapsel bauen', 'public.spiel_kapsel_bauen()');
select pruefstand.warten(14400);
select pruefstand.tun('kapsel senden auf kontinent 1', 'public.spiel_kapsel_senden(0, 0, 1)');
select pruefstand.warten(7200);
select pruefstand.tun('kontinent 1', 'public.spiel_kontinent(1)', true);
select pruefstand.tun('liefern über das meer', format('public.spiel_liefern(%L, ''Ferrit'', 10)', (select id from public.siedlungen where user_id = auth.uid() and nr = 1)));
select pruefstand.tun('siedlung wählen', format('public.spiel_siedlung_waehlen(%L)', (select id from public.siedlungen where user_id = auth.uid() and nr = 1)));
select pruefstand.warten(3600);

-- Höhlen: früher übersprungene bleiben offen, selbst erkunden, würfeln, Einsturz
select pruefstand.tun('siedlung wählen', format('public.spiel_siedlung_waehlen(%L)', auth.uid()));
select pruefstand.tun('höhle, wo keine ist', 'public.spiel_hoehle_betreten(0, 0)');
select pruefstand.hoehle(true) as feld \gset
select pruefstand.tun('höhle offen', format('pruefstand.hoehle_stand(%L)', :'feld'), true);
select pruefstand.tun('höhle betreten', format('public.spiel_hoehle_betreten(%s)', :'feld'), true);
select pruefstand.tun('höhle ohne beute verlassen', format('public.spiel_hoehle_ende(%s, true, 0)', :'feld'));
select pruefstand.tun('höhle noch offen', format('pruefstand.hoehle_stand(%L)', :'feld'), true);
select pruefstand.tun('höhle eingestürzt', format('public.spiel_hoehle_ende(%s, false, 500)', :'feld'));
select pruefstand.tun('höhle offen, trupp weg', format('pruefstand.hoehle_stand(%L)', :'feld'), true);
select pruefstand.tun('höhle mit zu viel beute', format('public.spiel_hoehle_ende(%s, true, 999999)', :'feld'));
select pruefstand.tun('höhle leer, beute begrenzt', format('pruefstand.hoehle_stand(%L)', :'feld'), true);
select pruefstand.tun('höhle ein zweites mal', format('public.spiel_hoehle_ende(%s, true, 500)', :'feld'));
select pruefstand.hoehle(true) as feld \gset
select pruefstand.tun('höhle würfeln', format('public.spiel_hoehle_wuerfeln(%s)', :'feld'));
select pruefstand.tun('höhle gewürfelt', format('pruefstand.hoehle_stand(%L)', :'feld'), true);
-- Trupp steht gerade davor: Funde kommen erst mit der Rückkehr
select pruefstand.hoehle(false) as feld \gset
select pruefstand.tun('höhle auf der reise', format('public.spiel_hoehle_ende(%s, true, 700)', :'feld'));
select pruefstand.tun('trupp noch unterwegs', format('pruefstand.hoehle_stand(%L)', :'feld'), true);
select pruefstand.warten(6000);
select pruefstand.tun('trupp zurück', format('pruefstand.hoehle_stand(%L)', :'feld'), true);
select pruefstand.hoehle(false) as feld \gset
select pruefstand.tun('einsturz auf der reise', format('public.spiel_hoehle_ende(%s, false, 700)', :'feld'));
select pruefstand.tun('trupp verschüttet', format('pruefstand.hoehle_stand(%L)', :'feld'), true);
select pruefstand.tun('kontinent', 'public.spiel_kontinent()', true);

-- Funde aus Höhlen: je Höhle einer, keiner doppelt, leere Stufe, alles gefunden, lesen, Lücken im Text
select pruefstand.tun('funde', 'public.spiel_funde()', true);
select pruefstand.tun('fund gelesen', format('public.spiel_fund_gelesen(%s)', (select max(id) from public.lore_funde where user_id = auth.uid())));
select pruefstand.tun('noch neu', 'public._stand_lore(auth.uid())', true);
select pruefstand.tun('dieselbe höhle noch einmal', '(select count(public._fund_aus_hoehle(f.user_id, f.nr, f.x, f.y)::text) from (select * from public.lore_funde where user_id = auth.uid()) f)');
select pruefstand.tun('90 weitere höhlen', '(select count(public._fund_aus_hoehle(auth.uid(), 1, n, 0)::text) from generate_series(100, 189) n)');
select pruefstand.tun('jeder schnipsel einmal', '(select jsonb_object_agg(stufe, anzahl) from (select stufe, count(*) as anzahl from public.lore_funde where user_id = auth.uid() group by stufe) z)', true);
select pruefstand.tun('wissen', 'public._lore_wissen(auth.uid())', true);
select pruefstand.tun('lücken', '(select jsonb_agg(public._lore_lesbar(''Der Fluss{2}, „Größe{4}“.'', n)) from generate_series(0, 5) n)', true);

-- Alte Sprache: erst mit einem Fund der Stufe 4 da, füllt Lücken auch in alten Funden
create temp table stimmen as select * from public.lore_funde where user_id = auth.uid() and stufe = 4;
delete from public.lore_funde where user_id = auth.uid() and stufe = 4;
select pruefstand.tun('alte sprache ohne fund', '(select jsonb_build_object(''sichtbar'', count(*), ''sperre'', public._forschung_sperre(auth.uid(), ''K8'')) from jsonb_array_elements(public._forschung_stand(auth.uid())->''liste'') x where x->>''id'' = ''K8'')', true);
select pruefstand.tun('alte sprache forschen ohne fund', 'public.spiel_forschen(''K8'')');
insert into public.lore_funde overriding system value select * from stimmen;
select pruefstand.tun('alte sprache mit fund', '(select x from jsonb_array_elements(public._forschung_stand(public._forschungsort(auth.uid()))->''liste'') x where x->>''id'' = ''K8'')', true);
select pruefstand.tun('stimme ohne forschung', '(select public._fund_anzeigen(f) from public.lore_funde f where f.user_id = auth.uid() and f.stufe = 4 order by f.id limit 1)', true);
select pruefstand.forschung('K8', 3);
select pruefstand.tun('stimme auf stufe 3', '(select public._fund_anzeigen(f) from public.lore_funde f where f.user_id = auth.uid() and f.stufe = 4 order by f.id limit 1)', true);
select pruefstand.forschung('K8', 5);
select pruefstand.tun('stimme auf stufe 5', '(select public._fund_anzeigen(f) from public.lore_funde f where f.user_id = auth.uid() and f.stufe = 4 order by f.id limit 1)', true);
select pruefstand.tun('alte sprache höchststufe', '(select to_jsonb(public._forschung_sperre(auth.uid(), ''K8'')))', true);

-- Technik-Funde: Rabatt anzeigen, einmal nutzen, beim Abbrechen zurück, Punkte bei fertiger Forschung (3-05 gehört zu K2)
create function pruefstand.k2() returns jsonb language sql as $$
  select jsonb_build_object('naechste', (select x->'naechste' from jsonb_array_elements(public._forschung_stand(public._forschungsort(auth.uid()))->'liste') x where x->>'id' = 'K2'),
    'punkte', (select round(forschungspunkte) from public.spielstaende where user_id = public._forschungsort(auth.uid())),
    'fund', (select public._fund_anzeigen(f)->'hilft' from public.lore_funde f where f.user_id = auth.uid() and f.stufe = 3 and f.nummer = 5)) $$;
select pruefstand.forschung('K2', 0);
update public.lore_funde set punkte = null, rabatt_stufe = null where user_id = auth.uid() and stufe = 3 and nummer = 5;
update public.spielstaende set forschungspunkte = 1000 where user_id = public._forschungsort(auth.uid());
select public._technik_auswerten(id) from public.lore_funde where user_id = auth.uid() and stufe = 3 and nummer = 5;
select pruefstand.tun('rabatt offen', 'pruefstand.k2()', true);
select pruefstand.tun('forschen mit rabatt', 'public.spiel_forschen(''K2'')');
select pruefstand.tun('rabatt genutzt', 'pruefstand.k2()', true);
select pruefstand.tun('abbrechen', format('public.spiel_forschung_abbrechen(%s)', (select max(id) from public.forschungsauftraege where forschung = 'K2')));
select pruefstand.tun('rabatt wieder da', 'pruefstand.k2()', true);
select pruefstand.forschung('K2', 10);
select public._technik_auswerten(id) from public.lore_funde where user_id = auth.uid() and stufe = 3 and nummer = 5;
select pruefstand.tun('punkte statt rabatt', 'pruefstand.k2()', true);
select public._technik_auswerten(id) from public.lore_funde where user_id = auth.uid() and stufe = 3 and nummer = 5;
select pruefstand.tun('punkte nur einmal', 'pruefstand.k2()', true);

-- Ergebnis als JSON ausgeben
\pset tuples_only on
\pset format unaligned
\o :ausgabe
-- Ein Schritt pro Zeile, damit Git-Unterschiede lesbar bleiben
select '[' || string_agg(jsonb_build_object('nr', nr, 'schritt', schritt, 'ergebnis', ergebnis)::text, E',\n' order by nr) || ']'
  from pruefstand.protokoll;
\o
rollback;
