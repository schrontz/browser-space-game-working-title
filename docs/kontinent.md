# Kontinent, Siedlungen und Erkundungstrupps (Entwurf)

> Stand 22.12.2026. Grundlage: Gespräch von Lutz mit Claude im Thread „Kontinent und Erkundungstrupps planen“.
> Lutz' Vorschlag. Lutz hat mit Jan gesprochen und am 22.12.2026 das Go für den schrittweisen Einbau in die
> Testversion gegeben. Jans Durchsicht dieser Datei steht noch aus.
> Ohne Markierung = von Lutz so gewünscht oder abgenickt. Mit ❓ = Annahme von Claude, noch nicht besprochen.
> Alle Zahlen sind Startwerte für die Testphase.
> Gehört zum Themen-Issue #39 (Welt und Weltraum). Ergänzt `docs/karte.md` und `docs/forschung.md`.

> **Abgleich mit dem Spiel (25.12.2026, von Claude).** Was gebaut ist, beschreibt `docs/testversion.md`.
> - Gebaut: alle 7 Schritte aus dem Einbauplan am Ende.
> - Noch nicht gebaut: die Forschungen Geländefahrzeuge und Sicherheitsausrüstung.
> - Überholt: Der Kontinent hat eine eigene Form mit etwa 75 statt 61 Feldern (`docs/testversion.md`, Punkt 34).

## Kurz gesagt

- Alle Siedlungen auf einem Kontinent teilen sich einen gemeinsamen Vorrat an Kacheln. Jeder entscheidet selbst:
  eine große Hauptsiedlung oder mehrere kleine.
- Den Kontinent erkundet man mit Bodentrupps. Satelliten kommen später und decken den ganzen Planeten auf.
- Kleine Siedlungen lohnen sich durch einen Schwerpunkt, gute Lagen und ausgelagerte Industrie.
- Rohstoffe werden mit Transportern zwischen den Siedlungen verschickt.

## Aufteilung des Kontinents

- **Jeder Spieler hat seinen eigenen Kontinent** (Lutz, 22.12.2026, nach Gespräch mit Jan).
- Höchstens **4 Siedlungen** und zusammen **610 Kacheln** pro Kontinent.
  (Bisher in `karte.md`: 3 Siedlungen und etwa 600 Kacheln. Dieser Vorschlag ersetzt das.)
- Es zählen alle **freigeschalteten Ringe**, auch unbebaute. Ist der Vorrat leer, wächst keine Siedlung mehr.
- Größe einer Siedlung: höchstens 8 Ringe über die Arche (217 Kacheln), mit Forschung 10 Ringe (331 Kacheln).

| Aufteilung | Kacheln | Passt? |
|---|---|---|
| 1 große (10 Ringe) + 3 kleine (je 5 Ringe) | 331 + 3 × 91 = 604 | ja |
| 2 mittlere (je 8) + 1 kleinere (7) | 2 × 217 + 169 = 603 | ja |
| 4 gleiche (je 6) | 4 × 127 = 508 | ja |
| 3 mittlere (je 8) | 3 × 217 = 651 | nein |

## Zwei Ansichten

- **Kontinent:** eine Karte aus etwa 60 großen Sechseck-Feldern. Unerkundete Felder liegen im Nebel. Am Anfang sieht
  man das eigene Feld und die direkten Nachbarn. Von hier schickt man Trupps los.
- **Siedlung:** Ein Klick auf eine Siedlung öffnet ihre Kachelansicht wie bisher. Ein Knopf führt zurück.
- ❓ Mit 4 Ringen um die Startsiedlung hat die Karte genau 61 Felder.

## Ablauf einer Erkundung

1. Man wählt ein Feld im Nebel, das an erkundetes Gebiet grenzt. Vor dem Start sieht man Dauer, Kosten und Risiko.
2. Der Trupp ist im Hintergrund unterwegs, auch wenn das Spiel geschlossen ist.
   Dauer: **1 Stunde pro Feld Entfernung**, hin und zurück zusammen.
3. Ab und zu meldet er sich mit einer Entscheidung, z. B. „Höhle entdeckt. Untersuchen oder weiterziehen?“
   Wer nicht antwortet, bekommt die sichere Variante.
4. Danach ist das Feld aufgedeckt, und es gibt einen kurzen Bericht.

Funde: Plätze für neue Siedlungen, besonders rohstoffreiche Felder, Höhlen. Später Ruinen und NPC-Lager.

### Risiko

| Ergebnis | Wahrscheinlichkeit |
|---|---|
| Alles klappt | der Rest, also etwa 81 bis 83 % |
| Trupp kommt später oder findet weniger | 15 % |
| Unfall, Trupp verloren (z. B. Bodeneinbruch) | 2 % nah bis 4 % weit weg |

- Wer den ganzen Kontinent von der Mitte aus erkundet, verliert im Schnitt etwa 2 Trupps.
- **Höhlen untersuchen:** 8 % Verlustrisiko, dafür 500 bis 1.500 eines Rohstoffs.
  ❓ Die 8 % ersetzen das normale Risiko der Reise.
- **Höhlen selbst erkunden** (Lutz, 27.12.2026): Statt zu würfeln, kann man die Höhle als kleines 2D-Spiel von oben erkunden.
  ❓ Darin liegen 1.000 bis 1.500 eines Rohstoffs, man behält aber nur, was man heil herausbringt. Wer verschüttet wird, verliert
  Trupp und Funde. Wer keine Lust hat, würfelt wie bisher.
- **Höhlen bleiben offen,** bis sie jemand untersucht hat, und sind auf der Kontinentkarte markiert (Lutz, 27.12.2026).
  ❓ Später geht jeder bereite Trupp auf dem Kontinent sofort hinein, ohne neue Reise und Kosten. ❓ Nach einem Einsturz bleibt die Höhle offen.

## Gebäude

Kosten für Stufe 1, danach × 1,5 pro Stufe wie bei allen Gebäuden.

| Gebäude | Kosten | Energie / Arbeiter | Wirkung |
|---|---|---|---|
| **Expeditionszentrum** | 600 Ferrit, 300 Gestein, 200 Quarzit, 50 Stahl | −40 / 4 | 1 Trupp je Stufe, höchstens 5. Bildet Trupps aus und stellt Siedlerkapseln her |
| **Logistikzentrum** | 500 Ferrit, 300 Gestein, 100 Stahl | −30 / 4 | 1 Transporter je Stufe, Ladung 1.000, +32 % je Stufe |

- Das Expeditionszentrum und die Labore gibt es **nur einmal pro Kontinent**.
- **Hauptsiedlung frei wählbar** (Lutz): Es gibt keine feste Hauptsiedlung. Sie ergibt sich daraus, wo man die Labore baut.
- Die Namen gelten für den Anfang und können sich noch ändern.
- Eine **Kaserne** für Kampftruppen kommt später als eigenes Gebäude, wenn es NPC-Gegner gibt.

### Erkundungstrupp

- Ausbildung: 300 Ferrit, 100 Stahl, 20 Minuten.
- Pro Reise: 100 Nahrung und 100 Wasser je Feld Entfernung. Unterwegs fehlen 5 Arbeitskräfte
  (evtl. 10, siehe „Noch offen“).

### Siedlerkapsel

- Wird im Expeditionszentrum hergestellt: 5.000 Ferrit, 3.000 Gestein, 500 Stahl, 4 Stunden.
  Jede weitere kostet das Doppelte.
- Reise: 1 Stunde pro Feld. ❓ Ziel ist nur ein erkundeter Siedlungsplatz.
- Die neue Siedlung startet wie das Spiel am Anfang: eigene kleine Arche, 3 Ringe, Startvorrat.

## Warum sich kleine Siedlungen lohnen

- **Schwerpunkt:** Eine Siedlung mit höchstens 5 Ringen wählt Bergbau, Industrie oder Landwirtschaft und produziert
  dort 20 % mehr. Wächst sie darüber hinaus, fällt der Bonus weg.
- **Schwerpunkt wechseln** ist möglich, soll aber teuer sein und Umstellzeit brauchen, damit man nicht dauernd wechselt
  (Lutz): 5.000 Ferrit, 500 Stahl und 12 Stunden Umstellzeit ohne Bonus.
- **Lage:** Manche Felder haben besonders viel Öl, Gas oder Seltene Erden.
- **Umwelt:** Jede Siedlung hat ihren eigenen Umweltwert. Schmutzige Industrie lässt sich auslagern.
- **Forschung** wirkt in allen Siedlungen (Ausnahme: Landvermessung, siehe unten).

## Transport zwischen Siedlungen

- Jede Siedlung hat ihr eigenes Lager und braucht für den Transport ein Logistikzentrum.
- Fahrzeit: 30 Minuten pro Feld Entfernung.
- Lieferungen schickt man einzeln los oder als **feste Route**, z. B. „alle 4 Stunden 1.000 Stahl zur Hauptsiedlung“.
  Feste Transporte bekommen einen eigenen Menüpunkt.
- Unterwegs bindet ein Transporter **10 Arbeitskräfte** (Lutz) und ❓ 20 Energie.
- Verloren geht nichts, solange es keine Gegner gibt.
- Energie und Bewohner lassen sich nicht verschicken.

## Forschung (Kolonielabor)

Kosten, Dauer und nötige Laborstufe nach den Regeln aus `docs/forschung.md`.

| Forschung | Voraussetzung | Stufe im Baum | Wirkung |
|---|---|---|---|
| Erkundungstrupps (neu) | K4 Erkundung | 2 | Expeditionszentrum |
| K5 Siedlerkapsel (gibt es schon) | K1 Landvermessung, neu auch Erkundungstrupps | 2 | Siedlerkapsel, Logistikzentrum |
| Geländefahrzeuge (neu) | Erkundungstrupps | 3 | Reisen 30 % kürzer |
| Sicherheitsausrüstung (neu) | Erkundungstrupps | 3 | halbes Verlustrisiko |

- **K1 Landvermessung: 2 Stufen statt 10**, und nur in der Siedlung mit dem Kolonielabor (Lutz). In der Testversion bringt jede der 10 Stufen
  einen Ring, zusammen mit der Arche wären das 18 Ringe statt der geplanten 10.
- **Bestehende Spielstände über Stufe 2:** Überzählige Ringe fallen weg, wenn sie unbebaut sind. Bebaute bleiben (Lutz).

## Später

- Andere Kontinente bereisen und andere Spieler dort besuchen (Lutz, 22.12.2026).
- Satelliten (Raumfahrt) decken den ganzen Planeten auf, weitere Kontinente.
- Höhlen als Grundlage für Artefakte und verlorene Zivilisationen.
- Kaserne, Kampftruppen und NPC-Gegner.

## Noch offen

1. Bindet auch ein Erkundungstrupp 10 statt 5 Arbeitskräfte?
2. Was passiert mit den Zusatzringen aus Landvermessung, wenn das Kolonielabor später in einer anderen Siedlung steht?
   ❓ Annahme bis dahin: Bebaute Ringe bleiben, unbebaute fallen weg.

## Vorschlag für den Einbau in kleinen Schritten ❓

Jeder Schritt ist einzeln testbar. Go von Lutz am 22.12.2026, nach Gespräch mit Jan.

| Schritt | Inhalt | Das kann man danach testen |
|---|---|---|
| 1 | Kontinent-Ansicht mit Nebel, berechnet aus dem Seed | zwischen Kontinent und Siedlung wechseln |
| 2 | Expeditionszentrum, Trupps, Reisen mit Bericht und Risiko | den Kontinent aufdecken |
| 3 | Höhlen und Entscheidungen unterwegs | Risiko gegen Funde abwägen |
| 4 | Umbau im Hintergrund: Gebäude, Lager und Aufträge gehören zu einem Ort statt direkt zum Spieler (#49) | alles läuft wie vorher |
| 5 | Siedlerkapsel, zweite Siedlung, gemeinsamer Kachelvorrat, Landvermessung mit 2 Stufen | eine zweite Siedlung gründen |
| 6 | Logistikzentrum, einzelne Lieferungen, feste Routen | Rohstoffe verschicken |
| 7 | Schwerpunkte und rohstoffreiche Lagen | kleine Siedlungen spezialisieren |

- Die Schritte 1 bis 3 kommen ohne zweite Siedlung aus und sind der einfachste Einstieg.
- Schritt 4 ist der größte technische Brocken, weil heute alles an genau einer Siedlung pro Spieler hängt.
- Die Karte folgt den Seed-Regeln in `CLAUDE.md`: Seed bleibt auf dem Server, gespeichert wird nur, was erkundet ist.
