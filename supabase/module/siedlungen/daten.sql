-- Modul siedlungen: Grunddaten.
-- Aktueller Stand. Bei Änderungen diese Datei anpassen UND eine Migration anlegen;
-- die Prüfung module_pruefen.sh stellt sicher, dass beides dasselbe ergibt.

-- Spielwerte (Tabelle regeln)
INSERT INTO public.regeln (bereich, name, modul, wert, beschreibung) VALUES ('kontinent', 'siedlungen_max', 'siedlungen', '4', 'Siedlungen');
INSERT INTO public.regeln (bereich, name, modul, wert, beschreibung) VALUES ('kontinent', 'kacheln_max', 'siedlungen', '610', 'alle freigeschalteten Ringe aller Siedlungen zusammen');
INSERT INTO public.regeln (bereich, name, modul, wert, beschreibung) VALUES ('kontinent', 'ringe_max', 'siedlungen', '10', 'Arche höchstens 8 Ringe, mit Landvermessung 10');
INSERT INTO public.regeln (bereich, name, modul, wert, beschreibung) VALUES ('kontinent', 'kapsel_kosten', 'siedlungen', '{"Stahl": 500, "Ferrit": 5000, "Gestein": 3000}', 'jede weitere das Doppelte');
INSERT INTO public.regeln (bereich, name, modul, wert, beschreibung) VALUES ('kontinent', 'kapsel_bauzeit', 'siedlungen', '14400', '4 Stunden; ❓ eine nach der anderen');
INSERT INTO public.regeln (bereich, name, modul, wert, beschreibung) VALUES ('kontinent', 'kapsel_reise_feld', 'siedlungen', '3600', '1 Stunde pro Feld');
INSERT INTO public.regeln (bereich, name, modul, wert, beschreibung) VALUES ('kontinent', 'schwerpunkte', 'siedlungen', '{"Bergbau": ["ferritmine", "quarzitbohrer", "steinbruch", "kohlemine", "gasfoerderung", "oelbohrturm", "seltene_erden_mine"], "Industrie": ["stahlwerk", "betonmischwerk", "glashuette", "kunststoffwerk", "siliziumschmelze"], "Landwirtschaft": ["treibhaus", "wasserpumpe"]}', 'Schwerpunkte ❓ Zuordnung der Gebäude');
INSERT INTO public.regeln (bereich, name, modul, wert, beschreibung) VALUES ('kontinent', 'schwerpunkt_bonus', 'siedlungen', '0.2', NULL);
INSERT INTO public.regeln (bereich, name, modul, wert, beschreibung) VALUES ('kontinent', 'schwerpunkt_ringe_max', 'siedlungen', '5', NULL);
INSERT INTO public.regeln (bereich, name, modul, wert, beschreibung) VALUES ('kontinent', 'schwerpunkt_wechsel_kosten', 'siedlungen', '{"Stahl": 500, "Ferrit": 5000}', NULL);
INSERT INTO public.regeln (bereich, name, modul, wert, beschreibung) VALUES ('kontinent', 'schwerpunkt_wechsel_zeit', 'siedlungen', '43200', '12 Stunden ohne Bonus');
INSERT INTO public.regeln (bereich, name, modul, wert, beschreibung) VALUES ('kontinent', 'lage_anteil', 'siedlungen', '0.2', 'Reiche Lagen ❓ etwa jedes fünfte Feld');
INSERT INTO public.regeln (bereich, name, modul, wert, beschreibung) VALUES ('kontinent', 'lage_rohstoffe', 'siedlungen', '["Öl", "Gas", "Seltene Erden"]', NULL);
INSERT INTO public.regeln (bereich, name, modul, wert, beschreibung) VALUES ('kontinent', 'lage_bonus', 'siedlungen', '0.5', '❓ +50 % Förderung dieses Rohstoffs');
INSERT INTO public.regeln (bereich, name, modul, wert, beschreibung) VALUES ('kontinent', 'siedlungsplatz_anteil', 'siedlungen', '0.5', '❓ etwa jedes zweite Feld mit Ebene, Wald oder Hügel');
