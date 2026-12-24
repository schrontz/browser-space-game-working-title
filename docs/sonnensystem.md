# Das Sonnensystem (Entwurf)

> Stand 24.12.2026. Lutz' Vorschlag, mit Jan abzustimmen. **Noch nichts davon ist entschieden oder gebaut.**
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

Lutz möchte eine **Obergrenze**: Geht das Spiel online und melden sich viele Spieler an, soll es nicht plötzlich zu viele
Sonnensysteme geben. Ist die Grenze erreicht, kommen neue Spieler zum Beispiel in schon bewohnte Systeme.
**Das ist eine offene Frage für Jan und Lutz**, auch weil bisher jeder Spieler ein eigenes Startsystem haben sollte.

Speicherplatz ist dabei kaum das Problem, weil sich ein System aus seinem Seed berechnen lässt. Wichtiger ist, dass das
Universum nicht leer wirkt und Spieler einander finden.

❓ Möglichkeiten, die sich auch kombinieren lassen:

| Möglichkeit | Dafür | Dagegen |
|---|---|---|
| **Obergrenze, danach teilen** (Lutz) | Jeder startet zuerst für sich, später wird es belebter | Frühe und späte Spieler starten verschieden |
| **Sektoren öffnen:** Erst wenn ein Sektor voll ist, öffnet der nächste | Nachbarn sind nah, das Universum wächst mit | Die Gesamtzahl wächst weiter |
| **Inaktive freigeben:** Systeme lange inaktiver Spieler werden wieder frei | Keine verlassenen Systeme | Wer zurückkommt, hat seinen Platz verloren |
| **Von Anfang an teilen:** mehrere Spieler je System | Gleich für alle, sofort Nachbarn | Kein eigenes Startsystem mehr |

❓ Wenn sich Spieler ein System teilen, können ihre Heimatplaneten auf derselben Bahn liegen, nur weit voneinander
entfernt. Dann bekommen alle gleich viel Licht, und der Start bleibt fair. In echt ist das theoretisch möglich.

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

Mit 14 Tagen pro Heimatjahr folgt die Umlaufzeit direkt aus dem Abstand: **14 Tage × Abstand^1,5** (Keplers Gesetz).

| Abstand | Beispiel bei uns | Ein Umlauf in echter Zeit |
|---|---|---|
| 0,05 | Lavawelt | 4 Stunden |
| 0,39 | Merkur | 3,4 Tage |
| 0,72 | Venus | 8,6 Tage |
| 1 | Heimat | 14 Tage |
| 1,52 | Mars | 26 Tage |
| 5,2 | Jupiter | 5,5 Monate |
| 9,5 | Saturn | gut 1 Jahr |
| 30 | Neptun | gut 6 Jahre |

- ❓ **Das Heimatjahr dauert bei jeder Startsonne 14 Tage.** In echt wäre es bei einer kleineren Sonne kürzer. Gleiche
  Jahre sind fairer und einfacher, und die Verhältnisse innerhalb eines Systems bleiben echt.
- Bei Roten Zwergen wären echte Jahre viel kürzer. Ob wir das später zeigen, bleibt offen.

**Zu Jans drei offenen Fragen:**

1. **14 Tage pro Heimatjahr:** passt für Lutz (24.12.2026).
2. **Umläufe länger als ein echtes Jahr:** für Lutz in Ordnung, solange sie keine Probleme oder Extreme verursachen.
   Nachgerechnet im nächsten Abschnitt.
3. **Startstellung:** noch offen. Gemeint ist, wo die Planeten auf ihren Bahnen stehen, wenn ein Spieler anfängt.
   ❓ Vorschlag: bei jedem Spieler anders, aus dem Seed.

### Machen lange Umläufe Probleme?

**Auf dem Planeten selbst: nein.** Licht, Temperatur und Solarstrom hängen vom Abstand ab, nicht von der Umlaufzeit.
Die Bahnen sind Kreise, also bleiben die Werte immer gleich. Bauzeiten und Förderung laufen überall normal weiter.
Jahreszeiten gibt es in diesem Entwurf nicht.

**Zwischen Heimat und Planet: nein.** Die Heimat überholt die langsamen Planeten etwa alle 14 bis 15 Tage:

| Planet wie | Ein Umlauf | Entfernung zur Heimat | Am nächsten alle |
|---|---|---|---|
| Mars | 26 Tage | 0,5 bis 2,5 | 30 Tage |
| Jupiter | 5,5 Monate | 4,2 bis 6,2 | 15 Tage |
| Saturn | gut 1 Jahr | 8,5 bis 10,5 | 14,5 Tage |
| Neptun | gut 6 Jahre | 29 bis 31 | 14 Tage |

Je weiter außen, desto weniger ändert sich die Entfernung. Beim Mars macht die Stellung fast das Fünffache aus, bei
Neptun nur 7 %.

**Zwei Dinge für das Gespräch über Raumfahrt:**

- Nicht die Umlaufzeit ist extrem, sondern die **Entfernung**: Neptun ist fast 60-mal so weit weg wie der Mars, wenn
  dieser am nächsten steht.
- Zwei äußere Planeten können **jahrelang** weit auseinanderstehen. Bei Uranus und Neptun dauert es über 6 Jahre, bis sie
  sich wieder nahekommen. Das zählt nur, wenn man direkt zwischen ihnen fliegt.

❓ Sollte das stören, setzt man die äußerste Bahn von 30 auf 9 Heimatabstände. Dann dauert kein Umlauf länger als etwa ein
Jahr, aber die Randzone fällt weg.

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

Claude hat die Regeln mit 20.000 zufälligen Systemen je Sonne durchgerechnet:

- Ein Startsystem mit allen Mindestbedingungen ist im Schnitt nach 3 bis 5 Versuchen gefunden, im schlechtesten Fall nach 34.
- Die gewürfelten Werte ergeben mit Jans Regelliste den gewünschten Typ, mit einer Ausnahme: Sehr heiße Treibhauswelten
  mit starkem Treibhauseffekt zählen als Lavawelt (über 700 °C). Der Generator muss den Treibhauseffekt dort begrenzen.
- **Lücke im Steckbrief:** Uranus und Neptun gelten als „Eisriesen“. Mit Material „Eis“ macht die Regelliste daraus eine
  Eiswelt, auf der man landen könnte. ❓ Vorschlag: Sie bekommen das Material „Gas“ und sind kleine Gasriesen. Dann
  bleibt es bei neun Typen.

## Technik in Kürze

- Neues Modul `sonnensystem`. Sonne, Bahnen und Typen kommen aus dem Seed, die Heimat behält ihren heutigen Seed.
- Bestehende Spielstände bekommen ihr System nachträglich dazu, ihr Planet ändert sich nicht.
- Alle Zahlen aus diesem Dokument kommen in die Tabelle `regeln`.
- Das System ist ein eigener Datenbank-Eintrag und gehört nicht fest zu einem Spieler (Vorschlag aus Jans Steckbrief).

## Offene Fragen

**Für Jan und Lutz:**

- [ ] Jan: Passen die vier Sonnen und der Start unter verschiedenen Sonnen? Lutz findet beides gut.
- [ ] Obergrenze für Sonnensysteme: Wie viele, und was passiert danach?
- [ ] Stehen die Planeten am Anfang bei jedem Spieler anders?
- [ ] Passen Anzahl der Planeten und Mindestbedingungen für Startsysteme?
- [ ] Eisriesen als kleine Gasriesen, oder als zehnter Typ?
- [ ] Zählen Monde mit? Vorschlag: vorerst nicht, sie kommen mit dem Gasriesen dazu (wie im Steckbrief).
- [ ] Wie bekommen Planeten ihre Namen?

**Fürs Gespräch über Raumfahrt** (nur gesammelt, nichts vorentschieden):

- [ ] Wie wird das Sonnensystem freigeschaltet? Grundlage ist das Erkunden des eigenen Planeten (Raumfahrtlabor,
      Startrampe, Satellit).
- [ ] Was sieht man von Anfang an, und was muss man erst entdecken?
- [ ] Was fliegt zuerst zu einem anderen Planeten?
- [ ] Wie stark zählt die Stellung der Planeten für einen Flug?
- [ ] Welche Planeten kann man besiedeln, und welche nur nutzen (z. B. Gasriesen)?
