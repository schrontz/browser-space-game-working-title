-- Modul welt: Grunddaten.
-- Aktueller Stand. Bei Änderungen diese Datei anpassen UND eine Migration anlegen;
-- die Prüfung module_pruefen.sh stellt sicher, dass beides dasselbe ergibt.

-- Spielwerte (Tabelle regeln)
INSERT INTO public.regeln (bereich, name, modul, wert, beschreibung) VALUES ('spiel', 'vorkommen_rohstoffe', 'welt', '["Ferrit", "Quarzit", "Gestein", "Kohle", "Wasser", "Gas", "Öl", "Seltene Erden"]', NULL);
INSERT INTO public.regeln (bereich, name, modul, wert, beschreibung) VALUES ('spiel', 'vorkommen_start', 'welt', '2', 'je Rohstoff in den ersten 3 Ringen');
INSERT INTO public.regeln (bereich, name, modul, wert, beschreibung) VALUES ('spiel', 'vorkommen_pro_ring', 'welt', '1', 'je Rohstoff in jedem neuen Ring');
INSERT INTO public.regeln (bereich, name, modul, wert, beschreibung) VALUES ('spiel', 'vorkommen_bonus', 'welt', '1.5', 'passendes Gebäude fördert +50 %');
INSERT INTO public.regeln (bereich, name, modul, wert, beschreibung) VALUES ('spiel', 'vorkommen_selten', 'welt', '["Öl", "Seltene Erden"]', 'seltener: halb so viele Felder (mindestens 1)');
INSERT INTO public.regeln (bereich, name, modul, wert, beschreibung) VALUES ('spiel', 'gehalt_rohstoffe', 'welt', '["Ferrit", "Quarzit", "Gestein", "Kohle", "Wasser"]', NULL);
INSERT INTO public.regeln (bereich, name, modul, wert, beschreibung) VALUES ('spiel', 'gehalt_stufen', 'welt', '[{"name": "kaum", "anteil": 20, "faktor": 0.25}, {"name": "wenig", "anteil": 30, "faktor": 0.6}, {"name": "normal", "anteil": 40, "faktor": 1}, {"name": "reich", "faktor": 1.5}]', 'Gehalt jeder Kachel: kaum/wenig/normal per Zufall (Anteil in %), reich = Vorkommen-Feld');
