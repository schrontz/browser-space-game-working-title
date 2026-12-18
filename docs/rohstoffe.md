# Rohstoffsystem (Entwurf)

> Stand 18.12.2026. Grundlage: Lutz' Beschreibung im Thread „Rohstoffsystem ausarbeiten“.
> Was Lutz festgelegt hat, steht ohne Markierung. Alles mit ❓ ist ein Vorschlag von Claude und muss
> mit Jan besprochen werden. Soll später den Abschnitt „Rohstoffe“ in `docs/konzept.md` und Issue #16 ersetzen.

## Überblick: drei Stufen

| Stufe | Was | Beispiele | Lagerbar? |
|-------|-----|-----------|-----------|
| 1. Energie | Fester Wert, der erzeugt und von Gebäuden verbraucht wird | Strom aus Kohle, Gas, Wind, Solar, Geothermie | Nein |
| 2. Grundrohstoffe | Werden von Fördergebäuden abgebaut oder angebaut | Ferrit, Quarz, Wasser, Kohle, Gas, Nahrung, Gestein, Seltene Erden, Sauerstoff, Deuterium | Ja |
| 3. Verarbeitete Rohstoffe | Entstehen in Fabriken aus Energie und/oder Grundrohstoffen | Plasma, Plastik, Stahl, Legierungen, Glas, Silizium, Beton, Treibstoff | Ja |

## 1. Energie

- Energie ist **kein Vorrat**, sondern eine feste Menge: Die Kraftwerke erzeugen z. B. 500 Energie,
  und alle Gebäude zusammen dürfen höchstens so viel verbrauchen.
- **Jedes Gebäude hat einen Energiebedarf.** Wohngebäude brauchen wenig, Rohstoff-Gebäude mehr.
- **Quellen:** Kohle, Gas, Wind, Solar, Geothermie.
- **Kohle und Gas sind Grundrohstoffe**, die erst abgebaut werden müssen. Erst im passenden Kraftwerkstyp
  (Kohlekraftwerk, Gaskraftwerk) werden sie zu Energie verarbeitet.
- **Zu wenig Energie:** Die Gebäude laufen langsamer, und die Zufriedenheit der Bewohner sinkt.
  ❓ Vorschlag für „langsamer“: anteilig, also bei 80 % Deckung → 80 % Leistung.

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

## 2. Grundrohstoffe

| Rohstoff | Wofür (Vorschlag ❓) | Gewonnen durch |
|----------|---------------------|----------------|
| Ferrit | Baumetall, für fast alle Gebäude und Schiffe | Ferritmine |
| Quarz | Elektronik, Forschung, Solarzellen | Quarzbohrer |
| Wasser | Bewohner, Kühlung, Herstellung von Plasma | Wasserpumpe / Eisförderung |
| Kohle | Brennstoff für Kohlekraftwerke | Kohlemine |
| Gas | Brennstoff für Gaskraftwerke, ❓ Ausgangsstoff für Plastik | Gasförderung |
| Nahrung | Versorgung der Bewohner | Treibhaus (❓ weitere Gebäude) |
| Gestein | Billiger Massenrohstoff für den Bau | ❓ Steinbruch |
| Seltene Erden | Knapp, nur an bestimmten Orten; für Hightech und spätere Forschung | ❓ Spezialmine auf besonderen Kacheln (#14) |
| Sauerstoff | Atemluft; Wohngebäude brauchen ihn | Gewonnen aus Wasser oder Pflanzen (❓ Elektrolyseanlage, Treibhaus) |
| Deuterium | Brennstoff für ein starkes Kraftwerk später im Spiel (Fusion) | Erst spät im Forschungsbaum abbaubar |

- Die Fördergebäude brauchen Energie (siehe oben).
- **Nahrung** ist ein wichtiger Grundrohstoff und wird z. B. in Treibhäusern gewonnen.

## 3. Verarbeitete Rohstoffe

| Rohstoff | Hergestellt aus (Vorschlag ❓) | Wofür (Vorschlag ❓) |
|----------|-------------------------------|---------------------|
| Plasma | Energie (Lutz), ❓ plus Wasser | Hochtechnologie, ❓ Ausgangsstoff für Treibstoff |
| Plastik | ❓ Gas + Energie | Wohngebäude, Einrichtung, leichte Bauteile |
| Stahl | ❓ Ferrit + Kohle | Tragende Bauteile, größere Gebäude |
| Legierungen | ❓ Stahl oder Ferrit + Seltene Erden | Schiffsrümpfe, Hightech-Gebäude, Ausbaustufen |
| Glas | ❓ Quarz (+ Energie) | Treibhäuser, Solarzellen, Kuppeln |
| Silizium | ❓ Quarz (+ Energie) | Elektronik, Computer, Forschung |
| Beton | ❓ Gestein + Wasser | Fundamente, Massenbau, Wohngebäude |
| Treibstoff | ❓ Gas oder Plasma | Raumschiffe und Flotten |

- **Idee ❓: Plasma als „Energiespeicher“.** Weil Energie nicht lagerbar ist, wird überschüssige Energie
  in Plasma umgewandelt und so haltbar gemacht. Dann hat ein Energieüberschuss immer einen Nutzen.

## Entschieden (Lutz, 18.12.2026)

- Kohle und Gas sind Grundrohstoffe, die abgebaut und im Kraftwerk zu Energie verarbeitet werden.
- Bei zu wenig Energie laufen Gebäude langsamer und die Zufriedenheit der Bewohner sinkt.
- Nahrung ist ein Grundrohstoff, gewonnen z. B. über Treibhäuser.
- Weitere Grundrohstoffe: Gestein, Seltene Erden, Sauerstoff und Deuterium. Deuterium kann man erst spät
  im Forschungsbaum abbauen.
- Verarbeitete Rohstoffe: Plasma, Plastik, Stahl, Legierungen, Glas, Silizium, Beton, Treibstoff.
- **Medizin ist kein Rohstoff**, sondern eine Forschung im Forschungsbaum, die die Zufriedenheit der
  Bevölkerung dauerhaft erhöht.
- Bei Nahrungsmangel sinkt die Zufriedenheit der Bevölkerung und damit die Produktivität.
  Im schlimmsten Fall geht die Einwohnerzahl zurück.

## Noch offen

1. Heißt es **Quarz** oder **Quarzit** (im ersten Entwurf stand Quarzit)?
2. Plasma war im ersten Entwurf ein Grundrohstoff. Ist es jetzt nur noch verarbeitet? (So verstanden.)
3. Stimmen die vorgeschlagenen „Rezepte“ der verarbeiteten Rohstoffe (Tabelle oben)?
4. Wie stark sinkt die Zufriedenheit bei Energiemangel, und was bewirkt das (#13)?
5. Brauchen Wohngebäude neben Energie auch Wasser? Wie viel Nahrung braucht ein Bewohner?
6. Gibt es Lager-Obergrenzen (Lagerhallen) für die lagerbaren Rohstoffe?

## Nebengedanken für später

- **Bevorzugte Nahrungsarten:** Bewohner könnten bestimmte Nahrungsarten bevorzugen (z. B. pflanzlich,
  tierisch). Nur als Gedanke festgehalten, noch nicht entschieden.
