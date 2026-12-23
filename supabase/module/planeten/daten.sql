-- Modul planeten: Grunddaten.
-- Aktueller Stand. Bei Änderungen diese Datei anpassen UND eine Migration anlegen;
-- die Prüfung module_pruefen.sh stellt sicher, dass beides dasselbe ergibt.

-- Spielwerte (Tabelle regeln)
INSERT INTO public.regeln (bereich, name, modul, wert, beschreibung) VALUES ('planet', 'heimat', 'planeten', '{"typ": "Erdähnlich", "material": "Gestein", "groesse": 1, "dichte": 1, "einstrahlung": 1, "druck": 1, "luft": "atembar", "wasser": 70, "waerme": 1, "treibhaus": 33}', 'Steckbrief des Startplaneten (docs/planeten-steckbrief.md), für alle Spieler gleich. Der Typ steht hier fest, bis das Sonnensystem ihn ausrechnet');
INSERT INTO public.regeln (bereich, name, modul, wert, beschreibung) VALUES ('planet', 'kontinente', 'planeten', '5', 'Zahl der Kontinente auf dem Startplaneten, für alle gleich');
INSERT INTO public.regeln (bereich, name, modul, wert, beschreibung) VALUES ('planet', 'zonen', 'planeten', '[{"name": "tropisch", "von": 0, "bis": 12}, {"name": "trocken", "von": 18, "bis": 32}, {"name": "gemäßigt", "von": 38, "bis": 52}, {"name": "arktisch", "von": 65, "bis": 78}]', '❓ Klimazonen: Breitengrade, in denen die Mitte eines Kontinents liegt (Nord oder Süd)');
INSERT INTO public.regeln (bereich, name, modul, wert, beschreibung) VALUES ('planet', 'start_zone', 'planeten', '"gemäßigt"', 'Zone des Startkontinents');
INSERT INTO public.regeln (bereich, name, modul, wert, beschreibung) VALUES ('planet', 'groessen', 'planeten', '{"groß": 27, "mittel": 22, "klein": 17}', '❓ Größen der Kontinente: Radius auf dem Globus in Grad. Der Startkontinent ist groß');
INSERT INTO public.regeln (bereich, name, modul, wert, beschreibung) VALUES ('planet', 'abstand_min', 'planeten', '6', '❓ mindestens so viel Meer (Grad) zwischen zwei Kontinenten');
