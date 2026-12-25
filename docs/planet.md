# Der gesamte Planet (Entwurf)

> Stand 23.12.2026. Grundlage: Gespräch von Lutz mit Claude im Thread „Gesamten Planeten planen“.
> Lutz' Vorschlag, mit Jan abzustimmen. **Alle fünf Schritte sind gebaut**
> (Go von Lutz, 23.12.2026). Er testet sie zusammen und meldet Änderungswünsche danach.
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
- Der Globus lässt sich um zwei Achsen drehen: links/rechts und oben/unten. Dazu Zoom.
- Unentdeckte Teile liegen unter Wolken.
- Ein Klick auf einen sichtbaren Kontinent öffnet die Kontinent-Karte, die es schon gibt.

### Zahl der Kontinente

- Der **Startplanet hat bei allen Spielern 5 Kontinente**. Nur Form, Lage und Größe unterscheiden sich.
- Auf **weiteren Planeten** soll die Zahl nicht rein zufällig sein, sondern sich mit einem festen Bezugswert aus dem
  Seed ausrechnen lassen. Das ist eine Überlegung von Lutz für später, noch keine Entscheidung.

❓ Vorschlag von Claude: Der Bezugswert ist die Heimat. Der Steckbrief liefert Größe und Wasseranteil, daraus folgt, wie
viel Land es gibt:

**Kontinente = 5 × Größe² × (100 − Wasser) ÷ 30**, gerundet, bei festem Boden mit Land mindestens 1, höchstens 8.

| Beispiel | Größe | Wasser | Kontinente |
|---|---|---|---|
| Heimat | 1 | 70 % | 5 |
| Kleiner, trockener Planet (wie Mars) | 0,53 | 0 % | 5 |
| Großer Planet mit viel Meer | 1,3 | 80 % | 6 |
| Ozeanwelt | 1 | 95 % | 1 |
| Gasriese | – | – | 0, kein Boden |

Der Seed kann das Ergebnis um 1 nach oben oder unten verschieben, außer bei der Heimat. Gleicher Seed ergibt immer
dieselbe Zahl. Ganz ohne Meer sind „Kontinente“ große Regionen, die z. B. durch Gebirge getrennt sind.

### Zonen

Der Startplanet ist erdähnlich. Kontinente können in vier Zonen liegen: **tropisch, trocken, gemäßigt, arktisch**.

- Der Startkontinent liegt immer in der gemäßigten Zone.
- Jeder Kontinent hat ein eigenes Klima und eigene Stärken bei den Rohstoffen, z. B. viel Öl in der Wüste oder
  Seltene Erden im Eis.
- Mehr bewirken die Zonen vorerst nicht. Nachteile durch extreme Temperaturen, Druck usw. kommen später
  (siehe Umweltprobleme im Steckbrief).

| Zone | Stärken ❓ |
|---|---|
| gemäßigt | ausgewogen, wie der Startkontinent heute |
| tropisch | Wasser und Kohle |
| trocken | Öl und Quarzit |
| arktisch | Seltene Erden und Gas |

- ❓ Stärke heißt: Reiche Felder für diese Rohstoffe sind dort häufiger (etwa 7 von 10 reichen Feldern). Alle anderen Rohstoffe gibt es weiterhin.
- ❓ Auf dem Startplaneten kommt jede Zone mindestens einmal vor, damit alle Spieler dieselben Möglichkeiten haben.

## Siedlungen: Kontingent und Kapazität

Zwei Grenzen gelten gleichzeitig:

1. **Gesamtkontingent des Planeten:** 4 Siedlungen, dazu 1 für jeden weiteren Kontinent. Auf dem Startplaneten sind das 8.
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

- ❓ Jede weitere Siedlerkapsel kostet das Doppelte der vorigen, wie bisher auch auf dem Startkontinent. Bei 8 Siedlungen
  wird das sehr teuer: Die siebte Kapsel kostet 320.000 Ferrit. Vielleicht braucht es dafür einen sanfteren Anstieg.
- ❓ Der Landeplatz eines neuen Kontinents ist immer ein möglicher Siedlungsplatz.
- ❓ Der zusätzliche Platz für einen Kontinent zählt, sobald der Satellit ihn entdeckt hat.
- ❓ Damit 8 Siedlungen übersichtlich bleiben, gibt es oben in der Kopfzeile eine Siedlungsliste zum schnellen Wechseln.

## Ablauf der Erkundung

| Schritt | Kosten | Dauer |
|---|---|---|
| 1. Satellit bauen und starten | 500 Stahl, 300 Silizium, 200 Plastik, 500 Treibstoff | 4 Stunden Bauzeit |
| 2. Satellit deckt den Planeten Streifen für Streifen auf | – | 48 Stunden für den ganzen Planeten |
| 3. Landefähre bringt einen Trupp auf einen sichtbaren Kontinent | 1.000 Stahl, 300 Silizium, 300 Plastik, 1.000 Treibstoff | 2 Stunden Flug |
| 4. Trupp erkundet vom Landeplatz aus Feld für Feld | wie heute | wie heute |

- Die Kontinente tauchen nacheinander auf. Man kann landen, sobald einer sichtbar ist, und muss nicht 48 Stunden warten.
- ❓ Der Satellit tastet den Planeten von Süd nach Nord ab. Ein Kontinent erscheint, sobald seine Mitte erreicht ist.
- ❓ Ein Satellit genügt für den ganzen Planeten und bleibt danach in der Umlaufbahn.
- ❓ Der Trupp kommt aus dem Expeditionszentrum und bleibt auf dem neuen Kontinent. Er zählt weiter zur
  Höchstzahl der Trupps. Wasser, Nahrung und Arbeiter für seine Reisen kommen wie bisher aus der Siedlung mit dem
  Expeditionszentrum.
- ❓ Für eine neue Siedlung bringt eine weitere Fähre eine Siedlerkapsel an einen erkundeten Platz.

## Gebäude

| Gebäude | Aufgabe | Kosten Stufe 1 ❓ | Energie / Arbeiter ❓ |
|---|---|---|---|
| **Raumfahrtlabor** (ab Arche Stufe 5) | erforscht den Zweig unten | wie die anderen Labore: 400 Ferrit, 200 Quarzit, 100 Gestein | −30 / 4 |
| **Raffinerie** (nach R1) | macht aus 100 Gas 50 Treibstoff pro Stunde | 500 Ferrit, 300 Gestein, 100 Stahl | −60 / 6 |
| **Startrampe** (nach R2) | baut und startet Satelliten und Fähren | 1.000 Ferrit, 1.000 Beton, 500 Stahl | −80 / 10 |

- Treibstoff lagert im Gastank. Für eine Fähre braucht man also Platz für 1.000 Treibstoff, ein Gastank auf Stufe 1
  fasst 500.
- ❓ Raumfahrtlabor und Startrampe gibt es nur einmal, jede Stufe der Startrampe macht Satellit und Landefähre
  10 % schneller. Die 2 Stunden der Fähre sind Startvorbereitung und Flug zusammen.
- ❓ Die Raffinerie belastet die Umwelt mit 5, so viel wie Stahl- und Kunststoffwerk.
- ❓ Ob die Raffinerie zum Schwerpunkt „Industrie“ zählt (+20 %), ist noch offen. Vorerst zählt sie nicht dazu.
- ❓ Ein Hangar kommt erst mit den Flotten.
- **Transport zwischen Kontinenten:** Die Transporter fahren nur über Land. Siedlungen auf neuen Kontinenten versorgen
  sich deshalb zuerst selbst. Frachtflüge kommen später als eigene Detailarbeit.
- Alle drei Gebäude braucht man später auch für das Sonnensystem.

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

## Geklärt

- **Jeder Spieler hat einen eigenen Planeten und ein eigenes Startsystem.** Jan ist laut Lutz einverstanden (23.12.2026).
  Andere Spieler besucht man damit später auf anderen Planeten oder in anderen Systemen, nicht auf anderen Kontinenten.

## Noch offen

Für Jan und Lutz:

1. **Zahl der Kontinente auf weiteren Planeten:** Passt der Rechenweg oben (Abschnitt „Zahl der Kontinente“)?
   Lutz findet ihn gut, Jan soll noch drüberschauen. Das muss erst zum Sonnensystem feststehen.
2. **Stärken der Zonen:** Passen die Rohstoffe je Zone (Abschnitt „Zonen“)?

## Vorschlag für den Einbau in kleinen Schritten ❓

Erst nach Lutz' Go. Jeder Schritt ist einzeln testbar.

| Schritt | Inhalt | Das kann man danach testen |
|---|---|---|
| 1 ✅ | Heimat als erster Steckbrief, Globus mit Zonen und Kontinenten | den Planeten drehen, den Kontinent anklicken |
| 2 ✅ | Raumfahrtlabor, Forschung R1 bis R6, Raffinerie und Treibstoff | forschen und Treibstoff herstellen |
| 3 ✅ | Startrampe und Satellit | den Planeten aufdecken |
| 4 ✅ | Landefähre und Trupps auf neuen Kontinenten | einen zweiten Kontinent erkunden |
| 5 ✅ | Siedlungen auf neuen Kontinenten, Kontingent, Siedlungsliste | das Kontingent verteilen |
