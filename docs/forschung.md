# Forschungssystem (Entwurf)

> Stand 21.12.2026. Grundlage: Gespräch von Lutz mit Claude im Thread „Forschungssystem gemeinsam besprechen“.
> **Nichts hiervon ist schon entschieden.** Das ist Lutz' Vorschlag, mit Jan abzustimmen.
> Ohne Markierung = von Lutz so gewünscht oder abgenickt. Mit ❓ = Vorschlag von Claude, den Lutz „vorerst“
> übernommen hat oder der noch offen ist.
> Gehört zum Themen-Issue #37 (Forschung). Ergänzt `docs/rohstoffe.md` (Abschnitt 4, Rohstoff-Forschungsbaum)
> und den Gebäude-Forschungsbaum (`docs/gebaeude.md`).

> **Abgleich mit dem Spiel (25.12.2026, von Claude).** Was gebaut ist, beschreibt `docs/testversion.md`.
> - Gebaut: Labore, Punkte, Warteliste, Skilltree und Erkunden von Kacheln, dazu das Raumfahrtlabor (`docs/planet.md`).
> - Im Baum, aber noch ohne Wirkung: W6, E5, E6, U2, U3, U4, U5, K6.
> - Überholt: Landvermessung (K1) hat nur noch 2 Stufen (`docs/kontinent.md`).

## Grundidee

- Forschung schaltet neue Gebäude frei und gibt Boni (mehr Förderung, weniger Verschmutzung, mehr Kacheln …).
- Forschung **ergänzt** die Freischaltung über Gebäudestufen, sie ersetzt sie nicht.
  Beispiel: Das Stahlwerk braucht Ferritmine Stufe 3 **und** die Forschung „Metallurgie“.
  Das ist besonders für späte Gebäude wichtig (Seltene Erden, Geothermie …).
- Forschung hilft auch bei der Umwelt (Nachhaltigkeit, Wasseraufbereitung) und bei der Produktivität.
- Aufbau wie ein **Skilltree**: Forschungen haben Voraussetzungen und verzweigen sich.

## Was kostet Forschen?

- Jede Forschung kostet **Rohstoffe und Forschungspunkte**.
- Es gibt **einen gemeinsamen Punktetopf** für alle Labore, ähnlich wie Fördergelder, die verteilt werden.
  Punkte aus dem Umweltlabor kann man also auch für Wirtschaftsforschung ausgeben.

## Forschungsgebäude (Labore)

- Für jedes Fachgebiet gibt es ein **eigenes Labor**:

  | Labor | Fachgebiet | Baubar ab |
  |-------|-----------|-----------|
  | 🏭 Wirtschaftslabor | Förderung, Industrie, Gas | Arche Stufe 3 ❓ |
  | 🏘️ Kolonielabor | Kacheln, Siedlungen, Bewohner | Arche Stufe 3 ❓ |
  | ⚡ Energielabor | Kraftwerke, Energieverbrauch | Arche Stufe 4 ❓ |
  | 🌱 Umweltlabor | Verschmutzung, Wasser, Nachhaltigkeit | Arche Stufe 4 ❓ |
  | 🚀 Raumfahrtlabor | Treibstoff, Antriebe, Flotten | später |

- Die Liste kann später weiter aufgeteilt werden.
- **Laborausbau** verkürzt die Forschungszeit und erhöht die Forschungspunkte.
- Jedes Labor forscht **gleichzeitig** mit den anderen (eine Forschung pro Labor).
- Es gibt **eine gemeinsame Warteliste**. Länge = Anzahl der verschiedenen Labore, die man hat, **+ 1**.
  Beispiel: 3 Labore → 4 Warteplätze.

### Zahlen für Labore ❓

- Kosten Stufe 1: 400 Ferrit, 200 Quarzit, 100 Gestein. Kostenfaktor ×1,5 je Stufe (wie die Gebäude).
- Punkte: Stufe 1 = 10 Punkte pro Stunde, ×1,32 je Stufe (wie die Förderung). Stufe 10 ≈ 120 Punkte/h.
- Tempo: Jede Laborstufe macht die Forschungen dieses Labors 10 % schneller.

## Punkte-Limit

- Wie viele Punkte man pro Tag bekommt, hängt von den Laborstufen ab (siehe oben).
- Auch der **Vorrat** (wie viele Punkte man höchstens ansammeln kann) hängt an den Laborstufen. ❓ Vorschlag:
  jedes Labor fasst 300 Punkte, ×1,5 je Stufe; alle Labore zählen zusammen.
- **Regel:** Der Vorrat darf nie kleiner sein als die Kosten der teuersten Forschung, die man gerade starten
  könnte. ❓ Umsetzung: Ist die Summe der Labore kleiner, gilt automatisch diese teuerste Forschung als Vorrat.

## Kosten und Dauer der Forschungen ❓

| Stufe im Baum | Punkte | Rohstoffe | Dauer (Labor Stufe 1) |
|---------------|--------|-----------|-----------------------|
| 1 (z. B. Metallurgie) | 100 | 300 Ferrit, 200 Quarzit | 30 Min |
| 2 (z. B. Tiefbohrung) | 400 | 1.000 Ferrit, 600 Quarzit, 200 Stahl | 2 Std |
| 3 (z. B. Legierungen) | 1.500 | wie Stufe 2, dazu Silizium und Kunststoff | 8 Std |
| 4 (z. B. Fusion) | 5.000 | wie Stufe 3, dazu Seltene Erden | 24 Std |

- **Forschungen mit Stufen** (in der Liste mit „Stufen“ markiert) kann man mehrmals erforschen; jede Stufe gibt
  den Bonus noch einmal. Start: 50 Punkte, 20 Minuten. Kosten und Dauer ×1,5 je Stufe. Höchststufe 10.
- Geprüft: Stahl braucht man erst ab Stufe 2 (dann gibt es das Stahlwerk schon), Silizium und Kunststoff erst ab
  Stufe 3 (die schaltet „Chemie“ vorher frei).

## Laborstufe als Voraussetzung

> Lutz, 21.12.2026 abends: Der Ausbau der Labore soll Bedingung für weitere Forschungen sein.
> Stufen von Claude vorgeschlagen, von Lutz angenommen.

- Es zählt immer die Stufe des **eigenen** Labors, zu dem die Forschung gehört (auch wenn sie eine Forschung
  aus einem anderen Labor voraussetzt, z. B. Photovoltaik nach Chemie).

  | Stufe im Baum | Nötige Laborstufe |
  |---------------|-------------------|
  | 1 | 1 |
  | 2 | 3 |
  | 3 | 6 |
  | 4 | 10 |

- **Forschungen mit Stufen** (Bergbau, Nachhaltigkeit, K4 Erkundung …): Stufe n braucht Laborstufe n.
  Beispiel: Effizienter Bergbau 5 erst mit Wirtschaftslabor Stufe 5.
- Zur Einordnung: Ein Labor Stufe 6 kostet rund 3.000 Ferrit, Stufe 10 rund 15.000 Ferrit.

## Skilltree (erster Entwurf ❓, von Lutz vorerst übernommen)

### 🏭 Wirtschaftslabor
- **W1 Effizienter Bergbau** (Stufen): +5 % Förderung der Grundrohstoffe je Stufe
- **W2 Metallurgie**: Stahlwerk
- **W3 Baustoffe**: Betonmischwerk und Glashütte
- **W7 Gastechnik**: Gasförderung, Gastank und Gaskraftwerk
  (vom Energielabor hierher verschoben, damit die ganze Grundindustrie mit dem ersten Labor erreichbar ist)
- **W4 Tiefbohrung** (nach W2): Ölbohrturm und Seltene-Erden-Mine
- **W5 Chemie** (nach W4): Kunststoffwerk und Siliziumschmelze
- **W6 Legierungen** (nach W5): Legierungsschmiede

### ⚡ Energielabor
- **E2 Netzeffizienz** (Stufen): −5 % Energieverbrauch je Stufe
- **E3 Photovoltaik** (nach W5): Solaranlage
- **E4 Erdwärme** (nach W7): Geothermiekraftwerk
- **E5 Plasmatechnik** (nach E3): Plasmawandler
- **E6 Fusion** (nach E5, spät): Deuteriumförderung und Fusionskraftwerk

### 🌱 Umweltlabor
- **U1 Nachhaltigkeit** (Stufen): −5 % Verschmutzung je Stufe
- **U2 Wasseraufbereitung**: Aufbereitungsanlage
- **U3 Filtertechnik** (nach U2): Filter für Kraftwerke und Industrie
- **U4 Renaturierung** (nach U3): verschmutzte Kacheln heilen langsam
- **U5 Kreislaufwirtschaft** (nach U4 und W5): weniger Rohstoffverbrauch der Industrie

### 🏘️ Kolonielabor
- **K1 Landvermessung** (Stufen): +1 Kachelring je Stufe, zusätzlich zur Arche (siehe `docs/karte.md`)
- **K2 Wohnkomfort** (Stufen): mehr Bewohner pro Wohngebäude
- **K3 Agrartechnik** (Stufen): mehr Nahrung, weniger Wasserverbrauch im Treibhaus
- **K4 Erkundung** (Stufen): Rohstofffelder entdecken (siehe Abschnitt „Rohstofffelder entdecken“)
- **K5 Siedlerkapsel** (nach K1): zweite Siedlung auf dem Kontinent
- **K6 Atemluft** (nach K5 und U2): Sauerstoffanlage

### 🚀 Raumfahrtlabor (später)
- Treibstoff-Raffinerie, Antriebe, Flotten.
- Manche Forschungen brauchen ein **Vorläufer-Artefakt** (siehe `docs/konzept.md`, Abschnitt Forschung).

## Rohstofffelder entdecken

> Lutz, 21.12.2026. Zahlen von Claude vorgeschlagen, von Lutz angenommen.

- Seit dem Rohstoffgehalt der Kacheln (kaum / wenig / normal / reich) hat jede Kachel Werte. Diese sind
  ab jetzt teilweise **versteckt**.
- **Bekannt** sind von Anfang an die ersten **4 Ringe** um die Arche. Alles dahinter muss man erkunden.
- **Versteckt** ist beides: der Rohstoffgehalt **und** ob es ein Sonderfeld ist (Gas, Öl, Seltene Erden).
- Man erkundet **jede Kachel einzeln** (kein Aufdecken ganzer Ringe).
- Voraussetzung: Forschung **K4 Erkundung** im Kolonielabor.
- **Kosten:** 50 Ferrit und 10 Forschungspunkte pro Kachel.
- **Dauer:** 5 Minuten in Ring 5, je weiterem Ring 2 Minuten mehr (Ring 8 = 11 Minuten). Soll schnell gehen,
  damit es das Spiel nicht ausbremst.
- **K4 Erkundung hat Stufen:** Stufe 1 = 1 Erkundung gleichzeitig, jede weitere Stufe +1 gleichzeitig und
  10 % schneller.
- Erkundungen haben eine **eigene Liste**, getrennt von der Forschungs-Warteliste.
- **Blind bauen** ist erlaubt: Baut man eine Mine auf eine unerkundete Kachel, sieht man danach nur den Wert des
  Rohstoffs, den diese Mine abbaut. Die anderen Werte bleiben versteckt.
- **Erkundet heißt nicht bebaubar:** Bauen darf man weiterhin nur innerhalb der Ringe, die die Arche-Stufe
  freigibt (siehe `docs/testversion.md`, Arche-Ausbau).

## Vorgemerkt für später

- **Erschöpfung der Rohstofffelder**: Kacheln geben beim Abbau nach und nach weniger her.
- Vorläufer-Artefakte genauer ausarbeiten.
- Weitere Aufteilung der Labore.

## Offene Fragen für Jan

- Passen die Labore und der Skilltree so?
- Passen die Zahlen (Punkte, Kosten, Dauer)? Bisher nur Vorschläge, angelehnt an die Gebäudewerte.
- Ab wann man Labore bauen darf (Arche 3 bzw. 4).
