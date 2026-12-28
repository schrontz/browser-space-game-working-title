-- Modul lore: Grunddaten.
-- Aktueller Stand. Bei Änderungen diese Datei anpassen UND eine Migration anlegen;
-- die Prüfung module_pruefen.sh stellt sicher, dass beides dasselbe ergibt.

-- Schnipsel: nur Platzhalter. Die echten Texte stehen nicht im Repo (siehe tabellen.sql und docs/funde.md).
INSERT INTO public.lore_schnipsel (stufe, nummer, titel, quelle, text)
  SELECT s.stufe, n, CASE WHEN s.stufe = 4 THEN 'Fund{2} ' ELSE 'Fund ' END || s.stufe || '-' || lpad(n::text, 2, '0'),
    CASE WHEN s.stufe = 4 THEN 'Unbekannte{3} Quelle{1}' END,
    CASE WHEN s.stufe = 4 THEN 'Hier steht{1} ein Platzhalter{2}, der echte{4} Text{3} liegt nur in der Datenbank{5}.'
      ELSE 'Platzhalter für den Text ' || s.stufe || '-' || lpad(n::text, 2, '0') || '.' END
  FROM (VALUES (1, 40), (2, 24), (3, 12), (4, 6)) s(stufe, anzahl), generate_series(1, s.anzahl) n;

-- Spielwerte (Tabelle regeln)
INSERT INTO public.regeln (bereich, name, modul, wert, beschreibung) VALUES ('lore', 'stufen', 'lore', '[{"name": "Spuren", "chance": 50, "wissen": 0.5}, {"name": "Alltag", "chance": 28, "wissen": 1}, {"name": "Technik", "chance": 15, "wissen": 1.5}, {"name": "Stimmen", "chance": 7, "wissen": 3}]', 'Stufen der Funde aus Höhlen, von 1 bis 4: Chance in Prozent und wie viel Prozent Wissen jeder Fund bringt. Alle Funde zusammen ergeben 80 %, den Rest liefert später das Archiv');
