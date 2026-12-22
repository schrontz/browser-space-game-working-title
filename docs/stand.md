# Projektstand

> Die wichtigste Datei für jede neue Session. Am Ende jeder Session aktualisieren.
> Kurz halten: Stichpunkte, keine Romane. Erledigtes wandert nach einer Weile ins Archiv unten.

**Zuletzt aktualisiert:** 16.12.2026 von Jan

## In Arbeit

Wer arbeitet gerade woran? (Verhindert, dass zwei Claudes dieselben Dateien anfassen.)

| Wer | Was | Branch | Betroffene Dateien |
|-----|-----|--------|--------------------|
| Lutz (Claude) | Testversion für Montag | `claude/project-thread-s4x87l` | `index.html`, `src/`, `supabase/`, `docs/testversion.md` |
| Jan (Claude) | #44 Isometrische Kartenansicht (Prototyp) | `claude/project-thread-k0jpof` | `src/karte.js` (neu), Karten-Teil in `src/spiel.js`, `src/style.css`, `index.html` |
| Jan (Claude) | #49 Welt aus Seed: Fundament fertig (PR offen). Gebäude und Vorkommen an den Ort hängen ist noch nicht begonnen, erst mit Lutz absprechen | `claude/project-thread-m6d3tt` | `supabase/migrations/20261222100000_welt_seed.sql` (Funktionen `_vorkommen_verteilen`, `_gehalt`), `CLAUDE.md` |
| Lutz (Claude) | #39 Konzept Kontinent und Erkundungstrupps (PR #53, Jans Durchsicht offen) | `claude/project-thread-u3mq1a` | `docs/kontinent.md` (neu) |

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
| 22.12.2026 | Weltgestaltung läuft über Seeds statt `random()` (Jan) | Welt ist reproduzierbar, braucht kaum Speicher und lässt sich später um Planeten usw. erweitern. Regeln in `CLAUDE.md` |
| 22.12.2026 | Jeder Spieler hat seinen eigenen Kontinent (Lutz, nach Gespräch mit Jan) | Später soll man andere Kontinente bereisen und sich besuchen können. Details in `docs/kontinent.md` |

## Bekannte Probleme

- [ ]

## Erledigt

- 22.12.2026 Testversion: Welt aus Seed (Tabelle `orte`, Vorkommen und Gehalt aus dem Seed). Migration muss noch in Supabase eingespielt werden
- 21.12.2026 Testversion: Umwelt (Belastung der Siedlung, Bonus bei sauber, Einbußen bei Verschmutzung, Nachbarschaft)
- 21.12.2026 Testversion: Kacheln erkunden (ab Ring 5 unbekannt, Forschung K4, eigene Erkundungsliste)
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
