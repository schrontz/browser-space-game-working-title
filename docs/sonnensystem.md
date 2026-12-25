# Das Sonnensystem

> Stand 24.12.2026. **Gebaut nach dem Go von Lutz (24.12.2026), aber nur zum Ansehen.** Raumfahrt und das Besiedeln
> anderer Planeten sind nicht enthalten. Alle Werte lassen sich weiter ändern, siehe „Technik in Kürze“.
> Ohne Markierung = von Lutz so gewünscht. Mit ❓ = Annahme von Claude, noch nicht besprochen.
> Baut auf Jans Planeten-Steckbrief (`docs/planeten-steckbrief.md`) und auf Jans Zeitkonzept auf (14 Tage pro
> Heimatjahr, ebenfalls noch ein Vorschlag). Gehört zu #39 (Welt und Weltraum) und #49 (Welt per Seed).

## Kurz gesagt

- Alles beginnt mit der **Sonne**. Sie bestimmt, wie viele Planeten es gibt und wie weit außen es warm oder kalt ist.
- Die **Umlaufbahn** eines Planeten bestimmt, welche Planetentypen dort möglich sind.
- Vorbild ist unser Sonnensystem: höchstens 8 Planeten, innen Gestein, außen Gas und Eis. Es soll logisch und
  realistisch sein, aber abwechslungsreich.
- **Raumfahrt ist hier bewusst nicht ausgearbeitet.** Das besprechen Jan und Lutz gemeinsam, Fragen dafür stehen am Ende.

![Vier Beispielsysteme mit Zonen, Planeten und Umlaufzeiten](bilder/sonnensystem-beispiele.png)

## Schritt 1: Die Sonne

❓ Vier Sonnen nach echtem Vorbild. Die Leuchtkraft unserer Sonne ist 1.

| Sonne | Leuchtkraft | Planeten | davon Riesen | Charakter |
|---|---|---|---|---|
| **Roter Zwerg** | 0,005 bis 0,05 | 4 bis 6 | höchstens 1 | Klein und sparsam. Alle Planeten kreisen sehr eng, starke Strahlung |
| **Oranger Zwerg** | 0,15 bis 0,5 | 5 bis 7 | höchstens 2 | Ruhig und sehr langlebig |
| **Gelbe Sonne** | 0,7 bis 1,4 | 6 bis 8 | höchstens 3 | Wie bei uns, die meisten Planeten |
| **Gelbweiße Sonne** | 1,8 bis 4 | 5 bis 7 | höchstens 3 | Hell und heiß, alle Zonen liegen weit außen |

**Was davon echt ist:**

- Rote Zwerge sind die häufigsten Sterne, [etwa drei Viertel in der Milchstraße](https://en.wikipedia.org/wiki/M_dwarf).
  Nahe Planeten bekommen dort [sehr viel Röntgen- und UV-Strahlung ab](https://science.nasa.gov/missions/hubble/goldilocks-stars-are-best-places-to-look-for-life/).
- Orange Zwerge leben 15 bis 45 Milliarden Jahre, unsere Sonne etwa 10 (gleiche NASA-Seite),
  [gelbweiße Sterne nur 2 bis 6](https://en.wikipedia.org/wiki/F-type_main-sequence_star).
- Je schwerer der Stern, desto häufiger hat er Riesenplaneten:
  [etwa 2,5 % bei kleinen, 6,5 % bei sonnenähnlichen und 11 % bei schwereren Sternen](https://ar5iv.labs.arxiv.org/html/1005.3084).
  Im Spiel sind Riesen viel häufiger, sonst gäbe es kaum Deuterium. Die Reihenfolge stimmt aber.

**Was Spielregel ist:** Wie viele Planeten andere Sterne insgesamt haben, weiß man nicht genau, weil kleine und weit
entfernte schwer zu finden sind. Die Anzahlen oben sind deshalb Spielwerte mit unserem System als Obergrenze.

### In welchem System startet man?

Die Spieler starten unter **verschiedenen Sonnen** (Lutz, 24.12.2026, mit Jan abzustimmen). ❓ Der Seed würfelt dafür
eine orange, gelbe oder gelbweiße Sonne. Rote Zwerge gibt es nicht am Start,
weil der Steckbrief dort ein Strahlungsproblem vorsieht.

Fair bleibt es trotzdem: Die Heimat liegt immer genau dort, wo sie so viel Licht bekommt wie die Erde. Alle
Heimatwerte bleiben 1, und am heutigen Spiel ändert sich keine Zahl.

### Wie viele Sonnensysteme darf es geben?

Lutz' Vorschlag vom 24.12.2026 (vorerst übernommen nach einer Empfehlung von Claude, mit Jan abzustimmen):

- **Jeder Spieler bekommt sein eigenes System.**
- **Die Galaxie wächst mit:** Ein neuer Bereich öffnet sich erst, wenn der alte voll ist. So bleiben Nachbarn nah.
- **Verlassene Systeme werden wieder frei**, wenn ein Spieler lange inaktiv ist.
- **Eine Obergrenze gibt es nur als Notbremse.** Erst wenn sie erreicht ist, kommen neue Spieler in bewohnte Systeme.

Speicherplatz ist bei den Systemen kaum das Problem, weil sie sich aus ihrem Seed berechnen lassen. Mehr Last machen
die Siedlungen der Spieler (siehe „Themen für später“).

❓ Für die Notbremse: Teilen sich Spieler ein System, können ihre Heimatplaneten auf derselben Bahn liegen, nur weit
voneinander entfernt. Dann bekommen alle gleich viel Licht, und der Start bleibt fair. In echt ist das theoretisch
möglich.

## Schritt 2: Die Umlaufbahnen

❓ Der Abstand wird in **Heimatabständen** gemessen: Die Heimat ist 1, doppelt so weit ist 2. Weil Licht mit dem Abstand
schwächer wird, gilt überall:

**Einstrahlung = 1 ÷ Abstand²**

Diese Zahl steht schon in Jans Steckbrief. Daraus folgen Temperatur, Solarstrom und die Zone:

| Zone | Einstrahlung | Abstand (Heimat = 1) | Bei uns liegen dort |
|---|---|---|---|
| **Glutzone** | über 200 | unter 0,07 | nichts |
| **Heiße Zone** | 1,1 bis 200 | 0,07 bis 0,95 | Merkur, Venus |
| **Lebenszone** | 0,35 bis 1,1 | 0,95 bis 1,7 | Erde, Mars |
| **Kühle Zone** | 0,14 bis 0,35 | 1,7 bis 2,7 | innerer Asteroidengürtel |
| **Eiszone** | 0,005 bis 0,14 | 2,7 bis 14 | Ceres, Jupiter, Saturn |
| **Randzone** | unter 0,005 | über 14 | Uranus, Neptun, Pluto |

- Die Lebenszone folgt [Berechnungen für unsere Sonne](https://web3.arxiv.org/pdf/1301.6674) (0,97 bis 1,70 Erdabstände).
  Bei anderen Sternen verschiebt sie sich in echt noch etwas mit der Sternfarbe, das lassen wir weg.
- Ab der Eiszone bleibt Wasser gefroren. Diese Grenze liegt bei uns
  [bei ungefähr 2,7 Erdabständen](https://www.wikiwand.com/en/articles/Ice_line). Dahinter gab es mehr festes Material,
  deshalb entstehen dort die Riesen.
- ❓ Jede Bahn liegt 1,4- bis 2-mal so weit außen wie die vorige, bei gelbweißen Sonnen bis 2,1-mal und bei Roten
  Zwergen nur 1,25- bis 1,6-mal. In unserem System sind es 1,4 bis 2, wenn man den Asteroidengürtel mitzählt.
  Zwischen dem ersten und zweiten Planeten hinter der Heimat wird die Lücke um ein Drittel größer, Platz für einen
  Asteroidengürtel.
- ❓ Kein Planet liegt weiter außen als 30 Heimatabstände (bei uns: Neptun).

## Schritt 3: Der Planetentyp

Die Typen sind die neun aus Jans Steckbrief. ❓ Die Zone gibt vor, welche davon möglich sind, der Seed wählt aus:

| Zone | Mögliche Typen (Chance in %) |
|---|---|
| Glutzone | Lavawelt 100 |
| Heiße Zone | Gesteinswelt 45, Treibhauswelt 35, Wüstenwelt 20 |
| Lebenszone | Wüstenwelt 50, Ozeanwelt 25, Gesteinswelt 25, dazu immer die Heimat |
| Kühle Zone | Wüstenwelt 40, Gesteinswelt 30, Zwergplanet 30 |
| Eiszone | Gasriese 65, Eiswelt 25, Zwergplanet 10 |
| Randzone | Gasriese 40, Eiswelt 35, Zwergplanet 25 |

Damit es abwechslungsreich bleibt:

- ❓ Jeder Typ kommt höchstens zweimal vor, Gasriesen höchstens dreimal.
- ❓ Bei einem Viertel der orangen, gelben und gelbweißen Sonnen rückt der innerste Planet in die Glutzone. Sonst gäbe
  es keine Lavawelten.
- ❓ **Jedes Startsystem** hat mindestens einen Gasriesen, eine Eiswelt und eine Wüstenwelt und insgesamt mindestens
  fünf verschiedene Typen (mit der Heimat). Passt der Wurf nicht, wird aus demselben Seed der nächste genommen.

Die genauen Werte (Größe, Druck, Wasser …) würfelt der Seed passend zum Typ. Danach prüft Jans Regelliste, ob
wirklich dieser Typ herauskommt.

## Umlaufzeiten nach Jans Zeitkonzept

Kein Umlauf soll länger als 1 bis 3 Monate echte Zeit dauern (Wunsch von Lutz, 24.12.2026). Lutz ist
mit dieser Lösung einverstanden, Jans Meinung fehlt noch. Es sind zwei Formeln, die beim doppelten Heimatabstand nahtlos ineinander übergehen:

- **Bis zum doppelten Heimatabstand** gilt Jans Formel unverändert: **14 Tage × Abstand^1,5** (Keplers Gesetz).
- **Weiter außen** wächst die Umlaufzeit langsamer: **39,6 Tage × (Abstand ÷ 2)^0,3**.

| Abstand | Beispiel bei uns | Ein Umlauf in echter Zeit |
|---|---|---|
| 0,05 | Lavawelt | 4 Stunden |
| 0,39 | Merkur | 3,4 Tage |
| 0,72 | Venus | 8,6 Tage |
| 1 | Heimat | 14 Tage |
| 1,52 | Mars | 26 Tage |
| 2 | Grenze zwischen den Formeln | 40 Tage |
| 5,2 | Jupiter | 53 Tage |
| 9,5 | Saturn | 63 Tage |
| 19,2 | Uranus | 78 Tage |
| 30 | Neptun, weiteste mögliche Bahn | 89 Tage |

**Was davon echt ist:** Innen stimmen die Verhältnisse genau. Außen bleibt die Reihenfolge echt, jeder Planet weiter
draußen braucht länger. Die äußeren Planeten sind im Spiel aber viel schneller als in Wirklichkeit: Neptun bräuchte
nach Keplers Gesetz gut 6 Jahre statt 89 Tage.

**Warum nicht eine einzige flachere Formel?** 14 Tage × Wurzel aus dem Abstand bliebe auch unter 3 Monaten. Dann wären
Heimat und Mars aber fast gleich schnell und kämen sich nur etwa alle 74 statt alle 30 Tage nahe.

- ❓ **Das Heimatjahr dauert bei jeder Startsonne 14 Tage.** In echt wäre es bei einer kleineren Sonne kürzer. Gleiche
  Jahre sind fairer und einfacher.
- Bei Roten Zwergen wären echte Jahre viel kürzer. Ob wir das später zeigen, bleibt offen.

**Zu Jans drei offenen Fragen:**

1. **14 Tage pro Heimatjahr:** passt für Lutz (24.12.2026).
2. **Umläufe länger als ein echtes Jahr:** gibt es nicht mehr, der längste dauert 89 Tage (siehe oben).
3. **Startstellung:** zufällig (Lutz, 24.12.2026). Der Seed würfelt für jeden Spieler, wo die Planeten am Anfang auf
   ihren Bahnen stehen. Das macht am Anfang keinen Unterschied, weil es bis zur Raumfahrt eine Weile dauert.

### Was bedeuten die Umläufe fürs Spiel?

**Auf dem Planeten selbst: nichts.** Licht, Temperatur und Solarstrom hängen vom Abstand ab, nicht von der Umlaufzeit.
Die Bahnen sind Kreise, also bleiben die Werte immer gleich. Bauzeiten und Förderung laufen überall normal weiter.
Jahreszeiten gibt es nicht.

**Zwischen Heimat und Planet:** Die Heimat überholt die äußeren Planeten regelmäßig, in allen möglichen Startsystemen
spätestens nach 35 Tagen:

| Planet wie | Ein Umlauf | Entfernung zur Heimat | Am nächsten alle |
|---|---|---|---|
| Mars | 26 Tage | 0,5 bis 2,5 | 30 Tage |
| Jupiter | 53 Tage | 4,2 bis 6,2 | 19 Tage |
| Saturn | 63 Tage | 8,5 bis 10,5 | 18 Tage |
| Neptun | 89 Tage | 29 bis 31 | 17 Tage |

Je weiter außen, desto weniger ändert sich die Entfernung. Beim Mars macht die Stellung fast das Fünffache aus, bei
Neptun nur 7 %.

**Zwei Dinge für das Gespräch über Raumfahrt:**

- Nicht die Umlaufzeit ist extrem, sondern die **Entfernung**: Neptun ist fast 60-mal so weit weg wie der Mars, wenn
  dieser am nächsten steht.
- Zwei äußere Planeten können **lange** weit auseinanderstehen. Bei Uranus und Neptun dauert es rund 1,7 Jahre, bis sie
  sich wieder nahekommen. Das zählt nur, wenn man direkt zwischen ihnen fliegt.

## Besonderheiten für später

❓ „Unglaubliches“, das es wirklich gibt. Nichts davon kommt in Startsysteme:

- **Heißer Jupiter:** ein Gasriese ganz dicht an der Sonne. [Weniger als 1 % der Sterne haben einen, und in 63 untersuchten
  Systemen fand sich daneben kein weiterer Planet](https://www.eurekalert.org/news-releases/497932). Das wäre also ein
  fast leeres System.
- **Doppelstern:** zwei Sonnen, um die die Planeten gemeinsam kreisen.
- **Planet mit ewigem Tag:** Bei Roten Zwergen zeigt oft immer dieselbe Seite zur Sonne. Siedeln könnte man am besten
  im Dämmerstreifen dazwischen.
- **Sterbende Sonne:** Roter Riese oder Weißer Zwerg mit verbrannten inneren Planeten.
- **Ringe** und auffällige **Asteroidengürtel** wären dagegen auch in Startsystemen möglich.

## Geprüft

Claude hat die Regeln vorab mit 20.000 zufälligen Systemen je Sonne durchgerechnet und danach 1.500 Startsysteme aus der
fertigen Datenbank geprüft. Alle 1.500 erfüllen die Mindestbedingungen, der längste Umlauf dauert 89,2 Tage.

- Ein Startsystem mit allen Mindestbedingungen ist im Schnitt nach 3 bis 5 Versuchen gefunden, im schlechtesten Fall nach 34.
- Die gewürfelten Werte ergeben mit Jans Regelliste den gewünschten Typ, mit einer Ausnahme: Sehr heiße Treibhauswelten
  mit starkem Treibhauseffekt zählen als Lavawelt (über 700 °C). Der Generator begrenzt den Treibhauseffekt dort deshalb auf 690 °C.
- **Lücke im Steckbrief:** Uranus und Neptun gelten als „Eisriesen“. Mit Material „Eis“ macht die Regelliste daraus eine
  Eiswelt, auf der man landen könnte. ❓ So gebaut: Sie bekommen das Material „Gas“ und sind kleine Gasriesen. Damit
  bleibt es bei neun Typen.

## So sieht es im Spiel aus

- ❓ Der Knopf „Sonnensystem“ erscheint, sobald der eigene Satellit in der Umlaufbahn ist.
- Man sieht Sonne, Umlaufbahnen, Lebenszone und alle Planeten dort, wo sie gerade stehen. Die Ansicht lässt sich drehen
  und zoomen und funktioniert in beiden Grafikstufen. „Detailliert“ nutzt dieselben Muster und Farben wie Karte und Planet.
- Ein Klick auf einen Planeten zeigt Typ, Zone, Umlaufzeit, Entfernung zur Heimat, die nächste Annäherung und den Steckbrief.
- „Zeitraffer ansehen“ lässt die Planeten zum Ausprobieren mit 2 Tagen pro Sekunde weiterziehen. Das Spiel selbst läuft
  dabei normal weiter.
- Abstände und Größen sind für die Übersicht gestaucht. Die Zahlen daneben sind die echten Spielwerte.

## Technik in Kürze

- Modul `sonnensystem` in der Datenbank, im Browser `src/module/sonnensystem.js` und `src/sonnensystem.js`.
- Sonne, Bahnen und Typen kommen aus einem eigenen Seed. Die Heimat behält ihren heutigen Seed.
- Bestehende Spielstände bekommen ihr System beim ersten Laden dazu, ihr Planet ändert sich nicht.
- Das System ist ein eigener Datenbank-Eintrag (`sonnensysteme`), ein Spieler wird ihm nur zugeordnet (`system_spieler`).
  So können sich später mehrere Spieler ein System teilen. Galaxie, Freigeben und Notbremse sind noch nicht gebaut.
- Alle Zahlen stehen in der Tabelle `regeln` (Bereich `sonnensystem`).

**Umlaufzeiten ändern:** Die Zeile `umlauf` hat vier Werte. `jahr` ist das Heimatjahr in Sekunden, `grenze` der Abstand,
ab dem es flacher wird, `innen` und `aussen` sind die beiden Hochzahlen. Das geht jederzeit, die Planeten springen dabei
nur auf ihrer Bahn weiter. Andere Werte (Sonnen, Zonen, Abstände, Baupläne) würden bestehende Systeme verändern und
brauchen deshalb eine neue `generator_version`.

## Offene Fragen

**Für Jan und Lutz:**

- [ ] Jan: Passen die vier Sonnen und der Start unter verschiedenen Sonnen? Lutz findet beides gut.
- [ ] Jan: Passen die wachsende Galaxie und die zufällige Startstellung?
- [ ] Ab wann gilt ein Spieler als lange inaktiv, und wo liegt die Notbremse?
- [ ] Passen Anzahl der Planeten und Mindestbedingungen für Startsysteme?
- [ ] Eisriesen als kleine Gasriesen, oder als zehnter Typ?
- [ ] Zählen Monde mit? Vorschlag: vorerst nicht, sie kommen mit dem Gasriesen dazu (wie im Steckbrief).
- [ ] Wie bekommen Planeten ihre Namen? Bis dahin zählt das Spiel von der Sonne aus („Planet 1“, „Planet 2“ …).
- [ ] Passen die Umlaufzeiten, also höchstens 3 Monate und die Grenze beim doppelten Heimatabstand?

**Fürs Gespräch über Raumfahrt** (nur gesammelt, nichts vorentschieden):

- [ ] Wie geht das Freischalten weiter? Bisher sieht man das ganze System, sobald der Satellit kreist ❓. Grundlage ist das Erkunden des eigenen Planeten (Raumfahrtlabor,
      Startrampe, Satellit).
- [ ] Was sieht man von Anfang an, und was muss man erst entdecken?
- [ ] Was fliegt zuerst zu einem anderen Planeten?
- [ ] Wie stark zählt die Stellung der Planeten für einen Flug?
- [ ] Welche Planeten kann man besiedeln, und welche nur nutzen (z. B. Gasriesen)?

**Themen für später** (nur festgehalten):

- [ ] Wie sieht der Kontakt zwischen den Systemen aus?
- [ ] Wie gehen wir mit der Last durch viele Siedlungen um, wenn viele Spieler dabei sind?
