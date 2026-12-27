-- Modul kontinent: Grunddaten.
-- Aktueller Stand. Bei Änderungen diese Datei anpassen UND eine Migration anlegen;
-- die Prüfung module_pruefen.sh stellt sicher, dass beides dasselbe ergibt.

-- Spielwerte (Tabelle regeln)
INSERT INTO public.regeln (bereich, name, modul, wert, beschreibung) VALUES ('kontinent', 'radius', 'kontinent', '4', '4 Ringe um die Hauptsiedlung = 61 Felder');
INSERT INTO public.regeln (bereich, name, modul, wert, beschreibung) VALUES ('kontinent', 'form_radius', 'kontinent', '8', 'Form (generator_version 2) größter Abstand von der Mitte');
INSERT INTO public.regeln (bereich, name, modul, wert, beschreibung) VALUES ('kontinent', 'form_felder', 'kontinent', '75', '❓ ungefähre Zahl der Felder');
INSERT INTO public.regeln (bereich, name, modul, wert, beschreibung) VALUES ('kontinent', 'form_streckung_min', 'kontinent', '1.5', '❓ Länge zu Breite');
INSERT INTO public.regeln (bereich, name, modul, wert, beschreibung) VALUES ('kontinent', 'form_streckung_max', 'kontinent', '2.5', NULL);
INSERT INTO public.regeln (bereich, name, modul, wert, beschreibung) VALUES ('kontinent', 'form_kueste', 'kontinent', '1.6', 'wie zerklüftet die Küste ist');
INSERT INTO public.regeln (bereich, name, modul, wert, beschreibung) VALUES ('kontinent', 'bekannt_radius', 'kontinent', '1', 'am Anfang bekannt: eigenes Feld und direkte Nachbarn');
INSERT INTO public.regeln (bereich, name, modul, wert, beschreibung) VALUES ('kontinent', 'gelaende', 'kontinent', '[{"bis": 0.18, "name": "See"}, {"bis": 0.45, "name": "Ebene"}, {"bis": 0.65, "name": "Wald"}, {"bis": 0.82, "name": "Hügel"}, {"bis": 1.01, "name": "Gebirge"}]', 'Gelände nach geglättetem Zufallswert (0 bis 1), von unten nach oben. ❓ Vorschlag von Claude');
INSERT INTO public.regeln (bereich, name, modul, wert, beschreibung) VALUES ('kontinent', 'trupp_kosten', 'kontinent', '{"Stahl": 100, "Ferrit": 300}', 'Trupps');
INSERT INTO public.regeln (bereich, name, modul, wert, beschreibung) VALUES ('kontinent', 'trupp_ausbildung', 'kontinent', '1200', '20 Minuten Spielzeit; ❓ einer nach dem anderen');
INSERT INTO public.regeln (bereich, name, modul, wert, beschreibung) VALUES ('kontinent', 'trupps_je_stufe', 'kontinent', '1', NULL);
INSERT INTO public.regeln (bereich, name, modul, wert, beschreibung) VALUES ('kontinent', 'reise_dauer_feld', 'kontinent', '3600', 'Reisen: je Feld Entfernung (hin und zurück zusammen) 1 Stunde');
INSERT INTO public.regeln (bereich, name, modul, wert, beschreibung) VALUES ('kontinent', 'reise_versorgung_feld', 'kontinent', '{"Wasser": 100, "Nahrung": 100}', NULL);
INSERT INTO public.regeln (bereich, name, modul, wert, beschreibung) VALUES ('kontinent', 'reise_arbeiter', 'kontinent', '5', 'fehlen in der Siedlung, solange der Trupp unterwegs ist');
INSERT INTO public.regeln (bereich, name, modul, wert, beschreibung) VALUES ('kontinent', 'risiko_spaet', 'kontinent', '0.15', 'Risiko kommt später zurück');
INSERT INTO public.regeln (bereich, name, modul, wert, beschreibung) VALUES ('kontinent', 'spaet_faktor', 'kontinent', '1.5', '❓ dann dauert die Reise 50 % länger');
INSERT INTO public.regeln (bereich, name, modul, wert, beschreibung) VALUES ('kontinent', 'risiko_verlust_nah', 'kontinent', '0.02', 'Nachbarfeld');
INSERT INTO public.regeln (bereich, name, modul, wert, beschreibung) VALUES ('kontinent', 'risiko_verlust_weit', 'kontinent', '0.04', 'äußerster Ring');
INSERT INTO public.regeln (bereich, name, modul, wert, beschreibung) VALUES ('kontinent', 'hoehle_anteil', 'kontinent', '0.25', 'Höhlen ❓ etwa jedes vierte Feld (nicht auf See)');
INSERT INTO public.regeln (bereich, name, modul, wert, beschreibung) VALUES ('kontinent', 'hoehle_verlust', 'kontinent', '0.08', 'ersetzt das normale Risiko der Reise');
INSERT INTO public.regeln (bereich, name, modul, wert, beschreibung) VALUES ('kontinent', 'hoehle_menge_min', 'kontinent', '500', NULL);
INSERT INTO public.regeln (bereich, name, modul, wert, beschreibung) VALUES ('kontinent', 'hoehle_menge_max', 'kontinent', '1500', NULL);
INSERT INTO public.regeln (bereich, name, modul, wert, beschreibung) VALUES ('kontinent', 'hoehle_selbst_min', 'kontinent', '1000', '❓ Höhle selbst erkunden: so viel liegt mindestens darin (wie in der Probe-Höhle)');
INSERT INTO public.regeln (bereich, name, modul, wert, beschreibung) VALUES ('kontinent', 'hoehle_selbst_max', 'kontinent', '1500', '❓ und so viel höchstens');
INSERT INTO public.regeln (bereich, name, modul, wert, beschreibung) VALUES ('kontinent', 'hoehle_rohstoffe', 'kontinent', '["Ferrit", "Quarzit", "Gestein", "Kohle"]', '❓');
