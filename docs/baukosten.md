# Baukosten, Förderung und Bauzeit der Stufe-0-Gebäude (Entwurf)

> Stand 19.12.2026. **Lutz' Vorschlag, mit Jan abzustimmen. Nichts hiervon ist schon entschieden.**
> Ohne Markierung = Lutz' Regel (aus `docs/rohstoffe.md`, Abschnitte 10–12).
> Mit ❓ = zusätzlicher Vorschlag oder Annahme von Claude.
> Die Gebäude stammen aus `docs/gebaeude.md`. Alle Zahlen sind **Startwerte für die Testphase**.
> Dieselben Werte stehen maschinenlesbar in [`baukosten.json`](baukosten.json), damit Jan sie direkt in ein
> erstes Grundgerüst laden kann.

> **Abgleich mit dem Spiel (25.12.2026, von Claude).** Was gebaut ist, beschreibt `docs/testversion.md`.
> - Gebaut: Die Grundwerte hier und in `baukosten.json` stimmen mit dem Spiel überein (Tabelle `gebaeude_typen`).
> - Ab Stufe 4 kosten Gebäude im Spiel zusätzlich Stahl, teils auch Beton oder Glas. Das ist in den Tabellen hier nicht enthalten.
> - Es zählt der Wert in der Datenbank. Diese Dateien halten nur fest, woher die Zahlen kommen.

## 1. Die Regeln (Lutz)

| Was | Wert |
|-----|------|
| Höchststufe | 20 (später evtl. 30) |
| Grundkosten Stufe 1 | etwa 100–400 pro Rohstoff, zusammen etwa 300 |
| Kosten pro Stufe | *Kosten(Stufe) = Grundkosten × 1,5^(Stufe − 1)* |
| Förderung pro Stufe | *Förderung(Stufe) = Förderung Stufe 1 × 1,32^(Stufe − 1)* |
| Amortisation | wenige Stunden am Anfang, etwa 3 Tage bei Stufe 20 |
| Bauzeit Stufe 1 | unter einer Minute |
| Bauzeit pro Stufe | Vorstufe × Faktor; Faktor = 1,4 + 0,27 × (1 − 0,8^(Stufe − 1)), steigt erst schnell, flacht dann ab |
| Bauzeit letzte Stufe | etwa 3 Tage |

## 2. Annahmen von Claude ❓

1. **Förderung pro Stunde statt pro Zyklus ❓.** `gebaeude.md` rechnet „pro Zyklus“, dessen Länge noch offen ist.
   Damit die Werte zu Lutz' Rechenbeispiel (Ferritmine: 200 pro Stunde) passen, ist hier **1 Zyklus = 3 Minuten**,
   also 20 Zyklen pro Stunde. Aus „10 Ferrit pro Zyklus“ werden 200 Ferrit pro Stunde. Die Verhältnisse zwischen
   den Gebäuden bleiben genau wie in `gebaeude.md`.
2. **Bauzeit Stufe 1 = 35 Sekunden ❓** für alle Gebäude. Mit der Formel oben ergibt das für Stufe 20 genau
   etwa 3 Tage. (Mit 30 Sekunden wären es nur etwa 2,6 Tage; das Beispiel in `rohstoffe.md` hat großzügig gerundet.)
3. **Energiebedarf, Brennstoff und Bewohner steigen mit demselben Faktor 1,32 ❓** wie die
   Förderung. So bleibt das Gleichgewicht aus dem Startkolonie-Beispiel in `gebaeude.md` auf jeder Stufe erhalten:
   Eine Mine auf Stufe 10 braucht auch ein Kraftwerk auf ungefähr Stufe 10.
   **Arbeitskräfte steigen langsamer** (Lutz, 19.12.2026), ❓ z. B. mit Faktor 1,2. Dann ist Ausbauen etwas
   attraktiver als Neubauen, und die Bewohner reichen für mehr Gebäude.
4. **Lagerplatz steigt mit 1,5 ❓**, also genauso schnell wie die Kosten. Sonst passt irgendwann eine einzige
   Ausbaustufe nicht mehr ins Lager (Lager Stufe 20: etwa 1,1 Millionen Platz, Mine Stufe 20 kostet etwa 665.000).
5. **Kraftwerke, Lager und Wohngebäude haben keine Amortisation**, weil sie nichts fördern. Bei ihnen zählt nur,
   dass sie die anderen Gebäude am Laufen halten.
6. **Amortisation rechnet alle Rohstoffe zusammen ❓** (1 Ferrit = 1 Gestein = 1 Wasser). Das ist grob, reicht aber
   als Prüfregel. Darum amortisiert sich die Wasserpumpe schneller: Sie fördert viel von einem billigen Rohstoff.
7. **Alle Stufe-0-Gebäude kosten nur Ferrit, Gestein und Quarzit ❓** (wie in `gebaeude.md` vorgeschlagen).
   Ab welcher Stufe Stahl, Beton usw. dazukommen, ist noch offen (siehe Abschnitt 5).
8. **Die Arche** (Landekapsel) wird nicht gebaut und hat hier noch keine Kosten. Sie wird aber ausbaubar sein
   (siehe Abschnitt 6, Punkt 6); ihre Ausbaukosten kommen später dazu.

## 3. Überblick Stufe 1

| Gebäude | Grundkosten Stufe 1 ❓ | Wirkung Stufe 1 | Energie | Arbeitskräfte |
|---------|-----------------------|-----------------|---------|---------------|
| Ferritmine | 200 Ferrit, 100 Gestein | 200 Ferrit/Std. | −50 | 8 |
| Quarzitbohrer | 150 Ferrit, 100 Gestein | 160 Quarzit/Std. | −40 | 6 |
| Steinbruch | 300 Ferrit, 150 Gestein | 300 Gestein/Std. | −20 | 6 |
| Wasserpumpe | 200 Ferrit, 100 Quarzit, 100 Gestein | 600 Wasser/Std. | −20 | 3 |
| Kohlemine | 250 Ferrit, 100 Gestein | 200 Kohle/Std. | −30 | 6 |
| Treibhaus | 150 Ferrit, 200 Quarzit, 100 Gestein | 400 Nahrung/Std., braucht 100 Wasser/Std. | −20 | 4 |
| Kohlekraftwerk | 400 Ferrit, 300 Gestein, 100 Quarzit | +150 Energie, braucht 100 Kohle/Std. | +150 | 5 |
| Windrad | 200 Ferrit, 100 Quarzit | +40 Energie | +40 | 1 |
| Wohngebäude | 100 Ferrit, 200 Gestein | 10 Bewohner | −10 | – |
| Lager | 250 Ferrit, 150 Gestein | +500 Lagerplatz | −5 | 1 |

Warum so ❓: Die Fördergebäude kosten etwa das 1,5-Fache ihrer Stundenförderung. Dann hat sich Stufe 2 nach etwa
7 Stunden bezahlt, genau wie in Lutz' Beispiel. Das Windrad ist pro Energie etwas teurer als das Kohlekraftwerk,
braucht dafür aber keine Kohle und verschmutzt nicht. Treibhaus und Wasserpumpe brauchen Quarzit (für Glas und
Leitungen), damit Quarzit von Anfang an gebraucht wird.

## 4. Werte pro Gebäude für die Stufen 1, 5, 10, 15 und 20

Die Kosten stehen für jeden Rohstoff einzeln (Lutz, 19.12.2026). Jeder Rohstoff steigt mit demselben Faktor 1,5.
„Bauzeit“ = so lange dauert der Ausbau auf diese Stufe. „Hat sich bezahlt nach“ = Kosten dieser Stufe geteilt durch
die Mehrförderung gegenüber der Stufe davor.

### Ferritmine

Grundkosten Stufe 1: 200 Ferrit, 100 Gestein (zusammen 300)  
Stufe 1: erzeugt 200 Ferrit/Std., braucht 50 Energie, 8 Arbeitskräfte

| Stufe | Ferrit | Gestein | Förderung pro Std. | Energiebedarf | Bauzeit | Hat sich bezahlt nach |
|---|---|---|---|---|---|---|
| 1 | 200 | 100 | 200 Ferrit | 50 | 35 Sek. | – |
| 5 | 1.012 | 506 | 607 Ferrit | 152 | 3 Min. | 10,3 Std. |
| 10 | 7.689 | 3.844 | 2.433 Ferrit | 608 | 28 Min. | 19,6 Std. |
| 15 | 58.386 | 29.193 | 9.751 Ferrit | 2.438 | 5,7 Std. | 37 Std. |
| 20 | 443.368 | 221.684 | 39.078 Ferrit | 9.770 | 3,0 Tage | 2,9 Tage |

### Quarzitbohrer

Grundkosten Stufe 1: 150 Ferrit, 100 Gestein (zusammen 250)  
Stufe 1: erzeugt 160 Quarzit/Std., braucht 40 Energie, 6 Arbeitskräfte

| Stufe | Ferrit | Gestein | Förderung pro Std. | Energiebedarf | Bauzeit | Hat sich bezahlt nach |
|---|---|---|---|---|---|---|
| 1 | 150 | 100 | 160 Quarzit | 40 | 35 Sek. | – |
| 5 | 759 | 506 | 486 Quarzit | 121 | 3 Min. | 10,7 Std. |
| 10 | 5.767 | 3.844 | 1.947 Quarzit | 487 | 28 Min. | 20,4 Std. |
| 15 | 43.789 | 29.193 | 7.801 Quarzit | 1.950 | 5,7 Std. | 38,6 Std. |
| 20 | 332.526 | 221.684 | 31.263 Quarzit | 7.816 | 3,0 Tage | 3,0 Tage |

### Steinbruch

Grundkosten Stufe 1: 300 Ferrit, 150 Gestein (zusammen 450)  
Stufe 1: erzeugt 300 Gestein/Std., braucht 20 Energie, 6 Arbeitskräfte

| Stufe | Ferrit | Gestein | Förderung pro Std. | Energiebedarf | Bauzeit | Hat sich bezahlt nach |
|---|---|---|---|---|---|---|
| 1 | 300 | 150 | 300 Gestein | 20 | 35 Sek. | – |
| 5 | 1.519 | 759 | 911 Gestein | 61 | 3 Min. | 10,3 Std. |
| 10 | 11.533 | 5.767 | 3.650 Gestein | 243 | 28 Min. | 19,6 Std. |
| 15 | 87.579 | 43.789 | 14.627 Gestein | 975 | 5,7 Std. | 37 Std. |
| 20 | 665.051 | 332.526 | 58.617 Gestein | 3.908 | 3,0 Tage | 2,9 Tage |

### Wasserpumpe

Grundkosten Stufe 1: 200 Ferrit, 100 Quarzit, 100 Gestein (zusammen 400)  
Stufe 1: erzeugt 600 Wasser/Std., braucht 20 Energie, 3 Arbeitskräfte

| Stufe | Ferrit | Quarzit | Gestein | Förderung pro Std. | Energiebedarf | Bauzeit | Hat sich bezahlt nach |
|---|---|---|---|---|---|---|---|
| 1 | 200 | 100 | 100 | 600 Wasser | 20 | 35 Sek. | – |
| 5 | 1.012 | 506 | 506 | 1.822 Wasser | 61 | 3 Min. | 4,6 Std. |
| 10 | 7.689 | 3.844 | 3.844 | 7.300 Wasser | 243 | 28 Min. | 8,7 Std. |
| 15 | 58.386 | 29.193 | 29.193 | 29.254 Wasser | 975 | 5,7 Std. | 16,5 Std. |
| 20 | 443.368 | 221.684 | 221.684 | 117.235 Wasser | 3.908 | 3,0 Tage | 31,2 Std. |

### Kohlemine

Grundkosten Stufe 1: 250 Ferrit, 100 Gestein (zusammen 350)  
Stufe 1: erzeugt 200 Kohle/Std., braucht 30 Energie, 6 Arbeitskräfte

| Stufe | Ferrit | Gestein | Förderung pro Std. | Energiebedarf | Bauzeit | Hat sich bezahlt nach |
|---|---|---|---|---|---|---|
| 1 | 250 | 100 | 200 Kohle | 30 | 35 Sek. | – |
| 5 | 1.266 | 506 | 607 Kohle | 91 | 3 Min. | 12 Std. |
| 10 | 9.611 | 3.844 | 2.433 Kohle | 365 | 28 Min. | 22,8 Std. |
| 15 | 72.982 | 29.193 | 9.751 Kohle | 1.463 | 5,7 Std. | 43,2 Std. |
| 20 | 554.209 | 221.684 | 39.078 Kohle | 5.862 | 3,0 Tage | 3,4 Tage |

### Treibhaus

Grundkosten Stufe 1: 150 Ferrit, 200 Quarzit, 100 Gestein (zusammen 450)  
Stufe 1: erzeugt 400 Nahrung/Std., verbraucht 100 Wasser/Std., braucht 20 Energie, 4 Arbeitskräfte

| Stufe | Ferrit | Quarzit | Gestein | Förderung pro Std. | Energiebedarf | Bauzeit | Hat sich bezahlt nach |
|---|---|---|---|---|---|---|---|
| 1 | 150 | 200 | 100 | 400 Nahrung | 20 | 35 Sek. | – |
| 5 | 759 | 1.012 | 506 | 1.214 Nahrung | 61 | 3 Min. | 7,7 Std. |
| 10 | 5.767 | 7.689 | 3.844 | 4.867 Nahrung | 243 | 28 Min. | 14,7 Std. |
| 15 | 43.789 | 58.386 | 29.193 | 19.503 Nahrung | 975 | 5,7 Std. | 27,8 Std. |
| 20 | 332.526 | 443.368 | 221.684 | 78.156 Nahrung | 3.908 | 3,0 Tage | 2,2 Tage |

### Kohlekraftwerk

Grundkosten Stufe 1: 400 Ferrit, 300 Gestein, 100 Quarzit (zusammen 800)  
Stufe 1: verbraucht 100 Kohle/Std., liefert 150 Energie, 5 Arbeitskräfte

| Stufe | Ferrit | Gestein | Quarzit | Energie | Brennstoff pro Std. | Bauzeit |
|---|---|---|---|---|---|---|
| 1 | 400 | 300 | 100 | +150 | 100 Kohle | 35 Sek. |
| 5 | 2.025 | 1.519 | 506 | +455 | 304 Kohle | 3 Min. |
| 10 | 15.377 | 11.533 | 3.844 | +1.825 | 1.217 Kohle | 28 Min. |
| 15 | 116.772 | 87.579 | 29.193 | +7.314 | 4.876 Kohle | 5,7 Std. |
| 20 | 886.735 | 665.051 | 221.684 | +29.309 | 19.539 Kohle | 3,0 Tage |

### Windrad

Grundkosten Stufe 1: 200 Ferrit, 100 Quarzit (zusammen 300)  
Stufe 1: liefert 40 Energie, 1 Arbeitskraft

| Stufe | Ferrit | Quarzit | Energie | Brennstoff pro Std. | Bauzeit |
|---|---|---|---|---|---|
| 1 | 200 | 100 | +40 | – | 35 Sek. |
| 5 | 1.012 | 506 | +121 | – | 3 Min. |
| 10 | 7.689 | 3.844 | +487 | – | 28 Min. |
| 15 | 58.386 | 29.193 | +1.950 | – | 5,7 Std. |
| 20 | 443.368 | 221.684 | +7.816 | – | 3,0 Tage |

### Wohngebäude

Grundkosten Stufe 1: 100 Ferrit, 200 Gestein (zusammen 300)  
Stufe 1: braucht 10 Energie, Platz für 10 Bewohner

| Stufe | Ferrit | Gestein | Bewohner | Energiebedarf | Bauzeit |
|---|---|---|---|---|---|
| 1 | 100 | 200 | 10 | 10 | 35 Sek. |
| 5 | 506 | 1.012 | 30 | 30 | 3 Min. |
| 10 | 3.844 | 7.689 | 122 | 122 | 28 Min. |
| 15 | 29.193 | 58.386 | 488 | 488 | 5,7 Std. |
| 20 | 221.684 | 443.368 | 1.954 | 1.954 | 3,0 Tage |

### Lager

Grundkosten Stufe 1: 250 Ferrit, 150 Gestein (zusammen 400)  
Stufe 1: braucht 5 Energie, +500 Lagerplatz, 1 Arbeitskraft

| Stufe | Ferrit | Gestein | Lagerplatz | Energiebedarf | Bauzeit |
|---|---|---|---|---|---|
| 1 | 250 | 150 | 500 | 5 | 35 Sek. |
| 5 | 1.266 | 759 | 2.531 | 15 | 3 Min. |
| 10 | 9.611 | 5.767 | 19.222 | 61 | 28 Min. |
| 15 | 72.982 | 43.789 | 145.965 | 244 | 5,7 Std. |
| 20 | 554.209 | 332.526 | 1.108.419 | 977 | 3,0 Tage |
## 5. Startvorrat in der Arche

Lutz' Regel: Der Startvorrat reicht, um Lager, Wohngebäude und die Gebäude für die Grundrohstoffe etwa
**zweimal** zu bauen. Hier sind ❓ auch Treibhaus, Kohlekraftwerk und Windrad mitgerechnet, weil ohne Energie und
Nahrung nichts läuft.

| Rohstoff | Startvorrat |
|----------|-------------|
| Ferrit | 4.400 |
| Gestein | 2.600 |
| Quarzit | 1.000 |
| Wasser ❓ | 200 |
| Nahrung ❓ | 200 |

❓ Die Arche braucht dann mindestens 5.000 Lagerplatz pro Rohstoff, damit der Vorrat hineinpasst.

## 6. Offene Fragen und Lutz' Antworten

Lutz' Sicht vom 19.12.2026, **noch mit Jan abzustimmen**.

1. **Grundkosten pro Gebäude:** Können vorerst so bleiben.
2. **Ab wann kosten Gebäude verarbeitete Rohstoffe?** Das hängt davon ab, ab welcher Stufe die passenden Gebäude
   freigeschaltet werden. Beispiel: Ferritmine Stufe 3 schaltet das Stahlwerk frei, dann braucht die Ferritmine
   ab Stufe 4 auch Stahl, in geringen Mengen. Genauso für die anderen Rohstoffe.
   ❓ Die genauen Freischaltungen und Mengen legen wir fest, wenn die Stufe-1-Gebäude ausgearbeitet werden.
3. **Wie lang ist ein Zyklus?** Bespricht Lutz mit Jan vor der ersten Testversion am Montag.
   Bis dahin gilt hier die Annahme 3 Minuten ❓.
4. **Arbeitskräfte:** Lieber etwas langsamer steigern als die Förderung. ❓ Vorschlag: Faktor 1,2 statt 1,32
   (in `baukosten.json` schon so eingetragen).
5. **Bauzeiten:** Manche Gebäude werden auf jeden Fall unterschiedlich lange brauchen. Welche und wie viel,
   stimmen Lutz und Jan noch ab. Bis dahin haben alle 35 Sekunden für Stufe 1 ❓.
6. **Arche ausbauen:** Ja, auf jeden Fall. Der Ausbau der Arche
   - erweitert bis zu einer bestimmten Stufe die bebaubaren Kacheln (wie bei der Kachel-Aufteilung besprochen),
   - ist Voraussetzung für weitere Gebäude,
   - und für den Bau weiterer Siedlungen, Forschung usw.

   ❓ Kosten, Bauzeit und welche Arche-Stufe was freischaltet, kommen in einem nächsten Schritt.

## Umfang der Testversion (Montag)

Lutz' Vorschlag, mit Jan abzustimmen. **Nur eine Minimalversion**, um das Zusammenspiel einmal zu testen.
Keine Details, damit wir sparsam bleiben (auch mit Tokens).

- **Drin:** Arche mit Startvorrat, Kachelfeld (siehe `docs/karte.md`), die Rohstoffgebäude, Wohngebäude und Lager.
  ❓ Dazu Kohlekraftwerk und Windrad, weil die Rohstoffgebäude Energie brauchen.
- **Noch nicht drin:** Umwelt, Forschung, Arche-Ausbau, verarbeitete Rohstoffe, Grafik-Details.
- **Zeitbeschleuniger** (Lutz, 19.12.2026): Für einen Schnelldurchlauf kann man die Zeit manuell beschleunigen.
  ❓ Vorschlag: Umschalter mit 1×, 10× und 100×. Bauzeiten werden durch den Faktor geteilt, die Förderung damit
  malgenommen. Steht in `baukosten.json` unter `zeitbeschleuniger`.

## Für das Grundgerüst

`docs/baukosten.json` enthält alle Grundwerte und Faktoren. Ein Spiel rechnet jede Stufe selbst aus:

```
kosten(stufe)    = grundkosten × 1,5  ^ (stufe − 1)
foerderung(stufe) = foerderung  × 1,32 ^ (stufe − 1)
bauzeit(1) = 35 Sekunden
bauzeit(n) = bauzeit(n − 1) × (1,4 + 0,27 × (1 − 0,8 ^ (n − 2)))
```

❓ Wenn Jan das Grundgerüst baut, kann er die Datei z. B. nach `src/` verschieben. Das entscheidet er.
