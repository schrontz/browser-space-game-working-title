# Planeten-Steckbrief (Entwurf)

> Stand 23.12.2026. Vorschlag von Jan und Claude, mit Lutz abzustimmen. **Noch nichts davon ist entschieden.**
> Alle Grenzwerte und Faktoren sind Vorschläge von Claude ❓. Gehört zu #49 (Welt per Seed) und #39 (Welt und Weltraum).
> Zum Kommentieren gibt es dasselbe als [Claude Doc](https://claude.ai/artifact/1bR2xiaGqxcq9YJAacBxgs) (Jan muss es
> freigeben). Maßgeblich ist diese Datei.

Jeder Planet bekommt acht Grundwerte. Typ, Rohstoffe, Umweltprobleme und Aussehen werden daraus berechnet.
Die Heimat ist der erste ausgefüllte Steckbrief, und alle ihre Faktoren sind 1. Am heutigen Spiel ändert sich
dadurch keine Zahl.

Der Steckbrief verbindet zwei Baustellen: Die Planeten-Ebene liest ihn, das Sonnensystem füllt ihn später aus dem Seed.

## Die acht Grundwerte

| Grundwert | Einheit | Heimat | Bestimmt im Spiel |
| --- | --- | --- | --- |
| Material | Gestein, Eis oder Gas | Gestein | Welche Rohstoffe es gibt, ob es Boden gibt |
| Größe | Erde = 1 | 1 | Zahl der Kontinente, Schwerkraft |
| Dichte | Erde = 1 | 1 | Schwerkraft, Anteil an Metallen |
| Einstrahlung | Erde = 1 | 1 | Solarstrom, Temperatur |
| Luftdruck | bar | 1 | Windstrom, Druckprobleme |
| Luft | atembar, giftig oder keine | atembar | Sauerstoffbedarf, Treibhauseffekt |
| Wasser | % der Oberfläche | 70 | Meer und Land, Wasserförderung |
| Innere Wärme | Erde = 1 | 1 | Geothermie, Vulkane |

Die Einstrahlung folgt aus der Helligkeit der Sonne und dem Abstand des Planeten. Den Treibhauseffekt legt der
Generator passend zu Luft und Druck fest. Zwei weitere Werte rechnet der Server aus:

- **Schwerkraft** = Größe × Dichte
- **Temperatur in °C** = 255 × Einstrahlung^0,25 − 273 + Treibhauseffekt der Luft (Heimat: +33 °C, ergibt 15 °C)

## Der Typ folgt aus den Werten

Die erste Regel, die passt, gewinnt.

1. **Gasriese:** Material ist Gas.
2. **Zwergplanet:** Größe unter 0,2.
3. **Lavawelt:** über 700 °C.
4. **Treibhauswelt:** über 100 °C und mehr als 10 bar.
5. **Eiswelt:** Material ist Eis und unter −20 °C.
6. **Ozeanwelt:** −20 bis 50 °C, 0,5 bis 3 bar, mehr als 90 % Wasser.
7. **Erdähnlich:** wie Ozeanwelt, aber 20 bis 90 % Wasser.
8. **Wüstenwelt:** hat wenigstens dünne Luft (ab 0,005 bar).
9. **Gesteinswelt:** alles Übrige.

## Umweltprobleme statt eigener Gebäudesätze

Jeder Planet hat null bis mehrere Probleme. Gegen jedes hilft eine Forschung, die danach auf allen Planeten gilt.
Dazu kommen später ein bis zwei Spezialgebäude je Typ.

| Problem | Ab wann | Lösung |
| --- | --- | --- |
| Kälte | unter −40 °C | Heizsysteme, mehr Energiebedarf |
| Hitze | über 60 °C | Kühlung, mehr Energie- und Wasserbedarf |
| Zu wenig Druck | unter 0,5 bar | Druckkuppeln |
| Zu viel Druck | über 3 bar | Verstärkte Hüllen |
| Keine Atemluft | giftig oder keine | Sauerstoff herstellen |
| Geringe Schwerkraft | unter 0,5 | Trainingsanlagen, sonst weniger Arbeitsleistung |
| Hohe Schwerkraft | über 1,5 | Verstärkte Bauweise, höhere Baukosten |
| Kein Boden | Material ist Gas | Schwebende Plattformen |
| Strahlung | unter 0,1 bar oder bei einer roten Zwergsonne | Abschirmung, Bauen unter der Oberfläche |

## Wirkung auf heutige Gebäude

| Gebäude | Vorgeschlagener Faktor |
| --- | --- |
| Solaranlage | Einstrahlung, höchstens 3 |
| Windrad | Wurzel aus dem Luftdruck, höchstens 2 |
| Geothermiekraftwerk | Innere Wärme |
| Wasserpumpe | Wasser geteilt durch 70, höchstens 1,5 |
| Fördergebäude | Eigener Faktor je Rohstoff, abhängig von Material und Dichte |

## Probe an echten Planeten

Mit Werten echter Himmelskörper treffen die Regeln die erwarteten Typen. Die Temperaturen liegen für Venus, Erde, Mars
und Jupiter höchstens 2 °C neben den [Werten der NASA](https://nssdc.gsfc.nasa.gov/planetary/factsheet/index.html).
Der Treibhauseffekt ist dafür je Planet passend eingesetzt.

| Vorbild | Schwerkraft | Temperatur | Druck | Ergibt | Solar | Wind |
| --- | --- | --- | --- | --- | --- | --- |
| Erde (Heimat) | 1,0 | 15 °C | 1 bar | Erdähnlich | 1,0 | 1,0 |
| Venus | 0,9 | 463 °C | 92 bar | Treibhauswelt | 1,9 | 2,0 |
| Mars | 0,4 | −63 °C | 0,006 bar | Wüstenwelt | 0,4 | 0,1 |
| Jupiter | 2,7 | −108 °C | kein Boden | Gasriese | 0,04 | 2,0 |
| Titan (Mond) | 0,1 | −178 °C | 1,45 bar | Eiswelt | 0,01 | 1,2 |
| Ceres | 0,03 | −120 °C | keine Luft | Zwergplanet | 0,1 | 0 |

Daraus entstehen von selbst unterschiedliche Aufgaben. Auf der Wüstenwelt liefert die Solaranlage weniger als die
Hälfte, und Windräder lohnen sich kaum. Auf dem Gasriesen fällt Solar ganz weg, dafür gibt es dort Deuterium.

## Technik: eine Funktion als Schnittstelle

Ein neues Modul `planeten` liefert den Steckbrief über eine einzige Funktion, zum Beispiel `_planet_steckbrief(ort)`.
Alle anderen Module fragen nur diese Funktion.

1. **Jetzt:** Die Funktion gibt für jeden Spielstand die feste Heimat zurück. Die Werte stehen in der Tabelle `regeln`.
2. **Gebäude:** `_mod_planeten` meldet die Faktoren über die bestehende Andockstelle. Solange alle 1 sind, muss der
   Prüfstand unverändert grün bleiben.
3. **Sonnensystem:** Die Funktion rechnet den Steckbrief aus System-Seed und Planetennummer aus. Gespeichert wird nur,
   was Spieler verändern.
4. **Aussehen:** Der Browser bekommt den Steckbrief entdeckter Planeten und berechnet daraus die Textur. Dazu erhält er
   eine eigene Zufallszahl nur fürs Aussehen, nie den Seed selbst.

Bestehende Kontinente behalten ihren heutigen Seed und verschieben sich nicht.

### Sonnensystem und Spieler trennen

Das Sonnensystem wird ein eigener Eintrag in der Datenbank, dem Spieler zugeordnet werden. Es gehört nicht fest zu einem
Spieler. So kann zunächst jeder in seinem eigenen System starten, und gemeinsame Systeme bleiben später möglich, ohne
alles umzubauen.

Heute hängt der Ort (Tabelle `orte`) fest an genau einem Spieler. Das lösen wir am besten gleich beim Bau des
Sonnensystems, spätestens bevor ein zweiter Planet besiedelt werden kann.

## Vorgeschlagene Reihenfolge

1. Diesen Steckbrief gemeinsam festlegen.
2. Die Heimat als ersten Steckbrief bauen (Lutz' Planeten-Ebene).
3. Regeln für das Sonnensystem: Sonne, Bahnen und übrige Planeten aus dem Seed. Die Heimat kommt immer zuerst in die
   habitable Zone.
4. Weitere Typen einzeln ergänzen, am besten zuerst einen Gasriesen.

## Fragen für Jan und Lutz

- [ ] Reichen diese acht Grundwerte für Lutz' Planeten-Ebene, oder fehlt dort etwas?
- [ ] Was passiert bei einem ungelösten Umweltproblem? Vorschlag: Man kann dort noch nicht siedeln. Das gibt der
  Forschung klare Ziele.
- [ ] Ist die Heimat für alle gleich? Vorschlag: ja, gleiche Werte und nur andere Kontinente. Das macht den Start fair.
- [ ] Bekommen Monde einen eigenen Steckbrief? Vorschlag: ja, aber erst zusammen mit dem Gasriesen.
- [ ] Passen die neun Typen und ihre Namen?
- [ ] Bekommt jeder Spieler ein eigenes Startsystem? Jan tendiert dazu.
