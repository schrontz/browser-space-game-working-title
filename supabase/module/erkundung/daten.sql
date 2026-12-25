-- Modul erkundung: Grunddaten.
-- Aktueller Stand. Bei Änderungen diese Datei anpassen UND eine Migration anlegen;
-- die Prüfung module_pruefen.sh stellt sicher, dass beides dasselbe ergibt.

-- Spielwerte (Tabelle regeln)
INSERT INTO public.regeln (bereich, name, modul, wert, beschreibung) VALUES ('spiel', 'erkundung_bekannt_bis', 'erkundung', '4', 'Kacheln erkunden');
INSERT INTO public.regeln (bereich, name, modul, wert, beschreibung) VALUES ('spiel', 'erkundung_kosten', 'erkundung', '{"Ferrit": 50}', NULL);
INSERT INTO public.regeln (bereich, name, modul, wert, beschreibung) VALUES ('spiel', 'erkundung_punkte', 'erkundung', '10', NULL);
INSERT INTO public.regeln (bereich, name, modul, wert, beschreibung) VALUES ('spiel', 'erkundung_dauer_start', 'erkundung', '300', 'Spielsekunden in Ring 5');
INSERT INTO public.regeln (bereich, name, modul, wert, beschreibung) VALUES ('spiel', 'erkundung_dauer_ring', 'erkundung', '120', 'je weiterem Ring');
INSERT INTO public.regeln (bereich, name, modul, wert, beschreibung) VALUES ('spiel', 'erkundung_warteplaetze', 'erkundung', '5', 'wartende Erkundungen (Annahme)');
INSERT INTO public.regeln (bereich, name, modul, wert, beschreibung) VALUES ('spiel', 'erkundung_bedarf', 'erkundung', '{"energie": 10, "arbeiter": 3}', NULL);
INSERT INTO public.regeln (bereich, name, modul, wert, beschreibung) VALUES ('spiel', 'erkundung_kosten_faktor', 'erkundung', '1.2', 'je Ring hinter Ring 5: 20 % teurer');
