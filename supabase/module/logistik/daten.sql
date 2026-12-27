-- Modul logistik: Grunddaten.
-- Aktueller Stand. Bei Änderungen diese Datei anpassen UND eine Migration anlegen;
-- die Prüfung module_pruefen.sh stellt sicher, dass beides dasselbe ergibt.

-- Spielwerte (Tabelle regeln)
INSERT INTO public.regeln (bereich, name, modul, wert, beschreibung) VALUES ('kontinent', 'transport_ladung', 'logistik', '1000', 'Transporte Stufe 1, +32 % je Stufe');
INSERT INTO public.regeln (bereich, name, modul, wert, beschreibung) VALUES ('kontinent', 'transport_fahrt_feld', 'logistik', '1800', '30 Minuten pro Feld');
INSERT INTO public.regeln (bereich, name, modul, wert, beschreibung) VALUES ('kontinent', 'transport_arbeiter', 'logistik', '10', 'unterwegs gebunden (Lutz)');
INSERT INTO public.regeln (bereich, name, modul, wert, beschreibung) VALUES ('kontinent', 'transport_energie', 'logistik', '20', '❓ unterwegs gebunden');
INSERT INTO public.regeln (bereich, name, modul, wert, beschreibung) VALUES ('kontinent', 'routen_max', 'logistik', '20', 'feste Routen je Siedlung (Schutz vor Überlast, keine Spielregel)');
