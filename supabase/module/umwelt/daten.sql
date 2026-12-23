-- Modul umwelt: Grunddaten.
-- Aktueller Stand. Bei Änderungen diese Datei anpassen UND eine Migration anlegen;
-- die Prüfung module_pruefen.sh stellt sicher, dass beides dasselbe ergibt.

-- Spielwerte (Tabelle regeln)
INSERT INTO public.regeln (bereich, name, modul, wert, beschreibung) VALUES ('spiel', 'umwelt_natur', 'umwelt', '10', 'Umwelt: Selbstreinigung der Natur pro Stunde und Belastungsstufen (ab Wert)');
INSERT INTO public.regeln (bereich, name, modul, wert, beschreibung) VALUES ('spiel', 'umwelt_stufen', 'umwelt', '[{"ab": 0, "name": "sauber", "bonus": 0.10, "arbeit": 0, "ertrag": 0}, {"ab": 10, "name": "belastet", "bonus": 0, "arbeit": 0, "ertrag": 0}, {"ab": 30, "name": "verschmutzt", "bonus": 0, "arbeit": 0.10, "ertrag": 0.20}, {"ab": 60, "name": "kritisch", "bonus": 0, "arbeit": 0.25, "ertrag": 0.50}]', NULL);
INSERT INTO public.regeln (bereich, name, modul, wert, beschreibung) VALUES ('spiel', 'umwelt_ertrag_gebaeude', 'umwelt', '["treibhaus", "wasserpumpe"]', 'leiden unter Verschmutzung');
INSERT INTO public.regeln (bereich, name, modul, wert, beschreibung) VALUES ('spiel', 'umwelt_nachbar', 'umwelt', '{"ziel": "wohngebaeude", "malus": 0.2, "quelle": "kohlekraftwerk"}', NULL);
