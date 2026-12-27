-- Modul kern: Grunddaten.
-- Aktueller Stand. Bei Änderungen diese Datei anpassen UND eine Migration anlegen;
-- die Prüfung module_pruefen.sh stellt sicher, dass beides dasselbe ergibt.

-- Spielwerte (Tabelle regeln)
INSERT INTO public.regeln (bereich, name, modul, wert, beschreibung) VALUES ('spiel', 'rohstoffe', 'kern', '["Ferrit", "Gestein", "Quarzit", "Wasser", "Kohle", "Nahrung", "Stahl", "Beton", "Glas", "Gas", "Öl", "Seltene Erden", "Plastik", "Silizium", "Treibstoff"]', NULL);
INSERT INTO public.regeln (bereich, name, modul, wert, beschreibung) VALUES ('spiel', 'startvorrat', 'kern', '{"Gas": 0, "Öl": 0, "Glas": 0, "Beton": 0, "Kohle": 0, "Stahl": 0, "Ferrit": 4400, "Wasser": 200, "Gestein": 2600, "Nahrung": 200, "Plastik": 0, "Quarzit": 1000, "Silizium": 0, "Treibstoff": 0, "Seltene Erden": 0}', NULL);
INSERT INTO public.regeln (bereich, name, modul, wert, beschreibung) VALUES ('spiel', 'tank_rohstoffe', 'kern', '["Gas", "Öl", "Treibstoff"]', 'lagern im Tank statt im Lager');
INSERT INTO public.regeln (bereich, name, modul, wert, beschreibung) VALUES ('spiel', 'verbrauch_pro_bewohner', 'kern', '{"Wasser": 10, "Nahrung": 8}', 'pro Stunde');
INSERT INTO public.regeln (bereich, name, modul, wert, beschreibung) VALUES ('spiel', 'rechenzeit_max', 'kern', '3', 'Sekunden Rechenzeit je Anfrage, danach wird der Zwischenstand gespeichert (Supabase bricht nach 8 ab)');
