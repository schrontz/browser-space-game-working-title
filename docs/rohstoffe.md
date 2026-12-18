# Rohstoffsystem (Entwurf)

> Stand 18.12.2026. Grundlage: Lutz' Beschreibung im Thread „Rohstoffsystem ausarbeiten“.
> Was Lutz festgelegt hat, steht ohne Markierung. Alles mit ❓ ist ein Vorschlag von Claude und muss
> mit Jan besprochen werden. Soll später den Abschnitt „Rohstoffe“ in `docs/konzept.md` und Issue #16 ersetzen.

## Überblick: drei Stufen

| Stufe | Was | Beispiele | Lagerbar? |
|-------|-----|-----------|-----------|
| 1. Energie | Fester Wert, der erzeugt und von Gebäuden verbraucht wird | Strom aus Kohle, Gas, Wind, Solar, Geothermie | Nein |
| 2. Grundrohstoffe | Werden von Fördergebäuden abgebaut | Ferrit, Quarz, Wasser | Ja |
| 3. Verarbeitete Rohstoffe | Entstehen in Fabriken aus Energie und/oder Grundrohstoffen | Plasma, Plastik, Legierungen | Ja |

## 1. Energie

- Energie ist **kein Vorrat**, sondern eine feste Menge: Die Kraftwerke erzeugen z. B. 500 Energie,
  und alle Gebäude zusammen dürfen höchstens so viel verbrauchen.
- **Jedes Gebäude hat einen Energiebedarf.** Wohngebäude brauchen wenig, Rohstoff-Gebäude mehr.
- **Quellen:** Kohle, Gas, Wind, Solar, Geothermie.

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
    Wechselwirkungen, #12). ❓ Verbrauchen sie laufend Brennstoff?
  - Wind und Solar: sauber, aber wenig Energie pro Kachel; abhängig vom Planeten (Wüste = viel Sonne).
  - Geothermie: viel und sauber, aber nur auf besonderen Kacheln (#14) oder Vulkanwelten (#17).
- **Zu wenig Energie:** Alle Gebäude arbeiten anteilig langsamer (bei 80 % Deckung → 80 % Leistung).
  Alternative: Man legt selbst fest, welche Gebäude zuerst abgeschaltet werden.

## 2. Grundrohstoffe

| Rohstoff | Wofür (Vorschlag ❓) | Gewonnen durch |
|----------|---------------------|----------------|
| Ferrit | Baumetall, für fast alle Gebäude und Schiffe | Ferritmine |
| Quarz | Elektronik, Forschung, Solarzellen | Quarzbohrer |
| Wasser | Bewohner, Kühlung, Herstellung von Plasma | Wasserpumpe / Eisförderung |

- Die Fördergebäude brauchen Energie (siehe oben).

## 3. Verarbeitete Rohstoffe

| Rohstoff | Hergestellt aus (Vorschlag ❓) | Wofür (Vorschlag ❓) |
|----------|-------------------------------|---------------------|
| Plasma | Energie (Lutz), ❓ plus Wasser | Treibstoff für Flotten, Hochtechnologie |
| Plastik | ❓ Gas + Energie | Wohngebäude, Einrichtung, leichte Bauteile |
| Legierungen | ❓ Ferrit + Quarz + Energie | Größere Gebäude, Schiffsrümpfe, Ausbaustufen |

- **Idee ❓: Plasma als „Energiespeicher“.** Weil Energie nicht lagerbar ist, wird überschüssige Energie
  in Plasma umgewandelt und so haltbar gemacht. Dann hat ein Energieüberschuss immer einen Nutzen.

## Noch offen

1. Sind Kohle und Gas **eigene Grundrohstoffe**, die man erst fördern muss, oder nur die Art des Kraftwerks?
2. Heißt es **Quarz** oder **Quarzit** (im ersten Entwurf stand Quarzit)?
3. Plasma war im ersten Entwurf ein Grundrohstoff. Ist es jetzt nur noch verarbeitet? (So verstanden.)
4. Was passiert bei zu wenig Energie: alles langsamer oder gezieltes Abschalten?
5. Woraus werden Plastik und Legierungen hergestellt?
6. Gibt es weitere Rohstoffe, z. B. **Nahrung** für die Bewohner (#13)?
7. Brauchen Wohngebäude neben Energie auch Wasser (und Nahrung)?
8. Gibt es Lager-Obergrenzen (Lagerhallen) für die lagerbaren Rohstoffe?
