# Konzept: Browser Space Game (Arbeitstitel)

> Hier steht, WAS wir bauen. Änderungen am Konzept nur nach Absprache zwischen Jan und Lutz.
> Offene Fragen gehören nach unten in „Noch offen“ – nicht raten.

## Die Idee in einem Satz

[Beispiel: „Ein Rundenstrategiespiel, in dem man als Hausmeister ein Hochhaus gegen Chaos verteidigt.“]

## Spielgefühl

Was soll man beim Spielen fühlen? (z. B. Zeitdruck, Tüftelei, Entspannung, Schadenfreude)

- [ ]

## Vorbilder

Welche Spiele gehen in eine ähnliche Richtung – und was nehmen wir davon mit, was nicht?

| Spiel | Was wir übernehmen | Was wir anders machen |
|-------|--------------------|-----------------------|
| [ ]   | [ ]                | [ ]                   |

## Kern-Spielschleife

Was macht man immer wieder? (Das Herzstück – wenn das keinen Spaß macht, hilft nichts anderes.)

1. [ ]
2. [ ]
3. [ ]

## Mechaniken

### [Mechanik 1]
- Was passiert:
- Wie steuert man es:
- Warum macht es Spaß:

### [Mechanik 2]
- Was passiert:
- Wie steuert man es:
- Warum macht es Spaß:

## Look & Sound

- **Grafikstil:** [z. B. Pixel-Art, minimalistisch, Retro-Terminal]
- **Farben / Stimmung:** [ ]
- **Sound:** [ja/nein, welche Art]

## Technik-Vorschlag: Multiplayer (noch nicht entschieden)

> **Vorschlag von Jan + Claude, 16.12.2026 – im nächsten Call mit Lutz besprechen.** Gehört zu Issue #3 „Technik festlegen“. Erst nach der Absprache in `CLAUDE.md` unter „Technik“ übernehmen.

**Feststeht:** Das Spiel wird Multiplayer. Der Ablauf läuft über **Wartezeiten** (z. B. Gebäude bauen, Produktion), nicht in Echtzeit. Echtzeit-Elemente für PvP vielleicht irgendwann später.

**Vorgeschlagener Aufbau:**

| Teil | Womit | Was es macht |
|------|-------|--------------|
| Frontend | HTML + JavaScript, gehostet auf **GitHub Pages** | Das, was man im Browser sieht und anklickt |
| Logins | **Supabase** Auth | Konto anlegen, einloggen |
| Spielstand | **Supabase** Datenbank (Postgres) | Planeten, Gebäude, Ressourcen aller Spieler |
| Spiellogik | **Supabase** (Datenbank-Funktionen / Edge Functions) | Prüft und berechnet, was passiert |
| Später: Echtzeit | **Supabase** Realtime | Live-Updates, z. B. für einfaches PvP |

**Grundregeln dahinter:**

- **Der Server entscheidet, nicht der Browser.** Der Browser schickt nur Wünsche („baue Mine“), der Server prüft, ob das geht. Sonst kann jeder schummeln.
- **Wartezeiten als Zeitstempel.** Gespeichert wird „Mine fertig um 14:32“. Wer das Spiel öffnet, bekommt den Stand anhand der Uhrzeit ausgerechnet. Dafür muss kein Server dauerhaft laufen.
- **Klein anfangen.** Erst wenn Supabase Realtime für PvP nicht mehr reicht, kommt ein eigener Spielserver dazu.

**Warum so:** GitHub Pages und Supabase haben kostenlose Einstiegsstufen, wir müssen keinen eigenen Server betreiben, und Claude kennt beides gut.

## Umfang Version 1 (MVP)

Was MUSS drin sein, damit man es zum ersten Mal spielen kann? Alles andere kommt später.

- [ ]
- [ ]

## Später vielleicht

Ideen, die gut sind, aber nicht in Version 1 gehören:

- [ ]

## Noch offen

Fragen, die wir im nächsten Call klären müssen:

- Technik-Vorschlag oben (Multiplayer mit GitHub Pages + Supabase) annehmen? → Issue #3
- [ ]
