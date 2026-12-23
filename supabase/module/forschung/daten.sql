-- Modul forschung: Grunddaten.
-- Aktueller Stand. Bei Änderungen diese Datei anpassen UND eine Migration anlegen;
-- die Prüfung module_pruefen.sh stellt sicher, dass beides dasselbe ergibt.

INSERT INTO public.forschung_typen (id, name, labor, reihenfolge, baumstufe, hoechststufe, voraussetzungen, beschreibung, wirkung_aktiv) VALUES ('W1', 'Effizienter Bergbau', 'wirtschaftslabor', 1, NULL, 10, '{}', '+5 % Förderung der Grundrohstoffe je Stufe', true);
INSERT INTO public.forschung_typen (id, name, labor, reihenfolge, baumstufe, hoechststufe, voraussetzungen, beschreibung, wirkung_aktiv) VALUES ('W2', 'Metallurgie', 'wirtschaftslabor', 2, 1, 1, '{}', 'Schaltet das Stahlwerk frei', true);
INSERT INTO public.forschung_typen (id, name, labor, reihenfolge, baumstufe, hoechststufe, voraussetzungen, beschreibung, wirkung_aktiv) VALUES ('W3', 'Baustoffe', 'wirtschaftslabor', 3, 1, 1, '{}', 'Schaltet Betonmischwerk und Glashütte frei', true);
INSERT INTO public.forschung_typen (id, name, labor, reihenfolge, baumstufe, hoechststufe, voraussetzungen, beschreibung, wirkung_aktiv) VALUES ('W7', 'Gastechnik', 'wirtschaftslabor', 4, 1, 1, '{}', 'Schaltet Gasförderung, Gastank und Gaskraftwerk frei', true);
INSERT INTO public.forschung_typen (id, name, labor, reihenfolge, baumstufe, hoechststufe, voraussetzungen, beschreibung, wirkung_aktiv) VALUES ('W4', 'Tiefbohrung', 'wirtschaftslabor', 5, 2, 1, '{W2}', 'Schaltet Ölbohrturm und Seltene-Erden-Mine frei', true);
INSERT INTO public.forschung_typen (id, name, labor, reihenfolge, baumstufe, hoechststufe, voraussetzungen, beschreibung, wirkung_aktiv) VALUES ('W5', 'Chemie', 'wirtschaftslabor', 6, 2, 1, '{W4}', 'Schaltet Kunststoffwerk und Siliziumschmelze frei', true);
INSERT INTO public.forschung_typen (id, name, labor, reihenfolge, baumstufe, hoechststufe, voraussetzungen, beschreibung, wirkung_aktiv) VALUES ('W6', 'Legierungen', 'wirtschaftslabor', 7, 3, 1, '{W5}', 'Legierungsschmiede', false);
INSERT INTO public.forschung_typen (id, name, labor, reihenfolge, baumstufe, hoechststufe, voraussetzungen, beschreibung, wirkung_aktiv) VALUES ('E2', 'Netzeffizienz', 'energielabor', 1, NULL, 10, '{}', '−5 % Energieverbrauch je Stufe', true);
INSERT INTO public.forschung_typen (id, name, labor, reihenfolge, baumstufe, hoechststufe, voraussetzungen, beschreibung, wirkung_aktiv) VALUES ('E3', 'Photovoltaik', 'energielabor', 2, 3, 1, '{W5}', 'Schaltet die Solaranlage frei', true);
INSERT INTO public.forschung_typen (id, name, labor, reihenfolge, baumstufe, hoechststufe, voraussetzungen, beschreibung, wirkung_aktiv) VALUES ('E4', 'Erdwärme', 'energielabor', 3, 2, 1, '{W7}', 'Schaltet das Geothermiekraftwerk frei', true);
INSERT INTO public.forschung_typen (id, name, labor, reihenfolge, baumstufe, hoechststufe, voraussetzungen, beschreibung, wirkung_aktiv) VALUES ('E5', 'Plasmatechnik', 'energielabor', 4, 3, 1, '{E3}', 'Plasmawandler', false);
INSERT INTO public.forschung_typen (id, name, labor, reihenfolge, baumstufe, hoechststufe, voraussetzungen, beschreibung, wirkung_aktiv) VALUES ('E6', 'Fusion', 'energielabor', 5, 4, 1, '{E5}', 'Deuteriumförderung und Fusionskraftwerk', false);
INSERT INTO public.forschung_typen (id, name, labor, reihenfolge, baumstufe, hoechststufe, voraussetzungen, beschreibung, wirkung_aktiv) VALUES ('U2', 'Wasseraufbereitung', 'umweltlabor', 2, 1, 1, '{}', 'Aufbereitungsanlage', false);
INSERT INTO public.forschung_typen (id, name, labor, reihenfolge, baumstufe, hoechststufe, voraussetzungen, beschreibung, wirkung_aktiv) VALUES ('U3', 'Filtertechnik', 'umweltlabor', 3, 2, 1, '{U2}', 'Filter für Kraftwerke und Industrie', false);
INSERT INTO public.forschung_typen (id, name, labor, reihenfolge, baumstufe, hoechststufe, voraussetzungen, beschreibung, wirkung_aktiv) VALUES ('U4', 'Renaturierung', 'umweltlabor', 4, 3, 1, '{U3}', 'Verschmutzte Kacheln heilen langsam', false);
INSERT INTO public.forschung_typen (id, name, labor, reihenfolge, baumstufe, hoechststufe, voraussetzungen, beschreibung, wirkung_aktiv) VALUES ('U5', 'Kreislaufwirtschaft', 'umweltlabor', 5, 3, 1, '{U4,W5}', 'Weniger Rohstoffverbrauch der Industrie', false);
INSERT INTO public.forschung_typen (id, name, labor, reihenfolge, baumstufe, hoechststufe, voraussetzungen, beschreibung, wirkung_aktiv) VALUES ('K2', 'Wohnkomfort', 'kolonielabor', 2, NULL, 10, '{}', '+5 % Bewohner pro Wohngebäude je Stufe', true);
INSERT INTO public.forschung_typen (id, name, labor, reihenfolge, baumstufe, hoechststufe, voraussetzungen, beschreibung, wirkung_aktiv) VALUES ('K3', 'Agrartechnik', 'kolonielabor', 3, NULL, 10, '{}', 'Treibhaus: +5 % Nahrung und −5 % Wasserverbrauch je Stufe', true);
INSERT INTO public.forschung_typen (id, name, labor, reihenfolge, baumstufe, hoechststufe, voraussetzungen, beschreibung, wirkung_aktiv) VALUES ('K6', 'Atemluft', 'kolonielabor', 6, 3, 1, '{K5,U2}', 'Sauerstoffanlage', false);
INSERT INTO public.forschung_typen (id, name, labor, reihenfolge, baumstufe, hoechststufe, voraussetzungen, beschreibung, wirkung_aktiv) VALUES ('U1', 'Nachhaltigkeit', 'umweltlabor', 1, NULL, 10, '{}', '−5 % Umweltbelastung je Stufe', true);
INSERT INTO public.forschung_typen (id, name, labor, reihenfolge, baumstufe, hoechststufe, voraussetzungen, beschreibung, wirkung_aktiv) VALUES ('K4', 'Erkundung', 'kolonielabor', 4, NULL, 10, '{}', 'Kacheln erkunden: je Stufe +1 Erkundung gleichzeitig und 10 % schneller', true);
INSERT INTO public.forschung_typen (id, name, labor, reihenfolge, baumstufe, hoechststufe, voraussetzungen, beschreibung, wirkung_aktiv) VALUES ('K7', 'Erkundungstrupps', 'kolonielabor', 7, 2, 1, '{K4}', 'Schaltet das Expeditionszentrum frei', true);
INSERT INTO public.forschung_typen (id, name, labor, reihenfolge, baumstufe, hoechststufe, voraussetzungen, beschreibung, wirkung_aktiv) VALUES ('K1', 'Landvermessung', 'kolonielabor', 1, NULL, 2, '{}', '+1 Kachelring je Stufe, zusätzlich zur Arche', true);
INSERT INTO public.forschung_typen (id, name, labor, reihenfolge, baumstufe, hoechststufe, voraussetzungen, beschreibung, wirkung_aktiv) VALUES ('K5', 'Siedlerkapsel', 'kolonielabor', 5, 2, 1, '{K1,K7}', 'Zweite Siedlung auf dem Kontinent', false);
INSERT INTO public.forschung_typen (id, name, labor, reihenfolge, baumstufe, hoechststufe, voraussetzungen, beschreibung, wirkung_aktiv) VALUES ('E7', 'Hochspannung', 'energielabor', 6, 2, 1, '{W2}', 'Stromtrassen reichen 2 Felder weit (Ausbau je Kachel)', true);
INSERT INTO public.forschung_typen (id, name, labor, reihenfolge, baumstufe, hoechststufe, voraussetzungen, beschreibung, wirkung_aktiv) VALUES ('W8', 'Straßenbau', 'wirtschaftslabor', 8, 2, 1, '{W3}', 'Wege zu Straßen ausbauen: +15 % statt +10 %', true);
INSERT INTO public.forschung_typen (id, name, labor, reihenfolge, baumstufe, hoechststufe, voraussetzungen, beschreibung, wirkung_aktiv) VALUES ('W9', 'Magnetbahn', 'wirtschaftslabor', 9, 3, 1, '{W8,W4}', 'Straßen zu Magnetbahnen ausbauen: +20 %', true);


--
-- PostgreSQL database dump complete
--
