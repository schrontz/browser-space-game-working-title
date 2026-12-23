-- Spielwerte in eine Tabelle (#48, Schritt 3)
-- Bisher standen alle Spielwerte als lange Fallunterscheidung in _regel, _kontinent_regel und _netz_regel.
-- Jetzt stehen sie in der Tabelle regeln, eine Zeile pro Wert, mit Modul und Beschreibung. Die drei Funktionen
-- bleiben als kurze Abfrage erhalten, damit sich an allen Aufrufen nichts ändert. Alle Werte bleiben gleich.
--
-- Einen Wert ändern ist künftig eine Zeile in einer Migration:
--   update public.regeln set wert = '12' where bereich = 'spiel' and name = 'umwelt_natur';
-- (und dieselbe Änderung in supabase/module/<modul>/daten.sql)

create table public.regeln (
  bereich text not null check (bereich in ('spiel', 'kontinent', 'netz')),  -- welche Funktion den Wert liefert
  name text not null,
  modul text not null,                                                          -- Ordner unter supabase/module/
  wert jsonb not null,
  beschreibung text,
  primary key (bereich, name)
);
alter table public.regeln enable row level security;
revoke all on table public.regeln from public, anon, authenticated;
-- Spielwerte sind nicht geheim (stehen auch im Repo); der Browser darf sie lesen
grant select on table public.regeln to anon, authenticated;
create policy "Spielwerte lesen" on public.regeln for select to anon, authenticated using (true);

insert into public.regeln (bereich, name, modul, wert, beschreibung) values
  ('spiel', 'rohstoffe', 'kern', '["Ferrit", "Gestein", "Quarzit", "Wasser", "Kohle", "Nahrung", "Stahl", "Beton", "Glas", "Gas", "Öl", "Seltene Erden", "Plastik", "Silizium"]', null);
insert into public.regeln (bereich, name, modul, wert, beschreibung) values
  ('spiel', 'startvorrat', 'kern', '{"Gas": 0, "Öl": 0, "Glas": 0, "Beton": 0, "Kohle": 0, "Stahl": 0, "Ferrit": 4400, "Wasser": 200, "Gestein": 2600, "Nahrung": 200, "Plastik": 0, "Quarzit": 1000, "Silizium": 0, "Seltene Erden": 0}', null);
insert into public.regeln (bereich, name, modul, wert, beschreibung) values
  ('spiel', 'tank_rohstoffe', 'kern', '["Gas", "Öl"]', 'lagern im Tank statt im Lager');
insert into public.regeln (bereich, name, modul, wert, beschreibung) values
  ('spiel', 'verbrauch_pro_bewohner', 'kern', '{"Wasser": 10, "Nahrung": 8}', 'pro Stunde');
insert into public.regeln (bereich, name, modul, wert, beschreibung) values
  ('spiel', 'vorkommen_rohstoffe', 'welt', '["Ferrit", "Quarzit", "Gestein", "Kohle", "Wasser", "Gas", "Öl", "Seltene Erden"]', null);
insert into public.regeln (bereich, name, modul, wert, beschreibung) values
  ('spiel', 'vorkommen_start', 'welt', '2', 'je Rohstoff in den ersten 3 Ringen');
insert into public.regeln (bereich, name, modul, wert, beschreibung) values
  ('spiel', 'vorkommen_pro_ring', 'welt', '1', 'je Rohstoff in jedem neuen Ring');
insert into public.regeln (bereich, name, modul, wert, beschreibung) values
  ('spiel', 'vorkommen_bonus', 'welt', '1.5', 'passendes Gebäude fördert +50 %');
insert into public.regeln (bereich, name, modul, wert, beschreibung) values
  ('spiel', 'vorkommen_selten', 'welt', '["Öl", "Seltene Erden"]', 'seltener: halb so viele Felder (mindestens 1)');
insert into public.regeln (bereich, name, modul, wert, beschreibung) values
  ('spiel', 'gehalt_rohstoffe', 'welt', '["Ferrit", "Quarzit", "Gestein", "Kohle", "Wasser"]', null);
insert into public.regeln (bereich, name, modul, wert, beschreibung) values
  ('spiel', 'gehalt_stufen', 'welt', '[{"name": "kaum", "anteil": 20, "faktor": 0.25}, {"name": "wenig", "anteil": 30, "faktor": 0.6}, {"name": "normal", "anteil": 40, "faktor": 1}, {"name": "reich", "faktor": 1.5}]', 'Gehalt jeder Kachel: kaum/wenig/normal per Zufall (Anteil in %), reich = Vorkommen-Feld');
insert into public.regeln (bereich, name, modul, wert, beschreibung) values
  ('spiel', 'auftraege_gleichzeitig', 'gebaeude', '2', null);
insert into public.regeln (bereich, name, modul, wert, beschreibung) values
  ('spiel', 'auftraege_warteplaetze', 'gebaeude', '5', null);
insert into public.regeln (bereich, name, modul, wert, beschreibung) values
  ('spiel', 'abriss_erstattung', 'gebaeude', '0.5', null);
insert into public.regeln (bereich, name, modul, wert, beschreibung) values
  ('spiel', 'umzug_kosten', 'gebaeude', '0.25', null);
insert into public.regeln (bereich, name, modul, wert, beschreibung) values
  ('spiel', 'leistung_stufen', 'gebaeude', '[0, 25, 50, 75, 100]', null);
insert into public.regeln (bereich, name, modul, wert, beschreibung) values
  ('spiel', 'forschung_baumstufen', 'forschung', '[{"dauer": 1800, "kosten": {"Ferrit": 300, "Quarzit": 200}, "punkte": 100}, {"dauer": 7200, "kosten": {"Stahl": 200, "Ferrit": 1000, "Quarzit": 600}, "punkte": 400}, {"dauer": 28800, "kosten": {"Stahl": 200, "Ferrit": 1000, "Plastik": 200, "Quarzit": 600, "Silizium": 200}, "punkte": 1500}, {"dauer": 86400, "kosten": {"Stahl": 200, "Ferrit": 1000, "Plastik": 200, "Quarzit": 600, "Silizium": 200, "Seltene Erden": 200}, "punkte": 5000}]', 'Forschung: Kosten und Dauer (Labor Stufe 1) je Stufe im Baum');
insert into public.regeln (bereich, name, modul, wert, beschreibung) values
  ('spiel', 'forschung_bonus', 'forschung', '0.05', 'je Stufe von W1, E2, K2, K3');
insert into public.regeln (bereich, name, modul, wert, beschreibung) values
  ('spiel', 'forschung_bedarf', 'forschung', '[{"energie": 20, "arbeiter": 5}, {"energie": 40, "arbeiter": 10}, {"energie": 80, "arbeiter": 20}, {"energie": 160, "arbeiter": 40}]', 'Forschung und Erkundung brauchen Arbeiter und Energie, solange sie laufen (Lutz, 22.12.2026)');
insert into public.regeln (bereich, name, modul, wert, beschreibung) values
  ('spiel', 'forschung_bedarf_stufen', 'forschung', '[1, 3, 6, 10]', 'Forschungen mit Stufen: Stufe n zählt wie die Baum-Stufe mit Laborstufe n');
insert into public.regeln (bereich, name, modul, wert, beschreibung) values
  ('spiel', 'umwelt_natur', 'umwelt', '10', 'Umwelt: Selbstreinigung der Natur pro Stunde und Belastungsstufen (ab Wert)');
insert into public.regeln (bereich, name, modul, wert, beschreibung) values
  ('spiel', 'umwelt_stufen', 'umwelt', '[{"ab": 0, "name": "sauber", "bonus": 0.10, "arbeit": 0, "ertrag": 0}, {"ab": 10, "name": "belastet", "bonus": 0, "arbeit": 0, "ertrag": 0}, {"ab": 30, "name": "verschmutzt", "bonus": 0, "arbeit": 0.10, "ertrag": 0.20}, {"ab": 60, "name": "kritisch", "bonus": 0, "arbeit": 0.25, "ertrag": 0.50}]', null);
insert into public.regeln (bereich, name, modul, wert, beschreibung) values
  ('spiel', 'umwelt_ertrag_gebaeude', 'umwelt', '["treibhaus", "wasserpumpe"]', 'leiden unter Verschmutzung');
insert into public.regeln (bereich, name, modul, wert, beschreibung) values
  ('spiel', 'umwelt_nachbar', 'umwelt', '{"ziel": "wohngebaeude", "malus": 0.2, "quelle": "kohlekraftwerk"}', null);
insert into public.regeln (bereich, name, modul, wert, beschreibung) values
  ('spiel', 'erkundung_bekannt_bis', 'erkundung', '4', 'Kacheln erkunden');
insert into public.regeln (bereich, name, modul, wert, beschreibung) values
  ('spiel', 'erkundung_kosten', 'erkundung', '{"Ferrit": 50}', null);
insert into public.regeln (bereich, name, modul, wert, beschreibung) values
  ('spiel', 'erkundung_punkte', 'erkundung', '10', null);
insert into public.regeln (bereich, name, modul, wert, beschreibung) values
  ('spiel', 'erkundung_dauer_start', 'erkundung', '300', 'Spielsekunden in Ring 5');
insert into public.regeln (bereich, name, modul, wert, beschreibung) values
  ('spiel', 'erkundung_dauer_ring', 'erkundung', '120', 'je weiterem Ring');
insert into public.regeln (bereich, name, modul, wert, beschreibung) values
  ('spiel', 'erkundung_warteplaetze', 'erkundung', '5', 'wartende Erkundungen (Annahme)');
insert into public.regeln (bereich, name, modul, wert, beschreibung) values
  ('spiel', 'erkundung_bedarf', 'erkundung', '{"energie": 10, "arbeiter": 3}', null);
insert into public.regeln (bereich, name, modul, wert, beschreibung) values
  ('spiel', 'erkundung_kosten_faktor', 'erkundung', '1.2', 'je Ring hinter Ring 5: 20 % teurer');
insert into public.regeln (bereich, name, modul, wert, beschreibung) values
  ('kontinent', 'radius', 'kontinent', '4', '4 Ringe um die Hauptsiedlung = 61 Felder');
insert into public.regeln (bereich, name, modul, wert, beschreibung) values
  ('kontinent', 'form_radius', 'kontinent', '8', 'Form (generator_version 2) größter Abstand von der Mitte');
insert into public.regeln (bereich, name, modul, wert, beschreibung) values
  ('kontinent', 'form_felder', 'kontinent', '75', '❓ ungefähre Zahl der Felder');
insert into public.regeln (bereich, name, modul, wert, beschreibung) values
  ('kontinent', 'form_streckung_min', 'kontinent', '1.5', '❓ Länge zu Breite');
insert into public.regeln (bereich, name, modul, wert, beschreibung) values
  ('kontinent', 'form_streckung_max', 'kontinent', '2.5', null);
insert into public.regeln (bereich, name, modul, wert, beschreibung) values
  ('kontinent', 'form_kueste', 'kontinent', '1.6', 'wie zerklüftet die Küste ist');
insert into public.regeln (bereich, name, modul, wert, beschreibung) values
  ('kontinent', 'bekannt_radius', 'kontinent', '1', 'am Anfang bekannt: eigenes Feld und direkte Nachbarn');
insert into public.regeln (bereich, name, modul, wert, beschreibung) values
  ('kontinent', 'gelaende', 'kontinent', '[{"bis": 0.18, "name": "See"}, {"bis": 0.45, "name": "Ebene"}, {"bis": 0.65, "name": "Wald"}, {"bis": 0.82, "name": "Hügel"}, {"bis": 1.01, "name": "Gebirge"}]', 'Gelände nach geglättetem Zufallswert (0 bis 1), von unten nach oben. ❓ Vorschlag von Claude');
insert into public.regeln (bereich, name, modul, wert, beschreibung) values
  ('kontinent', 'trupp_kosten', 'kontinent', '{"Stahl": 100, "Ferrit": 300}', 'Trupps');
insert into public.regeln (bereich, name, modul, wert, beschreibung) values
  ('kontinent', 'trupp_ausbildung', 'kontinent', '1200', '20 Minuten Spielzeit; ❓ einer nach dem anderen');
insert into public.regeln (bereich, name, modul, wert, beschreibung) values
  ('kontinent', 'trupps_je_stufe', 'kontinent', '1', null);
insert into public.regeln (bereich, name, modul, wert, beschreibung) values
  ('kontinent', 'reise_dauer_feld', 'kontinent', '3600', 'Reisen: je Feld Entfernung (hin und zurück zusammen) 1 Stunde');
insert into public.regeln (bereich, name, modul, wert, beschreibung) values
  ('kontinent', 'reise_versorgung_feld', 'kontinent', '{"Wasser": 100, "Nahrung": 100}', null);
insert into public.regeln (bereich, name, modul, wert, beschreibung) values
  ('kontinent', 'reise_arbeiter', 'kontinent', '5', 'fehlen in der Siedlung, solange der Trupp unterwegs ist');
insert into public.regeln (bereich, name, modul, wert, beschreibung) values
  ('kontinent', 'risiko_spaet', 'kontinent', '0.15', 'Risiko kommt später zurück');
insert into public.regeln (bereich, name, modul, wert, beschreibung) values
  ('kontinent', 'spaet_faktor', 'kontinent', '1.5', '❓ dann dauert die Reise 50 % länger');
insert into public.regeln (bereich, name, modul, wert, beschreibung) values
  ('kontinent', 'risiko_verlust_nah', 'kontinent', '0.02', 'Nachbarfeld');
insert into public.regeln (bereich, name, modul, wert, beschreibung) values
  ('kontinent', 'risiko_verlust_weit', 'kontinent', '0.04', 'äußerster Ring');
insert into public.regeln (bereich, name, modul, wert, beschreibung) values
  ('kontinent', 'hoehle_anteil', 'kontinent', '0.25', 'Höhlen ❓ etwa jedes vierte Feld (nicht auf See)');
insert into public.regeln (bereich, name, modul, wert, beschreibung) values
  ('kontinent', 'hoehle_verlust', 'kontinent', '0.08', 'ersetzt das normale Risiko der Reise');
insert into public.regeln (bereich, name, modul, wert, beschreibung) values
  ('kontinent', 'hoehle_menge_min', 'kontinent', '500', null);
insert into public.regeln (bereich, name, modul, wert, beschreibung) values
  ('kontinent', 'hoehle_menge_max', 'kontinent', '1500', null);
insert into public.regeln (bereich, name, modul, wert, beschreibung) values
  ('kontinent', 'hoehle_rohstoffe', 'kontinent', '["Ferrit", "Quarzit", "Gestein", "Kohle"]', '❓');
insert into public.regeln (bereich, name, modul, wert, beschreibung) values
  ('kontinent', 'siedlungen_max', 'siedlungen', '4', 'Siedlungen');
insert into public.regeln (bereich, name, modul, wert, beschreibung) values
  ('kontinent', 'kacheln_max', 'siedlungen', '610', 'alle freigeschalteten Ringe aller Siedlungen zusammen');
insert into public.regeln (bereich, name, modul, wert, beschreibung) values
  ('kontinent', 'ringe_max', 'siedlungen', '10', 'Arche höchstens 8 Ringe, mit Landvermessung 10');
insert into public.regeln (bereich, name, modul, wert, beschreibung) values
  ('kontinent', 'kapsel_kosten', 'siedlungen', '{"Stahl": 500, "Ferrit": 5000, "Gestein": 3000}', 'jede weitere das Doppelte');
insert into public.regeln (bereich, name, modul, wert, beschreibung) values
  ('kontinent', 'kapsel_bauzeit', 'siedlungen', '14400', '4 Stunden; ❓ eine nach der anderen');
insert into public.regeln (bereich, name, modul, wert, beschreibung) values
  ('kontinent', 'kapsel_reise_feld', 'siedlungen', '3600', '1 Stunde pro Feld');
insert into public.regeln (bereich, name, modul, wert, beschreibung) values
  ('kontinent', 'schwerpunkte', 'siedlungen', '{"Bergbau": ["ferritmine", "quarzitbohrer", "steinbruch", "kohlemine", "gasfoerderung", "oelbohrturm", "seltene_erden_mine"], "Industrie": ["stahlwerk", "betonmischwerk", "glashuette", "kunststoffwerk", "siliziumschmelze"], "Landwirtschaft": ["treibhaus", "wasserpumpe"]}', 'Schwerpunkte ❓ Zuordnung der Gebäude');
insert into public.regeln (bereich, name, modul, wert, beschreibung) values
  ('kontinent', 'schwerpunkt_bonus', 'siedlungen', '0.2', null);
insert into public.regeln (bereich, name, modul, wert, beschreibung) values
  ('kontinent', 'schwerpunkt_ringe_max', 'siedlungen', '5', null);
insert into public.regeln (bereich, name, modul, wert, beschreibung) values
  ('kontinent', 'schwerpunkt_wechsel_kosten', 'siedlungen', '{"Stahl": 500, "Ferrit": 5000}', null);
insert into public.regeln (bereich, name, modul, wert, beschreibung) values
  ('kontinent', 'schwerpunkt_wechsel_zeit', 'siedlungen', '43200', '12 Stunden ohne Bonus');
insert into public.regeln (bereich, name, modul, wert, beschreibung) values
  ('kontinent', 'lage_anteil', 'siedlungen', '0.2', 'Reiche Lagen ❓ etwa jedes fünfte Feld');
insert into public.regeln (bereich, name, modul, wert, beschreibung) values
  ('kontinent', 'lage_rohstoffe', 'siedlungen', '["Öl", "Gas", "Seltene Erden"]', null);
insert into public.regeln (bereich, name, modul, wert, beschreibung) values
  ('kontinent', 'lage_bonus', 'siedlungen', '0.5', '❓ +50 % Förderung dieses Rohstoffs');
insert into public.regeln (bereich, name, modul, wert, beschreibung) values
  ('kontinent', 'siedlungsplatz_anteil', 'siedlungen', '0.5', '❓ etwa jedes zweite Feld mit Ebene, Wald oder Hügel');
insert into public.regeln (bereich, name, modul, wert, beschreibung) values
  ('kontinent', 'transport_ladung', 'logistik', '1000', 'Transporte Stufe 1, +32 % je Stufe');
insert into public.regeln (bereich, name, modul, wert, beschreibung) values
  ('kontinent', 'transport_fahrt_feld', 'logistik', '1800', '30 Minuten pro Feld');
insert into public.regeln (bereich, name, modul, wert, beschreibung) values
  ('kontinent', 'transport_arbeiter', 'logistik', '10', 'unterwegs gebunden (Lutz)');
insert into public.regeln (bereich, name, modul, wert, beschreibung) values
  ('kontinent', 'transport_energie', 'logistik', '20', '❓ unterwegs gebunden');
insert into public.regeln (bereich, name, modul, wert, beschreibung) values
  ('netz', 'strom_ab_arche_stufe', 'netz', '1', '❓ 1 = ab Spielbeginn; z. B. 3 = erst ab Arche-Stufe 3');
insert into public.regeln (bereich, name, modul, wert, beschreibung) values
  ('netz', 'arche_reichweite', 'netz', '1', 'die Arche (und jedes Umspannwerk) versorgt ihre direkten Nachbarn');
insert into public.regeln (bereich, name, modul, wert, beschreibung) values
  ('netz', 'quelle_reichweite', 'netz', '5', 'Trassen funktionieren bis so weit um Arche oder Umspannwerk');
insert into public.regeln (bereich, name, modul, wert, beschreibung) values
  ('netz', 'umspannwerk_plus_stufe', 'netz', '1', 'ab Stufe 2 je Stufe ein Feld weiter');
insert into public.regeln (bereich, name, modul, wert, beschreibung) values
  ('netz', 'trasse', 'netz', '[{"name": "Stromtrasse", "stufe": 1, "kosten": {"Ferrit": 20, "Quarzit": 10}, "forschung": null, "reichweite": 1}, {"name": "Hochspannung", "stufe": 2, "kosten": {"Stahl": 10}, "forschung": "E7", "reichweite": 2}]', 'Kosten je Stufe kommen zu den Kosten der Stufen davor dazu');
insert into public.regeln (bereich, name, modul, wert, beschreibung) values
  ('netz', 'weg', 'netz', '[{"name": "Weg", "bonus": 0.10, "stufe": 1, "kosten": {"Gestein": 30}, "forschung": null}, {"name": "Straße", "bonus": 0.15, "stufe": 2, "kosten": {"Beton": 20}, "forschung": "W8"}, {"name": "Magnetbahn", "bonus": 0.20, "stufe": 3, "kosten": {"Stahl": 20, "Seltene Erden": 10}, "forschung": "W9"}]', null);
insert into public.regeln (bereich, name, modul, wert, beschreibung) values
  ('netz', 'felder_max', 'netz', '100', 'höchstens so viele Kacheln auf einmal bauen');

create or replace function public._regel(p_name text) returns jsonb
language sql stable set search_path = '' as $$
  select wert from public.regeln where bereich = 'spiel' and name = p_name
$$;

create or replace function public._kontinent_regel(p_name text) returns jsonb
language sql stable set search_path = '' as $$
  select wert from public.regeln where bereich = 'kontinent' and name = p_name
$$;

create or replace function public._netz_regel(p_name text) returns jsonb
language sql stable set search_path = '' as $$
  select wert from public.regeln where bereich = 'netz' and name = p_name
$$;

-- Diese Funktionen lesen Spielwerte und sind deshalb nicht mehr "immutable", sondern "stable"
-- (Ergebnis kann sich ändern, wenn ein Wert in regeln geändert wird)
alter function public._erkundung_kosten(integer, integer) stable;
alter function public._kontinent_gelaende(text, integer, integer) stable;
alter function public._kontinent_hoehle(text, integer, integer) stable;
alter function public._kontinent_lage(text, integer, integer) stable;
alter function public._kontinent_form(text, integer) stable;
alter function public._siedlungsplatz(text, integer, integer) stable;
alter function public._reise(integer, integer) stable;
alter function public._reise_ankunft(double precision, integer, integer) stable;
alter function public._netz_kosten(text, integer, integer) stable;
