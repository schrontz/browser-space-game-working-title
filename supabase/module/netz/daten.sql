-- Modul netz: Grunddaten.
-- Aktueller Stand. Bei Änderungen diese Datei anpassen UND eine Migration anlegen;
-- die Prüfung module_pruefen.sh stellt sicher, dass beides dasselbe ergibt.

-- Spielwerte (Tabelle regeln)
INSERT INTO public.regeln (bereich, name, modul, wert, beschreibung) VALUES ('netz', 'strom_ab_arche_stufe', 'netz', '1', '❓ 1 = ab Spielbeginn; z. B. 3 = erst ab Arche-Stufe 3');
INSERT INTO public.regeln (bereich, name, modul, wert, beschreibung) VALUES ('netz', 'arche_reichweite', 'netz', '1', 'die Arche (und jedes Umspannwerk) versorgt ihre direkten Nachbarn');
INSERT INTO public.regeln (bereich, name, modul, wert, beschreibung) VALUES ('netz', 'quelle_reichweite', 'netz', '5', 'Trassen funktionieren bis so weit um Arche oder Umspannwerk');
INSERT INTO public.regeln (bereich, name, modul, wert, beschreibung) VALUES ('netz', 'umspannwerk_plus_stufe', 'netz', '1', 'ab Stufe 2 je Stufe ein Feld weiter');
INSERT INTO public.regeln (bereich, name, modul, wert, beschreibung) VALUES ('netz', 'trasse', 'netz', '[{"name": "Stromtrasse", "stufe": 1, "kosten": {"Ferrit": 20, "Quarzit": 10}, "forschung": null, "reichweite": 1}, {"name": "Hochspannung", "stufe": 2, "kosten": {"Stahl": 10}, "forschung": "E7", "reichweite": 2}]', 'Kosten je Stufe kommen zu den Kosten der Stufen davor dazu');
INSERT INTO public.regeln (bereich, name, modul, wert, beschreibung) VALUES ('netz', 'weg', 'netz', '[{"name": "Weg", "bonus": 0.10, "stufe": 1, "kosten": {"Gestein": 30}, "forschung": null}, {"name": "Straße", "bonus": 0.15, "stufe": 2, "kosten": {"Beton": 20}, "forschung": "W8"}, {"name": "Magnetbahn", "bonus": 0.20, "stufe": 3, "kosten": {"Stahl": 20, "Seltene Erden": 10}, "forschung": "W9"}]', NULL);
INSERT INTO public.regeln (bereich, name, modul, wert, beschreibung) VALUES ('netz', 'felder_max', 'netz', '100', 'höchstens so viele Kacheln auf einmal bauen');
