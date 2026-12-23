# Der gesamte Planet (Entwurf)

> Stand 23.12.2026. Grundlage: Gespräch von Lutz mit Claude im Thread „Gesamten Planeten planen“.
> Lutz' Vorschlag, mit Jan abzustimmen. **Noch nichts ist gebaut**, gebaut wird erst nach Lutz' ausdrücklichem Go.
> Ohne Markierung = von Lutz so gewünscht oder angenommen. Mit ❓ = Annahme von Claude, noch nicht besprochen.
> Alle Zahlen sind Startwerte von Claude für die Testphase.
> Gehört zu #39 (Welt und Weltraum) und #49 (Welt per Seed). Baut auf Jans Planeten-Steckbrief
> (`docs/planeten-steckbrief.md`, PR #73) und auf `docs/kontinent.md` (PR #53) auf.

## Kurz gesagt

- Der Startplanet gehört einem Spieler allein. Vorerst gilt das später auch für das Sonnensystem, in dem man startet.
- Man sieht ihn als drehbaren Globus. Am Anfang ist nur der eigene Kontinent sichtbar.
- Ein Satellit deckt den Planeten nach und nach auf. Danach bringt eine Landefähre Trupps auf neue Kontinente.
- Der Spieler hat ein Gesamtkontingent an Siedlungen und verteilt es selbst auf die Kontinente.

## Ansicht: der Globus

- Neben „Siedlung“ und „Kontinent“ gibt es eine dritte Ansicht „Planet“.
- Der Globus lässt sich um zwei Achsen drehen: links/rechts und oben/unten. ❓ Dazu Zoom.
- Unentdeckte Teile liegen ❓ unter Wolken.
- Ein Klick auf einen sichtbaren Kontinent öffnet die Kontinent-Karte, die es schon gibt.

### Zonen

Der Startplanet ist erdähnlich. Kontinente können in vier Zonen liegen: **tropisch, trocken, gemäßigt, arktisch**.

- Der Startkontinent liegt immer in der gemäßigten Zone.
- Die Zonen bestimmen vorerst nur das Aussehen. Spielwirkung kommt später, wenn extreme Temperaturen, Druck usw.
  es nötig machen (siehe Umweltprobleme im Steckbrief).

## Siedlungen: Kontingent und Kapazität

Zwei Grenzen gelten gleichzeitig:

1. **Gesamtkontingent des Planeten:** 4 Siedlungen, dazu 1 für jeden weiteren Kontinent. Bei 5 Kontinenten sind das 8.
2. **Höchstzahl je Kontinent**, abhängig von seiner Größe.

Wie man das Kontingent verteilt, entscheidet allein der Spieler.

| Kontinent ❓ | Höchstens Siedlungen | Kachelvorrat |
|---|---|---|
| Startkontinent | 4 (wie heute) | 610 (wie heute) |
| groß | 3 | 610 |
| mittel | 2 | 450 |
| klein | 1 | 331 (eine Siedlung mit 10 Ringen) |

**Beispiel mit 8 Siedlungen:** 4 zu Hause, 3 auf einem großen und 1 auf einem kleinen Kontinent. Oder 2 zu Hause und
6 auf den anderen.

- ❓ Der zusätzliche Platz für einen Kontinent zählt, sobald der Satellit ihn entdeckt hat.
- ❓ Damit 8 Siedlungen übersichtlich bleiben, gibt es eine Siedlungsliste zum schnellen Wechseln.

## Ablauf der Erkundung

| Schritt | Kosten | Dauer |
|---|---|---|
| 1. Satellit bauen und starten | 500 Stahl, 300 Silizium, 200 Plastik, 500 Treibstoff | 4 Stunden Bauzeit |
| 2. Satellit deckt den Planeten Streifen für Streifen auf | – | 48 Stunden für den ganzen Planeten |
| 3. Landefähre bringt einen Trupp auf einen sichtbaren Kontinent | 1.000 Stahl, 300 Silizium, 300 Plastik, 1.000 Treibstoff | 2 Stunden Flug |
| 4. Trupp erkundet vom Landeplatz aus Feld für Feld | wie heute | wie heute |

- Die Kontinente tauchen nacheinander auf. Man kann landen, sobald einer sichtbar ist, und muss nicht 48 Stunden warten.
- ❓ Ein Satellit genügt für den ganzen Planeten und bleibt danach in der Umlaufbahn.
- ❓ Der Trupp kommt aus dem Expeditionszentrum und bleibt auf dem neuen Kontinent.
- ❓ Für eine neue Siedlung bringt eine weitere Fähre eine Siedlerkapsel an einen erkundeten Platz.

## Gebäude

| Gebäude | Aufgabe | Kosten Stufe 1 ❓ | Energie / Arbeiter ❓ |
|---|---|---|---|
| **Raumfahrtlabor** (ab Arche Stufe 5) | erforscht den Zweig unten | wie die anderen Labore: 400 Ferrit, 200 Quarzit, 100 Gestein | −30 / 4 |
| **Raffinerie** (nach R1) | macht aus 100 Gas 50 Treibstoff pro Stunde | 500 Ferrit, 300 Gestein, 100 Stahl | −60 / 6 |
| **Startrampe** (nach R2) | baut und startet Satelliten und Fähren | 1.000 Ferrit, 1.000 Beton, 500 Stahl | −80 / 10 |

- Treibstoff lagert im Gastank. Für eine Fähre braucht man also Platz für 1.000 Treibstoff, ein Gastank auf Stufe 1
  fasst 500.
- ❓ Raumfahrtlabor und Startrampe gibt es nur einmal, jede Stufe der Startrampe baut 10 % schneller.
- ❓ Ein Hangar kommt erst mit den Flotten.
- Alle drei braucht man später auch für das Sonnensystem.

## Forschung (Raumfahrtlabor)

| Forschung | Voraussetzung | Laborstufe | Dauer (Labor Stufe 1) | Bringt |
|---|---|---|---|---|
| R1 Treibstofftechnik | W7 Gastechnik | 1 | 30 Minuten | Raffinerie |
| R2 Raketentechnik | R1, W2 Metallurgie | 3 | 2 Stunden | Startrampe |
| R3 Satellitentechnik | R2, W5 Chemie | 3 | 2 Stunden | Satellit |
| R4 Landefähre | R3, K5 Siedlerkapsel | 6 | 8 Stunden | Fähre für Trupps und Siedlerkapseln |
| R5 Fernerkundung (Stufen) | R3 | Stufe n braucht Labor n | 20 Minuten, × 1,5 je Stufe | Satellit deckt 10 % schneller auf |
| R6 Triebwerke (Stufen) | R2 | Stufe n braucht Labor n | 20 Minuten, × 1,5 je Stufe | 5 % weniger Treibstoff |

Kosten nach den Regeln aus `docs/forschung.md` (PR #47): R1 ist Baumstufe 1, R2 und R3 Stufe 2, R4 Stufe 3.
Die Laborstufe verkürzt die Dauer wie bei den anderen Laboren.

## Zusammenspiel mit dem Steckbrief

- Die acht Grundwerte reichen aus Sicht der Planeten-Ebene. Die Zone eines Kontinents ist kein neunter Wert, sondern
  folgt aus seiner Lage auf dem Globus.
- Lage, Größe und Form der Kontinente kommen aus dem Seed. Der bestehende Startkontinent verändert sich nicht.
- Der Seed bleibt auf dem Server. Der Browser bekommt nur, was schon entdeckt ist.

## Noch offen

Für Jan und Lutz:

1. **Ein eigener Planet und ein eigenes Startsystem pro Spieler?** Lutz sagt vorerst ja, und Jan tendiert laut Steckbrief
   auch dazu. Der frühere Gedanke aus `docs/kontinent.md`, andere Spieler auf anderen Kontinenten zu besuchen, würde dann
   zu Besuchen auf anderen Planeten oder in anderen Systemen.
2. **Feste Zahl an Kontinenten?** In `docs/karte.md` (PR #41) stehen 3 bis 5. Weil das Kontingent daran hängt, hätte ein
   Spieler mit 3 Kontinenten nur 6 Siedlungen statt 8. ❓ Vorschlag: Der Startplanet hat bei allen 5, nur Form, Lage und
   Größe unterscheiden sich.
3. **Transport zwischen Kontinenten:** Die Transporter fahren nur über Land. ❓ Vorschlag: Zuerst versorgt sich eine
   Siedlung auf einem neuen Kontinent selbst, Frachtflüge kommen als eigener Schritt.

## Vorschlag für den Einbau in kleinen Schritten ❓

Erst nach Lutz' Go. Jeder Schritt ist einzeln testbar.

| Schritt | Inhalt | Das kann man danach testen |
|---|---|---|
| 1 | Heimat als erster Steckbrief, Globus mit Zonen und Kontinenten | den Planeten drehen, den Kontinent anklicken |
| 2 | Raumfahrtlabor, Forschung R1 bis R6, Raffinerie und Treibstoff | forschen und Treibstoff herstellen |
| 3 | Startrampe und Satellit | den Planeten aufdecken |
| 4 | Landefähre und Trupps auf neuen Kontinenten | einen zweiten Kontinent erkunden |
| 5 | Siedlungen auf neuen Kontinenten, Kontingent, Siedlungsliste | das Kontingent verteilen |
