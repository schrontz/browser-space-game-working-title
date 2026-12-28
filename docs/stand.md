# Projektstand

> Die wichtigste Datei für jede neue Session. Am Ende jeder Session aktualisieren.
> Kurz halten: Stichpunkte, keine Romane. Erledigtes wandert nach einer Weile ins Archiv unten.

**Zuletzt aktualisiert:** 28.12.2026 von Lutz' Claude (Handy-Ansicht)

## In Arbeit

Wer arbeitet gerade woran? (Verhindert, dass zwei Claudes dieselben Dateien anfassen.)

| Wer | Was | Branch | Betroffene Dateien |
|-----|-----|--------|--------------------|

## Als Nächstes

Priorisiert, oben = zuerst.

1. Konzept im ersten Call ausfüllen (`docs/konzept.md`)
2. Technik festlegen (Stack, Hosting) und in `CLAUDE.md` eintragen
3. [NAME BRUDER] als Collaborator einladen, GitHub mit seinem Claude verbinden
4. Erstes spielbares Grundgerüst: [ ]

## Entscheidungen

Was wurde beschlossen – und warum? (Damit niemand in drei Wochen fragt „Wieso machen wir das eigentlich so?“)

| Datum | Entscheidung | Warum |
|-------|--------------|-------|
| 16.12.2026 | Repo auf GitHub als gemeinsame Basis | Beide Claudes greifen auf denselben Stand zu |
| 21.12.2026 | Karte isometrisch mit three.js (Prototyp, Klötzchen), drehbar und zoombar | Jan wünscht Ansicht wie Age of Empires; three.js kann frei drehen, 2D-Bibliotheken nicht ohne Aufwand |
| 23.12.2026 | Spiellogik wird in einen Kern und Module umgebaut (#48), abgesichert durch einen Prüfstand (Jan und Lutz) | Bisher kopiert fast jedes Feature Bilanz, Fortschreiben und Stand komplett; das wird unübersichtlich und kann Änderungen still überschreiben |
| 23.12.2026 | Jeder merged seine PRs selbst, sobald GitHub grün meldet, und spielt die Migration direkt danach in Supabase ein (Jan) | Lutz soll alleine arbeiten und sofort ausprobieren können; Abstimmung läuft regelmäßig im Call. Eine Test-Datenbank kommt erst, wenn andere mitspielen |
| 23.12.2026 | Neue Features melden ihre Wirkung über Andockstellen und bekommen eigene Ordner; der Kern wird nur in eigenen, abgesprochenen PRs erweitert (Folge von #48) | So können Jan und Lutz parallel an Features arbeiten, ohne sich zu überschreiben. Regeln in `docs/architektur.md` |
| 23.12.2026 | Jeder Spieler hat einen eigenen Planeten und ein eigenes Startsystem, der Startplanet immer 5 Kontinente (Lutz, laut ihm mit Jan abgestimmt) | Fairer Start; andere Spieler besucht man später auf anderen Planeten |
| 22.12.2026 | Weltgestaltung läuft über Seeds statt `random()` (Jan) | Welt ist reproduzierbar, braucht kaum Speicher und lässt sich später um Planeten usw. erweitern. Regeln in `CLAUDE.md` |
| 28.12.2026 | Texte der Geschichte stehen nur in der Datenbank, im Repo nur Platzhalter (Lutz) | Das Repo ist öffentlich, die Geschichte soll eine Überraschung bleiben |

## Bekannte Probleme

- [ ]

## Erledigt

- 28.12.2026 Testversion: Eigene, vereinfachte Ansicht am Handy (Go von Lutz, mit Jan abgestimmt, `docs/testversion.md` Punkt 55). Am Laptop ändert sich nichts. Nur Browser, keine Migration. Noch nicht auf einem echten Handy geprüft.
- 28.12.2026 Testversion: Technik-Funde machen Forschung billiger, Schritt 4 von 4 der Funde (Go von Lutz, `docs/testversion.md` Punkt 54). Braucht nach dem Merge die Supabase-Migration `technik_funde`.
- 28.12.2026 Testversion: Forschung „Alte Sprache“, Schritt 3 von 4 der Funde (Go von Lutz, `docs/testversion.md` Punkt 53). Braucht nach dem Merge die Supabase-Migration `alte_sprache`.
- 28.12.2026 Testversion: Das Tor in der 2D-Höhle geht auf, Schritt 2 von 4 der Funde (Go von Lutz, `docs/testversion.md` Punkt 52). Nur Browser, keine Migration.
- 28.12.2026 Testversion: Funde aus Höhlen, Schritt 1 von 4 (Go von Lutz, mit Jan besprochen, `docs/funde.md`, `docs/testversion.md` Punkt 51). Migration `funde_aus_hoehlen` ist eingespielt, die echten Texte sind geladen (stehen absichtlich nicht im Repo).
- 27.12.2026 Testversion: Bestätigen direkt am Ringmenü, Fenster „Produktion“, Menü an den Feldern des Kontinents, Reiter „Aufträge“ auf allen Ebenen (Go von Lutz, `docs/testversion.md` Punkt 50). Nur Browser, keine Migration.
- 27.12.2026 Testversion: Höhlen als 2D-Spiel selbst erkunden, offene Höhlen bleiben auf der Kontinentkarte (Go von Lutz, `docs/testversion.md` Punkt 49). Braucht nach dem Merge die Supabase-Migration `20261227161950_hoehlen_selbst_erkunden.sql`.
- 27.12.2026 Nachholen und Laden schneller: Zwischenspeicher für Stromnetz, Umwelt, Boni und Gebäudewerte im Kern (abgesprochen von Jan und Lutz, `docs/testversion.md` Punkt 48, Regeln in `docs/architektur.md` „Zwischenspeicher der Bilanz“). Braucht die Supabase-Migration `bilanz_zwischenspeicher`. Der Prüfstand meldet veraltete Werte.
- 27.12.2026 Zeitrechnung im Kern repariert (abgesprochen von Jan und Lutz, `docs/testversion.md` Punkt 47, `docs/architektur.md` „So läuft die Zeit“): Laden nach langer Abwesenheit mit Routen, Lieferungen zwischen Siedlungen offline, gleichzeitige Anfragen. Braucht die Supabase-Migration `spielstand_nachholen`. Der Prüfstand testet diese Fälle jetzt mit.
- 25.12.2026 Testversion: Ringmenü nachgebessert, Menü auf leeren Wegen und nach dem Bau einer Strecke (Rückmeldung von Jan, `docs/testversion.md` Punkt 46). Nur Browser, keine Migration.
- 25.12.2026 Testversion: Ringmenü auf der Karte statt Bauliste in der Seitenleiste (Idee von Jan, von Lutz freigegeben, `docs/testversion.md` Punkt 46). Nur Browser, keine Migration. Den Planeten gibt es im Mockup als Beispiel, im Spiel noch nicht.
- 25.12.2026 Alte Konzepte und Notizen aus den PRs 32, 33, 41, 42, 47, 50, 53 und 58 gesammelt nach `docs/` geholt. Oben in jeder Konzeptdatei steht, was gebaut ist und was abweicht. Bitte im Call klären: Energiemangel (`docs/rohstoffe.md`), Plastik-Rezept (`docs/rohstoffe.md`), Verschmutzung ansammeln (`docs/umwelt.md`). Die Backlog-Regeln (PR 40) warten noch auf Jan.
- 24.12.2026 Testversion: Sonnensystem ansehen, mit eigener Sonne, Planeten und Umlaufzeiten aus dem Seed (Go von Lutz, `docs/sonnensystem.md`, `docs/testversion.md` Punkt 45). Wird erst mit der Supabase-Migration `20261224222542_sonnensystem.sql` sichtbar. Raumfahrt ist nicht enthalten, die besprechen Lutz und Jan noch.
- 24.12.2026 Testversion: Grafik schneller gemacht (Wechsel zwischen Siedlung, Kontinent und Planet, Neuzeichnen) und Ersatzbild gegen die dunkle Planetenkugel (Rückmeldung von Lutz). Nur Browser, keine Migration.
- 24.12.2026 Testversion: Grafik wählbar, „Detailliert“ oder „Einfach“, im Menü ⋯ (Wunsch von Lutz, `docs/testversion.md` Punkt 44). Nur Browser, keine Migration.
- 24.12.2026 Testversion: Vorkommen am Boden sichtbar, in der Siedlung und auf dem Kontinent (Wunsch von Lutz, `docs/testversion.md` Punkt 43). Nur Browser, keine Migration.
- 24.12.2026 Testversion: Bodentexturen für Kacheln, Kontinent und Planet, unerkundete Felder im Schatten (Go von Lutz, nach Jans Entwurf, `docs/testversion.md` Punkt 42). Nur Browser, keine Migration.
- 24.12.2026 Testversion: Wege und Trassen futuristisch gestaltet, je nach Klimazone und Planetenbedingungen anders (Wunsch von Lutz, `docs/testversion.md` Punkt 41). Nur Browser, keine Migration.
- 24.12.2026 Testversion: Oben in der Leiste stehen nur noch Rohstoffe, die man besitzt, produziert oder verbraucht (Wunsch von Lutz, `docs/testversion.md` Punkt 40). Nur Browser, keine Migration; eine Zeile in `src/kern/kopf.js` geändert.
- 24.12.2026 Testversion: Forschung, Umwelt, Kontinent, Planet und Transporte erscheinen erst, wenn sie freigeschaltet sind, mit Hinweis „Neu: …“ (Wunsch von Lutz, `docs/testversion.md` Punkt 40). Nur Browser, keine Migration.
- 24.12.2026 Testversion: Auftragsliste der Siedlung zeigt auch Expeditionen: Trupps (Ausbildung, Reise, Landefähre) und Siedlerkapseln (Bau, Flug), bei einer Höhle mit Knopf zur Entscheidung. Der bisherige Abschnitt „Erkundung“ heißt jetzt „Kacheln“ (Wunsch von Lutz). Nur Browser, keine Migration.
- 24.12.2026 Testversion: Bedienung. Seitenleiste (Bauliste) und Forschungsbaum scrollen für sich, die Rohstoffe bleiben oben immer sichtbar; am Handy sind sie ein Streifen zum Wischen (Wunsch von Lutz). Nur Browser, keine Migration.
- 23.12.2026 Testversion: Planet Schritte 3 bis 5, Startrampe, Satellit, Landefähre, Siedlungen auf neuen Kontinenten, Siedlungsliste (`docs/planet.md`). Wird erst zusammen mit der Supabase-Migration live. Lutz testet alles zusammen.
- 23.12.2026 Testversion: Planet Schritt 2, Raumfahrtlabor mit sechs Forschungen, Raffinerie und Treibstoff (`docs/planet.md`). Ist live.
- 23.12.2026 Testversion: Planet Schritt 1, drehbarer Globus mit Steckbrief und 5 Kontinenten aus dem Seed (`docs/planet.md`). Ist live.
- 23.12.2026 Entwurf Planeten-Steckbrief (`docs/planeten-steckbrief.md`): gemeinsame Beschreibung aller Planeten als Schnittstelle zwischen Planeten-Ebene und Sonnensystem. Noch nicht entschieden, Fragen an Jan und Lutz stehen am Ende der Datei.
- 23.12.2026 Umbau #48 fertig: Prüfstand, Modul-Ordner `supabase/module/`, Tabelle `regeln`, Kern mit Andockstellen, Werkzeug `werkzeuge/migration_erzeugen.py`, Browser in `src/kern/` und `src/module/`, Doku `docs/architektur.md` (PRs 60–70, Datenbank in Supabase eingespielt)
- 22.12.2026 Testversion: Stromtrassen und Wege (Strom nötig, Wege als Bonus, auch über Lager, Umspannwerk). Wird erst zusammen mit der Supabase-Migration live.
- 22.12.2026 Testversion: Kontinent isometrisch mit eigener Form aus dem Seed, Forschungsbaum kompakter (Rückmeldung von Lutz nach dem ersten Test)
- 22.12.2026 Testversion: Kontinent Schritt 4 bis 7 (Siedlung als eigener Ort, Siedlerkapsel und bis zu 4 Siedlungen, Transporte und feste Routen, Schwerpunkte und reiche Lagen). Wird erst zusammen mit den Supabase-Migrationen live.
- 22.12.2026 Testversion: Kontinent Schritt 1 und 2 (Kontinent-Ansicht mit Nebel aus dem Seed; Expeditionszentrum, Erkundungstrupps, Reisen mit Risiko und Bericht) und Schritt 3 (Höhlen)
- 22.12.2026 Testversion: Welt aus Seed (Tabelle `orte`, Vorkommen und Gehalt aus dem Seed)
- 21.12.2026 Testversion: Umwelt (Belastung der Siedlung, Bonus bei sauber, Einbußen bei Verschmutzung, Nachbarschaft)
- 21.12.2026 Testversion: Kacheln erkunden (ab Ring 5 unbekannt, Forschung K4, eigene Erkundungsliste)
- 22.12.2026 Testversion: Forschungsbaum als Netz, Zahlen gerundet, Aufträge aufklappbar
- 22.12.2026 Testversion: Forschung/Erkundung brauchen Arbeiter und Energie, Gebäude drosseln, Erkundungskosten je Ring
- 21.12.2026 Testversion: Laborstufe als Voraussetzung für Forschungen
- 21.12.2026 Testversion: Forschung (4 Labore, Forschungsbaum, Punkte, Warteliste) nach `docs/forschung.md`
- 21.12.2026 Testversion: Bauliste nach Kategorien (Rohstoffe: Grund, Verarbeitet, Energie; Infrastruktur: Wohnen und Versorgung, Lager)
- 21.12.2026 Testversion: Rohstoffgehalt jeder Kachel (kaum/wenig/normal/reich), Anzeige auf der Karte
- 21.12.2026 Testversion: Nahrung/Wasser für Bewohner, Gebäude umziehen, Stufe 2 (Öl, Seltene Erden, Plastik, Silizium, Solar, Geothermie)
- 21.12.2026 Testversion: Grundindustrie (Stahl, Beton, Glas, Gas, Gastank), Stahl als Baukosten ab Stufe 4
- 21.12.2026 Testversion: Hinweis am Mauszeiger, was zum Bauen fehlt; Bauaufträge-Box über der Karte; Energie, Bewohner und Lager oben in der Leiste
- 21.12.2026 Testversion gebaut (PR offen): Arche, Stufe-0-Gebäude, Kachelfeld, Zeitbeschleuniger, Spielstand in Supabase. Anleitung und Annahmen: `docs/testversion.md`

- 16.12.2026 Repo-Grundstruktur angelegt (CLAUDE.md, konzept.md, stand.md)

---

## Archiv

Ältere erledigte Punkte, damit die Liste oben übersichtlich bleibt.
