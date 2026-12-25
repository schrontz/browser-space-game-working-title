# Rohstoffsystem (Entwurf)

> Stand 18.12.2026. Grundlage: Lutz' Beschreibung im Thread „Rohstoffsystem ausarbeiten“.
> **Nichts hiervon ist schon entschieden.** Das sind Lutz' Gedanken, mit Claude ausgearbeitet, als Vorschlag
> zum gemeinsamen Besprechen mit Jan. Ohne Markierung = Lutz' Vorschlag. Mit ❓ = zusätzlicher Vorschlag von Claude. Soll später den Abschnitt „Rohstoffe“ in `docs/konzept.md` und Issue #16 ersetzen.

> **Abgleich mit dem Spiel (25.12.2026, von Claude).** Was gebaut ist, beschreibt `docs/testversion.md`.
> - Gebaut: Grundrohstoffe, Stahl, Beton, Glas, Plastik, Silizium, Treibstoff und die Kraftwerke bis Geothermie.
> - Noch nicht gebaut: Plasma, Legierungen, Sauerstoff, Deuterium, Fusion, Zufriedenheit.
> - **Weicht ab, bitte klären:** Bei Energiemangel laufen Gebäude im Spiel anteilig, hier stehen drei Stufen (Abschnitt 1).
> - **Weicht ab, bitte klären:** Plastik entsteht im Spiel aus Öl und Kohle, hier aus Öl, Wasser und Energie (Abschnitt 3).

## Überblick: drei Stufen

| Stufe | Was | Beispiele | Lagerbar? |
|-------|-----|-----------|-----------|
| 1. Energie | Fester Wert, der erzeugt und von Gebäuden verbraucht wird | Strom aus Kohle, Gas, Wind, Solar, Geothermie | Nein |
| 2. Grundrohstoffe | Werden von Fördergebäuden abgebaut oder angebaut | Ferrit, Quarzit, Wasser, Kohle, Gas, Öl, Nahrung, Gestein, Seltene Erden, Sauerstoff, Deuterium | Ja |
| 3. Verarbeitete Rohstoffe | Entstehen in Fabriken aus Energie und/oder Grundrohstoffen | Plasma, Plastik, Stahl, Legierungen, Glas, Silizium, Beton, Treibstoff | Ja |

## 1. Energie

- Energie ist **kein Vorrat**, sondern eine feste Menge: Die Kraftwerke erzeugen z. B. 500 Energie,
  und alle Gebäude zusammen dürfen höchstens so viel verbrauchen.
- **Jedes Gebäude hat einen Energiebedarf.** Wohngebäude brauchen wenig, Rohstoff-Gebäude mehr.
- **Quellen:** Kohle, Gas, Wind, Solar, Geothermie, später Fusion (Deuterium).
- **Kohle und Gas sind Grundrohstoffe**, die erst abgebaut werden müssen. Erst im passenden Kraftwerkstyp
  (Kohlekraftwerk, Gaskraftwerk) werden sie zu Energie verarbeitet.
- **Zu wenig Energie:** Die Gebäude laufen langsamer, und die Zufriedenheit der Bewohner sinkt.
- **Drei Stufen bei Energiemangel** (Lutz, 19.12.2026; die genauen Werte müssen noch festgelegt werden):

  | Energiedeckung | Folge für Produktivität und Zufriedenheit |
  |----------------|-------------------------------------------|
  | unter 75 % | leichter Einbruch |
  | unter 50 % | deutlicher Einbruch |
  | unter 25 % | starker Einbruch |

  Das ersetzt Claudes früheren Vorschlag „anteilig, 80 % Deckung → 80 % Leistung“.

Beispiel (Zahlen nur zur Veranschaulichung ❓):

| Gebäude | Energie |
|---------|---------|
| Kohlekraftwerk | +150 |
| Windrad | +40 |
| Wohngebäude | −10 |
| Ferritmine | −50 |
| Plasmawandler | −100 |
| **Bilanz** | z. B. 500 erzeugt, 430 verbraucht → passt |

### Vorschläge ❓
- **Unterschiede zwischen den Quellen**, damit die Wahl spannend ist:
  - Kohle und Gas: viel Energie, aber verschmutzen → schlechte Nachbarn für Wohngebäude (passt zu den
    Wechselwirkungen, #12). Sie verbrauchen laufend Kohle bzw. Gas.
  - Wind und Solar: sauber, aber wenig Energie pro Kachel; abhängig vom Planeten (Wüste = viel Sonne).
  - Geothermie: viel und sauber, aber nur auf besonderen Kacheln (#14) oder Vulkanwelten (#17).

### Energie im Detail (Entwurf von Claude, 19.12.2026, zum Besprechen mit Lutz) ❓

Alles in diesem Abschnitt ist ein Vorschlag von Claude. Werte für Stufe 1 der Gebäude; sie passen zu
`docs/gebaeude.md` (Kohlekraftwerk +150, Windrad +40).

| Kraftwerk | Ab Forschungsstufe | Energie | Brennstoff pro Stunde | Kacheln | Verschmutzung |
|-----------|--------------------|---------|-----------------------|---------|---------------|
| Windrad | 0 – Landung | +40 | – | 1 | keine |
| Kohlekraftwerk | 0 – Landung | +150 | Kohle | 3 | hoch |
| Gaskraftwerk | 1 – Grundindustrie | +200 | Gas | 3 | mittel |
| Solaranlage | 2 – Erweiterte Förderung | +60, je nach Planet mehr oder weniger | – | 2 | keine |
| Geothermie | 2 – Erweiterte Förderung | +250 | – | 2, nur auf besonderen Kacheln | gering |
| Fusionskraftwerk | 4 – Spätes Spiel | +1.000 | Deuterium | 4 | keine |

Vorschläge dazu:
- **Ausbau:** Kraftwerke lassen sich wie die anderen Gebäude ausbauen. Die Energie steigt mit demselben
  Produktionsfaktor wie die Förderung (1,32 pro Stufe), der Brennstoffverbrauch etwas weniger stark. Ein Ausbau
  lohnt sich also auch beim Brennstoff.
- **Verbrauch der anderen Gebäude** steigt mit der Stufe ebenfalls, z. B. mit Faktor 1,1. Wer seine Minen ausbaut,
  braucht also auch mehr Energie.
- **Kohle zuerst, sauber später:** Am Anfang ist Kohle die einzige starke Quelle. Windräder sind sauber, liefern
  aber wenig und belegen Platz. Diese Spannung zwischen Leistung, Platz und Umwelt ist der Kern der Energie.
- **Plasma-Speicher** (siehe Plasma unten): Überschüssige Energie fließt automatisch in Plasma, bis zur Obergrenze.

Antworten von Lutz (20.12.2026):
1. Kraftwerke und Reihenfolge passen.
2. Wind hängt wie Solar vom Planeten ab. Für die Testversion ist er überall gleich.
3. Ein Kohlekraftwerk verbraucht etwa die Hälfte dessen, was eine gleich hoch ausgebaute Kohlemine fördert.
   Eine Mine versorgt also zwei Kraftwerke. Später hängt die Förderung auch von der Qualität der Förderstelle ab.
4. Ohne Brennstoff liefert ein Kraftwerk keine Energie. Kommt nur ein Teil des Brennstoffs nach, liefert es
   entsprechend weniger (z. B. halber Brennstoff → halbe Energie).

## 2. Grundrohstoffe

| Rohstoff | Wofür (Vorschlag ❓) | Gewonnen durch |
|----------|---------------------|----------------|
| Ferrit | Baumetall, für fast alle Gebäude und Schiffe | Ferritmine |
| Quarzit | Elektronik, Forschung, Solarzellen | Quarzitbohrer |
| Wasser | Bewohner, Kühlung, Herstellung von Plasma | Wasserpumpe / Eisförderung |
| Kohle | Brennstoff für Kohlekraftwerke | Kohlemine |
| Gas | Brennstoff für Gaskraftwerke | Gasförderung |
| Öl | Ausgangsstoff für Plastik | Ölbohrturm; erst in der Mitte des Forschungsbaums abbaubar (vor Deuterium) |
| Nahrung | Versorgung der Bewohner | Treibhaus (❓ weitere Gebäude) |
| Gestein | Billiger Massenrohstoff für den Bau | ❓ Steinbruch |
| Seltene Erden | Knapp, nur an bestimmten Orten; für Hightech und spätere Forschung | ❓ Spezialmine auf besonderen Kacheln (#14) |
| Sauerstoff | Atemluft; Wohngebäude brauchen ihn | Auf dem Startplanet reichlich vorhanden. Eigenes Gebäude erst in Stufe 3 (Hochtechnologie), für die Besiedlung anderer Planeten (❓ z. B. Elektrolyseanlage aus Wasser) |
| Deuterium | Brennstoff für ein starkes Kraftwerk später im Spiel (Fusion) | Erst spät im Forschungsbaum abbaubar |

- Die Fördergebäude brauchen Energie (siehe oben).
- **Nahrung** ist ein wichtiger Grundrohstoff und wird z. B. in Treibhäusern gewonnen.

## 3. Verarbeitete Rohstoffe

| Rohstoff | Hergestellt aus | Wofür (Vorschlag ❓) |
|----------|-------------------------------|---------------------|
| Plasma | Energie (Lutz), ❓ plus Wasser | Energiespeicher; später wichtig für die Raumfahrt (❓ z. B. als Ausgangsstoff für Treibstoff) |
| Plastik | vor allem Öl + Wasser + Energie (❓ Kohle als Nebenweg?) | Wohngebäude, Einrichtung, leichte Bauteile |
| Stahl | Ferrit + Kohle | Tragende Bauteile, größere Gebäude |
| Legierungen | Stahl oder Ferrit + Seltene Erden | Schiffsrümpfe, Hightech-Gebäude, Ausbaustufen |
| Glas | Quarzit (+ Energie) | Treibhäuser, Solarzellen, Kuppeln |
| Silizium | Quarzit (+ Energie) | Elektronik, Computer, Forschung |
| Beton | Gestein + Wasser | Fundamente, Massenbau, Wohngebäude |
| Treibstoff | Gas oder Plasma | Raumschiffe und Flotten |

- **Plasma als „Energiespeicher“** (Lutz, 19.12.2026). Weil Energie nicht lagerbar ist, wird überschüssige
  Energie in Plasma umgewandelt und so haltbar gemacht. Dann hat ein Energieüberschuss immer einen Nutzen.
  Wichtig: Auch dieser Speicher hat eine **Obergrenze**.
- **Plasma für die Raumfahrt** (Lutz, 19.12.2026): Plasma soll später auch für die Raumfahrt wichtig werden.

## 4. Freischaltung: Rohstoff-Forschungsbaum

> Stufenfolge: Lutz' Vorschlag (18.12.2026), mit Jan abzustimmen. Jede Stufe wird durch Forschung freigeschaltet und baut auf
> der vorherigen auf. Die genaue Zuordnung einzelner Rohstoffe zu Stufen kann sich noch verschieben.

```
STUFE 0 – Landung (von Anfang an da)
  Abbau:     Ferrit, Quarzit, Gestein, Wasser, Kohle
  Anbau:     Nahrung (Treibhaus)
  Energie:   Kohlekraftwerk, Windrad
        │
        ▼
STUFE 1 – Grundindustrie
  Verarbeitung: Stahl (Ferrit + Kohle), Beton (Gestein + Wasser), Glas (Quarzit)
  Abbau:        Gas
  Energie:      Gaskraftwerk
        │
        ▼
STUFE 2 – Erweiterte Förderung
  Abbau:        Öl, Seltene Erden (nur auf besonderen Kacheln)
  Verarbeitung: Plastik (Öl + Wasser + Energie), Silizium (Quarzit)
  Energie:      Solaranlage (braucht Glas + Silizium), Geothermie
        │
        ▼
STUFE 3 – Hochtechnologie
  Verarbeitung: Legierungen (Stahl + Seltene Erden), Plasma (aus Energie)
                Treibstoff (Gas oder Plasma) → öffnet die Raumfahrt
  Gewinnung:    Sauerstoff (Gebäude nötig für die Besiedlung anderer Planeten)
        │
        ▼
STUFE 4 – Spätes Spiel
  Abbau:   Deuterium
  Energie: Fusionskraftwerk (Deuterium)
```

**Einstieg über den Kampagnenmodus (Tutorial, #28):** Man landet mit einem Startvorrat an Rohstoffen und baut
damit zuerst die Grundgebäude (Stufe 0). So kommt man an alles, was die Grundindustrie braucht: Stahl, Beton,
Glas und Energie. Von dort geht es weiter zur erweiterten Förderung und dann zur Hochtechnologie.

Gedanken dahinter:
- Am Anfang reichen einfache Rohstoffe und schmutzige, billige Energie (Kohle). Saubere Energie kommt später
  und belohnt das Forschen.
- Jede Stufe nutzt Rohstoffe der vorherigen (z. B. Solar braucht Glas und Silizium, Legierungen brauchen Stahl).
- Treibstoff am Ende von Stufe 3 verbindet den Rohstoffbaum mit Flotten und Expeditionen (#19).

## 5. Rohstoffvorkommen je nach Planet

- Welche Rohstoffe es gibt und wie viel, hängt von der **Beschaffenheit des Planeten** ab (#17).
  Das gilt z. B. auch für Sauerstoff.
- Der **Startplanet** liegt in einer Art Exozone: Dort gibt es von allem etwas, in einem ausgewogenen Maß.
- Bei der **Besiedlung anderer Planeten** werden die Vorkommen zum Entscheidungsfaktor: Planeten unterscheiden
  sich darin, was es dort gibt.

## 6. Lagerung

- Lagerbare Rohstoffe haben **Lagergrenzen**. Mehr Platz schafft man mit **Lagergebäuden**.
- ❓ Vorschlag: ein allgemeines Lager für feste Rohstoffe, dazu Tanks für Flüssiges und Gase (Wasser, Öl, Gas,
  Sauerstoff, Treibstoff).

## 7. Bevölkerung als Ressource

- Gebäude brauchen **Bewohner als Arbeitskräfte**. Deshalb braucht man Wohngebäude, und die Bevölkerung ist
  selbst eine Ressource.
- **Wohngebäude brauchen Wasser und Sauerstoff.** Auf dem Startplaneten ist Sauerstoff so reichlich da, dass
  man ihn nicht abbauen muss. Wasser dagegen muss man von Anfang an gewinnen.
  Ein Gebäude zur Sauerstoffgewinnung kommt erst in Stufe 3 (Hochtechnologie), wenn man andere Planeten besiedeln will.

## 8. Erschöpfung der Vorkommen

- Vorkommen können sich **erschöpfen**, aber die Grenze liegt so hoch, dass man sie erst im späten Spiel erreicht.

## 9. Umwelt und Verschmutzung

- Die Umwelt ist ein **wichtiger Faktor**. Kohle, Gas und andere Industrie verschmutzen.
- Zu starke Verschmutzung schadet der **Bevölkerung** und teilweise auch den **Rohstoffen**.
- Später gibt es Gegenmittel wie **Wasseraufbereitungsanlagen** und **Filtersysteme**.
- ❓ Vorschlag: Die Filter und Aufbereitungsanlagen in Stufe 2 oder 3 des Forschungsbaums einordnen.

## Lutz' Vorschläge auf einen Blick (18.12.2026, mit Jan abzustimmen)

- Kohle und Gas sind Grundrohstoffe, die abgebaut und im Kraftwerk zu Energie verarbeitet werden.
- Bei zu wenig Energie laufen Gebäude langsamer und die Zufriedenheit der Bewohner sinkt, in drei Stufen (unter 75 %, 50 %, 25 %).
- Nahrung ist ein Grundrohstoff, gewonnen z. B. über Treibhäuser.
- Weitere Grundrohstoffe: Gestein, Seltene Erden, Sauerstoff und Deuterium. Deuterium kann man erst spät
  im Forschungsbaum abbauen.
- Plasma ist ein verarbeiteter Rohstoff: Energiespeicher mit Obergrenze, später wichtig für die Raumfahrt.
- Verarbeitete Rohstoffe: Plasma, Plastik, Stahl, Legierungen, Glas, Silizium, Beton, Treibstoff.
- Rezepte: Stahl = Ferrit + Kohle, Legierungen = Stahl oder Ferrit + Seltene Erden, Glas = Quarzit,
  Beton = Gestein + Wasser, Treibstoff = Gas oder Plasma. Plastik entsteht vor allem aus Öl, Wasser und Energie.
- Silizium wird aus Quarzit hergestellt.
- Der Rohstoff heißt **Quarzit** (Eigenname).
- Rohstoff-Forschungsbaum mit den Stufen 0 (Landung) bis 4 (Spätes Spiel), Einstieg über den Kampagnenmodus.
- Rohstoffvorkommen hängen vom Planeten ab; der Startplanet ist ausgewogen.
- **Öl** ist ein eigener Grundrohstoff wie Kohle. Abbaubar erst später, aber früher als Deuterium.
- **Medizin ist kein Rohstoff**, sondern eine Forschung im Forschungsbaum, die die Zufriedenheit der
  Bevölkerung dauerhaft erhöht.
- Bei Nahrungsmangel sinkt die Zufriedenheit der Bevölkerung und damit die Produktivität.
  Im schlimmsten Fall geht die Einwohnerzahl zurück.
- Lagergrenzen und Lagergebäude.
- Gebäude brauchen Bewohner als Arbeitskräfte; die Bevölkerung ist eine Ressource.
- Wohngebäude brauchen Wasser und Sauerstoff (auf dem Startplaneten muss man nur Wasser abbauen).
- Vorkommen erschöpfen sich, aber erst im späten Spiel.
- Umwelt und Verschmutzung als wichtiger Faktor, mit Gegenmitteln wie Wasseraufbereitung und Filtern.
- Währung und Handel kommen erst sehr spät (siehe unten).
- **Sauerstoffgewinnung** als Gebäude erst in Stufe 3 (Hochtechnologie), für die Besiedlung anderer Planeten.
- Gebäude für die Rohstoffe: siehe `docs/gebaeude.md`.

## Noch offen

1. ~~Plasma: nur noch verarbeitet?~~ → Lutz (19.12.2026): Ja. Plasma ist ein verarbeiteter Rohstoff, dient als
   Energiespeicher mit Obergrenze und wird später für die Raumfahrt wichtig.
2. ~~Plastik~~ → Lutz (19.12.2026): vor allem aus Öl, Wasser und Energie. ❓ Noch offen: Gibt es zusätzlich einen
   Weg über Kohle (z. B. früher, aber schlechter)?
3. ~~Silizium aus Quarzit~~ → Lutz (19.12.2026): ja.
4. Energiemangel → Lutz (19.12.2026): drei Stufen (unter 75 %, 50 %, 25 %), siehe Abschnitt 1. Noch offen: die
   genauen Werte für jede Stufe.
7. **Namen der Rohstoffe** (aus #34) → Lutz (19.12.2026): bei Ferrit und Quarzit bleiben.
8. **Spieltempo** (aus #34) → siehe Abschnitt 10. Noch offen: die genauen Werte für Startzeit und Faktor.
5. Wie viel Nahrung, Wasser und Sauerstoff braucht ein Bewohner? → Vorschlag in `docs/gebaeude.md`
6. Wie viele Arbeitskräfte braucht ein Gebäude, und was passiert bei zu wenigen? → Vorschlag in `docs/gebaeude.md`

## 10. Spieltempo und Bauzeiten

- **Ähnlich wie bei OGame** (Lutz, 19.12.2026): Gerade am Anfang soll der Grundaufbau schnell gehen.
- Die **erste Stufe der Rohstoffgebäude** dauert auf jeden Fall **unter einer Minute**.
- Jede weitere Stufe dauert länger. Dafür braucht es einen **Faktor**, mit dem man die Steigerung berechnet.

- **Steigender Faktor, der abflacht** (Lutz, 19.12.2026): Ein fester Faktor wäre zu schnell, ein immer weiter
  steigender zu langsam. Deshalb steigt der Faktor am Anfang und flacht dann ab. Kleiner wird er nie.
- **Höchststufe 20**, mit der Option, später auf 30 zu erhöhen (Lutz, 19.12.2026).
- **Die letzte Stufe dauert etwa 3 Tage.** Der Faktor wird so gewählt, dass sich die Bauzeit bis dahin
  gleichmäßig steigert (Lutz, 19.12.2026).
- **Ausnahmen** für ganz besondere Bauten oder Forschungen sind möglich. Die werden besprochen, wenn es so weit ist.

❓ Vorschlag für die Formel: Jede Stufe dauert so lange wie die vorherige, mal einem Faktor. Der Faktor beginnt
bei etwa 1,45, steigt erst schnell und nähert sich dann langsam 1,67:
*Faktor(Stufe) = 1,4 + 0,27 × (1 − 0,8^(Stufe − 1))*. Beispiel mit 30 Sekunden für Stufe 1:

| Stufe | Bauzeit |
|-------|---------|
| 1 | 30 Sekunden |
| 5 | etwa 3 Minuten |
| 10 | etwa 28 Minuten |
| 15 | etwa 6 Stunden |
| 20 | etwa 3 Tage |

❓ Wird die Höchststufe später auf 30 erhöht, rechnet man den Faktor neu, sodass dann Stufe 30 etwa 3 Tage dauert.
Die einzelnen Stufen gehen dann schneller (z. B. Stufe 20 nur noch etwa 3 Stunden).

## 11. Grundregeln für Kosten, Forschung, Start und Wachstum

- **Baukosten** (Lutz, 19.12.2026): Die Kosten steigen mit jeder Stufe, mit einem ähnlichen Faktor wie die Bauzeit.
  ❓ Die genauen Werte legen wir zusammen mit den einzelnen Gebäuden fest.
- **Forschung bezahlen** (Lutz, 19.12.2026): Forschung kostet Rohstoffe.
  Idee dazu (gehört später zum Thema Forschung, #37): zusätzlich **Forschungspunkte**. Jeden Tag wird eine bestimmte
  Menge Punkte verteilt, mit der man forschen kann. Wie viele, hängt von der Stufe und der Anzahl der
  Forschungsgebäude ab.
- **Startvorrat** (Lutz, 19.12.2026): Wird ausgerechnet, sobald die Baukosten feststehen. Er soll reichen, um Lager,
  Wohngebäude und die Gebäude für die Grundrohstoffe etwa **zweimal** zu bauen.
- **Bevölkerungswachstum** (Lutz, 19.12.2026): Neue Bewohner kommen mit einem Faktor dazu, der von der Anzahl der
  Wohngebäude abhängt. ❓ Die genauen Werte sind noch offen.

## 12. Baukosten der Rohstoffgebäude (Plan)

- **Grundkosten moderat** (Lutz, 19.12.2026): Stufe 1 kostet etwa **100 bis 400 pro Rohstoff**.
- **Fester Kostenfaktor** (Lutz, 19.12.2026): *Kosten(Stufe) = Grundkosten × Faktor^(Stufe − 1)*. Den Wert legen wir
  noch fest (❓ OGame nutzt etwa 1,5).
- **Später weitere Rohstoffe** (Lutz, 19.12.2026): Höhere Stufen kosten nicht nur Grundrohstoffe, sondern auch weitere,
  z. B. verarbeitete Rohstoffe. ❓ Ab welcher Stufe welcher Rohstoff dazukommt, ist noch offen
  (z. B. ab Stufe 5 Stahl, ab Stufe 10 Beton).
- **Produktion steigt auch mit einem Faktor** (Lutz, 19.12.2026), aber etwas weniger stark als die Kosten. So wird
  jeder Ausbau etwas teurer im Verhältnis zu dem, was er bringt.
- ❓ **Prüfregel „Amortisation“:** Wie lange dauert es, bis eine Stufe ihre Kosten durch die Mehrproduktion wieder
  eingebracht hat? Weil die Kosten schneller steigen als die Produktion, dauert das bei hohen Stufen länger. Mit
  dieser Zahl kann man prüfen, ob die Werte zusammenpassen.
- **Ziel für die Amortisation** (Lutz, 19.12.2026): wenige Stunden am Anfang, höchstens ein paar Tage bei Stufe 20.

❓ Rechenbeispiel, das dieses Ziel erfüllt: Stufe 1 kostet 300 Rohstoffe (z. B. 200 Ferrit + 100 Gestein) und
fördert 200 pro Stunde. Kostenfaktor 1,5, Produktionsfaktor 1,32.

| Stufe | Kosten | Förderung pro Stunde | Hat sich bezahlt nach |
|-------|--------|----------------------|-----------------------|
| 1 | 300 | 200 | – |
| 2 | 450 | 264 | etwa 7 Stunden |
| 5 | 1.519 | 607 | etwa 10 Stunden |
| 10 | 11.533 | 2.433 | etwa 20 Stunden |
| 15 | 87.579 | 9.751 | etwa 37 Stunden |
| 20 | 665.051 | 39.078 | etwa 3 Tage |

Die Zahlen sind nur ein Startpunkt für die Testphase. Pro Gebäude können Grundkosten und Förderung abweichen
(z. B. fördert eine Wasserpumpe mehr, eine Seltene-Erden-Mine weniger).

## Nächste Schritte (Lutz, 19.12.2026)

1. Rohstoffgebäude abschließen: einen Plan entwerfen, wie die Baukosten berechnet werden.
2. Kachel-Aufteilung besprechen: Startfläche um die **Arche** (so soll die Landekapsel heißen), wie die bebaubare
   Fläche wächst, wie groß der Startplanet ist, wie viele Kontinente es gibt, weitere Siedlungen auf dem
   Landekontinent und Hinterlassenschaften alter Zivilisationen. (Gehört zu den Themen #35 und #39.)
   → Entwurf in `docs/karte.md`.
3. Energie im Detail.
4. Brennstoffverbrauch und Verschmutzung (siehe Thema Umwelt, #36).

## Nebengedanken für später

- **Bevorzugte Nahrungsarten:** Bewohner könnten bestimmte Nahrungsarten bevorzugen (z. B. pflanzlich,
  tierisch). Nur als Gedanke festgehalten, noch nicht entschieden.
- **Währung und Handel:** Soll es geben, aber erst sehr spät im Spiel (zwischen Planeten bzw. Spielern).
  Als Option festgehalten, die noch ausgearbeitet werden muss.
