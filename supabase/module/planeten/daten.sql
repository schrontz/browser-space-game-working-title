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
INSERT INTO public.regeln (bereich, name, modul, wert, beschreibung) VALUES ('planet', 'satellit_kosten', 'planeten', '{"Stahl": 500, "Plastik": 200, "Silizium": 300, "Treibstoff": 500}', 'Satellit bauen und starten');
INSERT INTO public.regeln (bereich, name, modul, wert, beschreibung) VALUES ('planet', 'satellit_bauzeit', 'planeten', '14400', '4 Stunden');
INSERT INTO public.regeln (bereich, name, modul, wert, beschreibung) VALUES ('planet', 'satellit_dauer', 'planeten', '172800', '48 Stunden für den ganzen Planeten');
INSERT INTO public.regeln (bereich, name, modul, wert, beschreibung) VALUES ('planet', 'faehre_kosten', 'planeten', '{"Stahl": 1000, "Plastik": 300, "Silizium": 300, "Treibstoff": 1000}', 'Landefähre für einen Trupp oder eine Siedlerkapsel');
INSERT INTO public.regeln (bereich, name, modul, wert, beschreibung) VALUES ('planet', 'faehre_dauer', 'planeten', '7200', '2 Stunden von der Startvorbereitung bis zur Landung');
INSERT INTO public.regeln (bereich, name, modul, wert, beschreibung) VALUES ('planet', 'rampe_bonus', 'planeten', '0.1', '❓ jede Stufe der Startrampe: Satellit und Fähre 10 % schneller');
INSERT INTO public.regeln (bereich, name, modul, wert, beschreibung) VALUES ('planet', 'fernerkundung_bonus', 'planeten', '0.1', 'R5: Satellit deckt je Stufe 10 % schneller auf');
INSERT INTO public.regeln (bereich, name, modul, wert, beschreibung) VALUES ('planet', 'triebwerke_bonus', 'planeten', '0.05', 'R6: 5 % weniger Treibstoff je Stufe');
INSERT INTO public.regeln (bereich, name, modul, wert, beschreibung) VALUES ('planet', 'kapazitaet', 'planeten', '{"groß": {"kacheln": 610, "siedlungen": 3}, "klein": {"kacheln": 331, "siedlungen": 1}, "mittel": {"kacheln": 450, "siedlungen": 2}}', '❓ Höchstzahl an Siedlungen und Kachelvorrat je Kontinent; der Startkontinent steht im Bereich kontinent');
INSERT INTO public.regeln (bereich, name, modul, wert, beschreibung) VALUES ('planet', 'felder', 'planeten', '{"groß": 75, "klein": 35, "mittel": 55}', '❓ ungefähre Zahl der Felder auf der Kontinentkarte je Größe');
INSERT INTO public.regeln (bereich, name, modul, wert, beschreibung) VALUES ('planet', 'zonen_staerken', 'planeten', '{"trocken": ["Öl", "Quarzit"], "arktisch": ["Seltene Erden", "Gas"], "tropisch": ["Wasser", "Kohle"]}', '❓ Stärken der Klimazonen: Reiche Lagen dafür sind dort häufiger');
INSERT INTO public.regeln (bereich, name, modul, wert, beschreibung) VALUES ('planet', 'staerke_anteil', 'planeten', '0.7', '❓ so viele der reichen Lagen gehören zu den Stärken der Zone, der Rest wie zu Hause');
