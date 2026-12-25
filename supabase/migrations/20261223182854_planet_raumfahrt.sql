-- Planeten-Ebene, Schritt 2 (docs/planet.md): Raumfahrtlabor mit den Forschungen R1 bis R6, Raffinerie und der neue
-- Rohstoff Treibstoff (lagert im Gastank). Nur Daten, keine Funktion ändert sich. Bestehende Spielstände bleiben, wie
-- sie sind: Ein fehlender Eintrag „Treibstoff“ im Vorrat zählt als 0.
-- Erzeugt mit werkzeuge/migration_erzeugen.py aus den Modul-Dateien.

insert into public.regeln (bereich, name, modul, wert, beschreibung) values
  ('spiel', 'rohstoffe', 'kern', '["Ferrit", "Gestein", "Quarzit", "Wasser", "Kohle", "Nahrung", "Stahl", "Beton", "Glas", "Gas", "Öl", "Seltene Erden", "Plastik", "Silizium", "Treibstoff"]', null)
  on conflict (bereich, name) do update
  set modul = excluded.modul, wert = excluded.wert, beschreibung = excluded.beschreibung;

insert into public.regeln (bereich, name, modul, wert, beschreibung) values
  ('spiel', 'startvorrat', 'kern', '{"Gas": 0, "Öl": 0, "Glas": 0, "Beton": 0, "Kohle": 0, "Stahl": 0, "Ferrit": 4400, "Wasser": 200, "Gestein": 2600, "Nahrung": 200, "Plastik": 0, "Quarzit": 1000, "Silizium": 0, "Treibstoff": 0, "Seltene Erden": 0}', null)
  on conflict (bereich, name) do update
  set modul = excluded.modul, wert = excluded.wert, beschreibung = excluded.beschreibung;

insert into public.regeln (bereich, name, modul, wert, beschreibung) values
  ('spiel', 'tank_rohstoffe', 'kern', '["Gas", "Öl", "Treibstoff"]', 'lagern im Tank statt im Lager')
  on conflict (bereich, name) do update
  set modul = excluded.modul, wert = excluded.wert, beschreibung = excluded.beschreibung;

-- Neue Gebäude zuerst, weil die Forschungen auf ihr Labor verweisen
insert into public.gebaeude_typen (id, name, reihenfolge, baubar, kosten, erzeugt, verbraucht, energie, arbeiter, bewohner, lagerplatz, hoechststufe, kosten_ab_stufe, gasplatz, freischaltung, braucht_vorkommen, zusatzkosten, zusatz_ab_stufe, forschung, einmalig, umwelt) values
  ('raumfahrtlabor', 'Raumfahrtlabor', 30, true, '{"Ferrit": 400, "Gestein": 100, "Quarzit": 200}', '{}', '{}', -30, 4, 0, 0, 20, 1, 0, '{"typ": "arche", "stufe": 5}', NULL, NULL, 4, NULL, true, 0)
  on conflict (id) do nothing;
insert into public.gebaeude_typen (id, name, reihenfolge, baubar, kosten, erzeugt, verbraucht, energie, arbeiter, bewohner, lagerplatz, hoechststufe, kosten_ab_stufe, gasplatz, freischaltung, braucht_vorkommen, zusatzkosten, zusatz_ab_stufe, forschung, einmalig, umwelt) values
  ('raffinerie', 'Raffinerie', 31, true, '{"Stahl": 100, "Ferrit": 500, "Gestein": 300}', '{"Treibstoff": 50}', '{"Gas": 100}', -60, 6, 0, 0, 20, 1, 0, NULL, NULL, NULL, 4, 'R1', false, 5)
  on conflict (id) do nothing;

insert into public.forschung_typen (id, name, labor, reihenfolge, baumstufe, hoechststufe, voraussetzungen, beschreibung, wirkung_aktiv) values
  ('R1', 'Treibstofftechnik', 'raumfahrtlabor', 1, 1, 1, '{W7}', 'Schaltet die Raffinerie frei: macht aus Gas Treibstoff', true)
  on conflict (id) do nothing;
insert into public.forschung_typen (id, name, labor, reihenfolge, baumstufe, hoechststufe, voraussetzungen, beschreibung, wirkung_aktiv) values
  ('R2', 'Raketentechnik', 'raumfahrtlabor', 2, 2, 1, '{R1,W2}', 'Schaltet die Startrampe frei', false)
  on conflict (id) do nothing;
insert into public.forschung_typen (id, name, labor, reihenfolge, baumstufe, hoechststufe, voraussetzungen, beschreibung, wirkung_aktiv) values
  ('R3', 'Satellitentechnik', 'raumfahrtlabor', 3, 2, 1, '{R2,W5}', 'Schaltet den Satelliten frei, der den Planeten aufdeckt', false)
  on conflict (id) do nothing;
insert into public.forschung_typen (id, name, labor, reihenfolge, baumstufe, hoechststufe, voraussetzungen, beschreibung, wirkung_aktiv) values
  ('R4', 'Landefähre', 'raumfahrtlabor', 4, 3, 1, '{R3,K5}', 'Bringt Trupps und Siedlerkapseln auf neue Kontinente', false)
  on conflict (id) do nothing;
insert into public.forschung_typen (id, name, labor, reihenfolge, baumstufe, hoechststufe, voraussetzungen, beschreibung, wirkung_aktiv) values
  ('R5', 'Fernerkundung', 'raumfahrtlabor', 6, NULL, 10, '{R3}', 'Der Satellit deckt den Planeten 10 % schneller auf je Stufe', false)
  on conflict (id) do nothing;
insert into public.forschung_typen (id, name, labor, reihenfolge, baumstufe, hoechststufe, voraussetzungen, beschreibung, wirkung_aktiv) values
  ('R6', 'Triebwerke', 'raumfahrtlabor', 5, NULL, 10, '{R2}', '5 % weniger Treibstoff je Stufe', false)
  on conflict (id) do nothing;
