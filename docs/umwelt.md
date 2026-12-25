# Umwelt und Verschmutzung (Entwurf)

> Stand 18.12.2026. Grundlage: Lutz' Wunsch „von Anfang an ein Konzept für die Umwelt, Verschmutzung ist uns
> wichtig“, dazu `docs/rohstoffe.md` (Abschnitt 9) und `docs/gebaeude.md` (Stufe 0).
> **Nichts hiervon ist schon entschieden.** Das sind Lutz' Gedanken, mit Claude ausgearbeitet, als Vorschlag
> zum gemeinsamen Besprechen mit Jan. Ohne Markierung = Lutz' Vorschlag. Mit ❓ = zusätzlicher Vorschlag von Claude.
> **Alle Zahlen sind nur Platzhalter ❓.** Balancing kommt später.

> **Abgleich mit dem Spiel (25.12.2026, von Claude).** Was gebaut ist, beschreibt `docs/testversion.md`.
> - Gebaut: ein Wert je Siedlung, vier Stufen, Bonus für saubere Siedlungen, Nachteil für Wohngebäude neben Kohlekraftwerken.
> - Noch nicht gebaut: drei Arten von Verschmutzung, Filter, Kläranlage, Reparatur verseuchter Kacheln, Zufriedenheit.
> - **Weicht ab, bitte klären:** Verschmutzung ist im Spiel ein fester Wert wie Energie, laut Konzept soll sie sich ansammeln (Frage 2 am Ende).

## Auf einen Blick

```mermaid
flowchart LR
  Q["🏭 Quellen<br/>Kohle, Gas, Industrie,<br/>Minen, Abwasser"] --> B["☁️ Belastung<br/>Luft · Wasser · Boden ❓"]
  N["🌿 Selbstreinigung<br/>der Natur ❓"] -.senkt.-> B
  G["🛠️ Gegenmittel<br/>Windrad, Abstand,<br/>Filter, Wasseraufbereitung"] -.senkt.-> B
  B --> F1["👥 Bevölkerung<br/>Zufriedenheit, Gesundheit"]
  B --> F2["⛏️ Rohstoffe<br/>teils weniger Ertrag"]
```

| Was | Lutz' Vorschlag | Ausarbeitung ❓ |
|-----|-----------------|-----------------|
| Bedeutung | Umwelt ist ein **wichtiger Faktor**, von Spielbeginn an | Schon in Stufe 0 spürbar, aber im Tutorial noch nicht bedrohlich |
| Verursacher | Kohle, Gas und andere Industrie | Jedes Gebäude hat einen Umweltwert, wie es auch einen Energiebedarf hat |
| Sauber | Wind und Solar | Auch Wasserpumpe, Geothermie, später Fusion |
| Folgen | Schadet der **Bevölkerung** und teils den **Rohstoffen** | Vier Stufen von „sauber“ bis „kritisch“ (siehe 3) |
| Gegenmittel | Später **Wasseraufbereitung** und **Filtersysteme** | Einfache Mittel schon ab Stufe 0, starke ab Stufe 2 |

## 1. Drei Arten von Verschmutzung ❓

Damit Lutz' „teils auch Rohstoffe“ greifbar wird, schlägt Claude drei getrennte Werte vor. Jede Art trifft
etwas anderes, so muss der Spieler genauer hinschauen.

| Art | Entsteht durch | Trifft vor allem |
|-----|----------------|------------------|
| 🌫️ Luft | Kraftwerke (Kohle, Gas), Staub aus Steinbruch und Minen | Bevölkerung: Gesundheit und Zufriedenheit (#13) |
| 💧 Wasser | Abwasser der Wohngebäude, später Fabriken (Stahl, Plastik) | Wasserpumpe (weniger nutzbares Wasser), Bewohner |
| 🟫 Boden | Minen und Abraum (Kohle, Ferrit), später Ölbohrturm | Treibhaus (weniger Nahrung), Vorkommen in der Nähe |

Einfachere Alternative: nur **ein** Verschmutzungswert für alles. Das ist leichter zu verstehen, aber die
Wirkung auf Rohstoffe wäre dann pauschal.

## 2. Wie Verschmutzung entsteht und abgebaut wird ❓

- Jedes Gebäude hat einen **Umweltwert pro Zyklus** (Platzhalter, passt zur Spalte „Umwelt“ in `gebaeude.md`).
- Die Belastung **sammelt sich an** (Skala 0–100 je Art), solange mehr Schmutz entsteht, als die Natur abbaut.
- Die Natur hat eine **Selbstreinigung** pro Zyklus. Sie hängt vom Planeten ab (#17): Der Startplanet in der
  Exozone reinigt gut, eine Wüsten- oder Eiswelt schlecht.
- Dadurch wirkt Verschmutzung **schleichend**: Am Anfang merkt man wenig, aber wer nur auf Kohle setzt,
  bekommt nach einer Weile Probleme. Das unterscheidet sie von Energie, die ein fester Wert ohne Vorrat ist.

### Zwei Ebenen ❓

- **Planet (global):** die drei Werte oben, für die ganze Siedlung.
- **Nachbarschaft (lokal, #12):** Ein Kohlekraftwerk direkt neben einem Wohngebäude senkt dort sofort die
  Zufriedenheit, auch wenn der Planet insgesamt noch sauber ist. So lohnt es sich, Industrie und Wohnen
  auf der Sechseck-Karte (#9) zu trennen.

### Umweltwerte der Stufe-0-Gebäude ❓

| Gebäude | Luft | Wasser | Boden |
|---------|------|--------|-------|
| Kohlekraftwerk | +6 | – | – |
| Kohlemine | +1 | – | +3 |
| Ferritmine | – | – | +2 |
| Steinbruch | +1 | – | – |
| Quarzitbohrer | – | – | +1 |
| Wohngebäude | – | +1 | – |
| Treibhaus | −1 | – | – |
| Wasserpumpe, Windrad, Lager, Landekapsel | – | – | – |
| **Selbstreinigung Startplanet** | **−5** | **−3** | **−3** |

## 3. Folgen: vier Belastungsstufen ❓

| Stufe | Wert | Bevölkerung | Rohstoffe |
|-------|------|-------------|-----------|
| 🟢 Sauber | 0–24 | ❓ kleiner Bonus auf Zufriedenheit | normal |
| 🟡 Belastet | 25–49 | Zufriedenheit sinkt etwas | normal |
| 🟠 Verschmutzt | 50–74 | Gesundheit sinkt, Zufriedenheit deutlich niedriger | betroffene Gebäude −20 % (z. B. Treibhaus bei Boden, Wasserpumpe bei Wasser) |
| 🔴 Kritisch | 75–100 | Krankheiten, Einwohnerzahl sinkt (wie bei Nahrungsmangel) | −50 %, ❓ Kacheln können dauerhaft verseucht werden |

- Weniger Zufriedenheit heißt weniger Produktivität, genau wie bei Energie- und Nahrungsmangel
  (`rohstoffe.md`). So hängt die Umwelt an denselben Stellschrauben wie der Rest.
- Die Forschung **Medizin** (Lutz, siehe `rohstoffe.md`) könnte die Folgen für die Gesundheit abmildern ❓.

## 4. Gegenmittel nach Forschungsstufe

| Stufe | Gegenmittel |
|-------|-------------|
| 0 – Landung | ❓ **Windrad** statt mehr Kohle, **Abstand** zwischen Industrie und Wohnen, **Treibhaus** bindet etwas Luftschmutz |
| 1 – Grundindustrie | ❓ **Gaskraftwerk** (sauberer als Kohle, aber nicht sauber), ❓ einfache **Kläranlage** gegen Abwasser |
| 2 – Erweiterte Förderung | **Filtersysteme** (Ausbau für Kraftwerke und Fabriken, z. B. −50 % Luft ❓), **Wasseraufbereitung**, Solaranlage, Geothermie |
| 3 – Hochtechnologie | ❓ **Bodensanierung** für verseuchte Kacheln, ❓ Recycling senkt den Schmutz der Fabriken |
| 4 – Spätes Spiel | Fusionskraftwerk: viel Energie, sauber |

- Filter und Wasseraufbereitung sind Lutz' Vorschlag. Die Einordnung in Stufe 2 passt zum Gebäude-Forschungsbaum
  in `gebaeude.md` ❓.
- ❓ Gegenmittel kosten selbst Energie und Arbeitskräfte. Sauber zu bleiben ist also eine echte Entscheidung,
  kein Selbstläufer.

## 5. Beispiel: die Startkolonie aus `gebaeude.md` ❓

1 Kohlekraftwerk, 2 Windräder, je eine Mine/Bohrer/Steinbruch/Pumpe, 1 Treibhaus, 4 Wohngebäude:

| Art | Entsteht | Selbstreinigung | Pro Zyklus |
|-----|----------|-----------------|------------|
| Luft | 6 + 1 + 1 − 1 = 7 | −5 | +2 → nach ~12 Zyklen „belastet“ |
| Wasser | 4 × 1 = 4 | −3 | +1 → nach ~25 Zyklen „belastet“ |
| Boden | 3 + 2 + 1 = 6 | −3 | +3 → nach ~8 Zyklen „belastet“ |

Wer für mehr Energie ein zweites Kohlekraftwerk baut, verschmutzt die Luft mit +8 pro Zyklus viermal so schnell.
Mit Windrädern bleibt es bei +2, dafür braucht man mehr Platz und Baumaterial. So lernt der Spieler
schon im Tutorial (#28): Kohle ist billig, aber hat einen Preis.

## 6. Später denkbar ❓ (nur festgehalten)

- **Umwelt-Ereignisse** (#21): Smog, saurer Regen, Wasserknappheit, wenn die Belastung lange hoch ist.
- **Anzeige:** eine Umwelt-Ansicht auf der Karte, die verschmutzte Kacheln einfärbt.
- **Mehrspieler** (#22): Verschmutzung auf einem geteilten Planeten trifft auch die Nachbarn.

## Noch offen (Fragen an Lutz und Jan)

1. ~~Drei Arten oder ein Wert?~~ → Lutz (20.12.2026): Für die Testversion ein einziger Wert, die drei Arten
   (Luft, Wasser, Boden) kommen später.
2. ~~Ansammeln oder fester Wert?~~ → Lutz (20.12.2026): Verschmutzung sammelt sich langsam an, und die Natur baut
   einen Teil davon von selbst wieder ab, wie in der Realität.
3. ~~Dauerhaft verseucht?~~ → Lutz (20.12.2026): Nein, alles lässt sich reparieren. Je stärker die Verschmutzung
   bzw. Verseuchung, desto teurer und zeitaufwändiger ist die Reparatur.
4. ~~Frühe Gegenmittel?~~ → Lutz (20.12.2026): Ja. Am Anfang wird Kohle wahrscheinlich stark genutzt, aber schon
   die Platzierung ist wichtig (Kohlekraftwerk weit weg von Wohngebäuden). Wer früh auf umweltschonende
   Alternativen wie Windräder setzt, hat auf lange Sicht einen Vorteil. Richtige Filter und Kläranlagen erst ab Stufe 2.
6. **Umweltsystem mit Zahlen fehlt noch** (Thema #36, noch nicht ausgearbeitet): Verschmutzung pro Gebäude,
   Abbaurate durch die Natur, Schwellen für die Folgen und Kosten der Reparatur. Für die erste Testversion nicht nötig.
5. ~~Bonus für saubere Umwelt?~~ → Lutz (20.12.2026): Ja, auf jeden Fall, ein Bonus auf die Zufriedenheit.
