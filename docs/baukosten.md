# Baukosten, Förderung und Bauzeit der Stufe-0-Gebäude (Entwurf)

> Stand 19.12.2026. **Lutz' Vorschlag, mit Jan abzustimmen. Nichts hiervon ist schon entschieden.**
> Ohne Markierung = Lutz' Regel (aus `docs/rohstoffe.md`, Abschnitte 10–12, PR #41).
> Mit ❓ = zusätzlicher Vorschlag oder Annahme von Claude.
> Die Gebäude stammen aus `docs/gebaeude.md` (PR #32). Alle Zahlen sind **Startwerte für die Testphase**.
> Dieselben Werte stehen maschinenlesbar in [`baukosten.json`](baukosten.json), damit Jan sie direkt in ein
> erstes Grundgerüst laden kann.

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
3. **Energiebedarf, Arbeitskräfte, Brennstoff und Bewohner steigen mit demselben Faktor 1,32 ❓** wie die
   Förderung. So bleibt das Gleichgewicht aus dem Startkolonie-Beispiel in `gebaeude.md` auf jeder Stufe erhalten:
   Eine Mine auf Stufe 10 braucht auch ein Kraftwerk auf ungefähr Stufe 10.
4. **Lagerplatz steigt mit 1,5 ❓**, also genauso schnell wie die Kosten. Sonst passt irgendwann eine einzige
   Ausbaustufe nicht mehr ins Lager (Lager Stufe 20: etwa 1,1 Millionen Platz, Mine Stufe 20 kostet etwa 665.000).
5. **Kraftwerke, Lager und Wohngebäude haben keine Amortisation**, weil sie nichts fördern. Bei ihnen zählt nur,
   dass sie die anderen Gebäude am Laufen halten.
6. **Amortisation rechnet alle Rohstoffe zusammen ❓** (1 Ferrit = 1 Gestein = 1 Wasser). Das ist grob, reicht aber
   als Prüfregel. Darum amortisiert sich die Wasserpumpe schneller: Sie fördert viel von einem billigen Rohstoff.
7. **Alle Stufe-0-Gebäude kosten nur Ferrit, Gestein und Quarzit ❓** (wie in `gebaeude.md` vorgeschlagen).
   Ab welcher Stufe Stahl, Beton usw. dazukommen, ist noch offen (siehe Abschnitt 5).
8. **Die Arche** (Landekapsel) wird nicht gebaut und hat hier keine Kosten. Ob man sie ausbauen kann, ist offen.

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

„Kosten gesamt“ = alle Rohstoffe zusammen. Jeder einzelne Rohstoff steigt mit demselben Faktor 1,5.
„Bauzeit“ = so lange dauert der Ausbau auf diese Stufe. „Hat sich bezahlt nach“ = Kosten dieser Stufe geteilt durch
die Mehrförderung gegenüber der Stufe davor.

### Ferritmine

Grundkosten Stufe 1: 200 Ferrit, 100 Gestein (zusammen 300)  
Stufe 1: erzeugt 200 Ferrit/Std., braucht 50 Energie, 8 Arbeitskräfte

| Stufe | Kosten gesamt | Förderung pro Std. | Energiebedarf | Bauzeit | Hat sich bezahlt nach |
|---|---|---|---|---|---|
| 1 | 300 | 200 Ferrit | 50 | 35 Sek. | – |
| 5 | 1.519 | 607 Ferrit | 152 | 3 Min. | 10,3 Std. |
| 10 | 11.533 | 2.433 Ferrit | 608 | 28 Min. | 19,6 Std. |
| 15 | 87.579 | 9.751 Ferrit | 2.438 | 5,7 Std. | 37 Std. |
| 20 | 665.051 | 39.078 Ferrit | 9.770 | 3,0 Tage | 2,9 Tage |

### Quarzitbohrer

Grundkosten Stufe 1: 150 Ferrit, 100 Gestein (zusammen 250)  
Stufe 1: erzeugt 160 Quarzit/Std., braucht 40 Energie, 6 Arbeitskräfte

| Stufe | Kosten gesamt | Förderung pro Std. | Energiebedarf | Bauzeit | Hat sich bezahlt nach |
|---|---|---|---|---|---|
| 1 | 250 | 160 Quarzit | 40 | 35 Sek. | – |
| 5 | 1.266 | 486 Quarzit | 121 | 3 Min. | 10,7 Std. |
| 10 | 9.611 | 1.947 Quarzit | 487 | 28 Min. | 20,4 Std. |
| 15 | 72.982 | 7.801 Quarzit | 1.950 | 5,7 Std. | 38,6 Std. |
| 20 | 554.209 | 31.263 Quarzit | 7.816 | 3,0 Tage | 3,0 Tage |

### Steinbruch

Grundkosten Stufe 1: 300 Ferrit, 150 Gestein (zusammen 450)  
Stufe 1: erzeugt 300 Gestein/Std., braucht 20 Energie, 6 Arbeitskräfte

| Stufe | Kosten gesamt | Förderung pro Std. | Energiebedarf | Bauzeit | Hat sich bezahlt nach |
|---|---|---|---|---|---|
| 1 | 450 | 300 Gestein | 20 | 35 Sek. | – |
| 5 | 2.278 | 911 Gestein | 61 | 3 Min. | 10,3 Std. |
| 10 | 17.300 | 3.650 Gestein | 243 | 28 Min. | 19,6 Std. |
| 15 | 131.368 | 14.627 Gestein | 975 | 5,7 Std. | 37 Std. |
| 20 | 997.577 | 58.617 Gestein | 3.908 | 3,0 Tage | 2,9 Tage |

### Wasserpumpe

Grundkosten Stufe 1: 200 Ferrit, 100 Quarzit, 100 Gestein (zusammen 400)  
Stufe 1: erzeugt 600 Wasser/Std., braucht 20 Energie, 3 Arbeitskräfte

| Stufe | Kosten gesamt | Förderung pro Std. | Energiebedarf | Bauzeit | Hat sich bezahlt nach |
|---|---|---|---|---|---|
| 1 | 400 | 600 Wasser | 20 | 35 Sek. | – |
| 5 | 2.025 | 1.822 Wasser | 61 | 3 Min. | 4,6 Std. |
| 10 | 15.377 | 7.300 Wasser | 243 | 28 Min. | 8,7 Std. |
| 15 | 116.772 | 29.254 Wasser | 975 | 5,7 Std. | 16,5 Std. |
| 20 | 886.735 | 117.235 Wasser | 3.908 | 3,0 Tage | 31,2 Std. |

### Kohlemine

Grundkosten Stufe 1: 250 Ferrit, 100 Gestein (zusammen 350)  
Stufe 1: erzeugt 200 Kohle/Std., braucht 30 Energie, 6 Arbeitskräfte

| Stufe | Kosten gesamt | Förderung pro Std. | Energiebedarf | Bauzeit | Hat sich bezahlt nach |
|---|---|---|---|---|---|
| 1 | 350 | 200 Kohle | 30 | 35 Sek. | – |
| 5 | 1.772 | 607 Kohle | 91 | 3 Min. | 12 Std. |
| 10 | 13.455 | 2.433 Kohle | 365 | 28 Min. | 22,8 Std. |
| 15 | 102.175 | 9.751 Kohle | 1.463 | 5,7 Std. | 43,2 Std. |
| 20 | 775.893 | 39.078 Kohle | 5.862 | 3,0 Tage | 3,4 Tage |

### Treibhaus

Grundkosten Stufe 1: 150 Ferrit, 200 Quarzit, 100 Gestein (zusammen 450)  
Stufe 1: erzeugt 400 Nahrung/Std., verbraucht 100 Wasser/Std., braucht 20 Energie, 4 Arbeitskräfte

| Stufe | Kosten gesamt | Förderung pro Std. | Energiebedarf | Bauzeit | Hat sich bezahlt nach |
|---|---|---|---|---|---|
| 1 | 450 | 400 Nahrung | 20 | 35 Sek. | – |
| 5 | 2.278 | 1.214 Nahrung | 61 | 3 Min. | 7,7 Std. |
| 10 | 17.300 | 4.867 Nahrung | 243 | 28 Min. | 14,7 Std. |
| 15 | 131.368 | 19.503 Nahrung | 975 | 5,7 Std. | 27,8 Std. |
| 20 | 997.577 | 78.156 Nahrung | 3.908 | 3,0 Tage | 2,2 Tage |

### Kohlekraftwerk

Grundkosten Stufe 1: 400 Ferrit, 300 Gestein, 100 Quarzit (zusammen 800)  
Stufe 1: verbraucht 100 Kohle/Std., liefert 150 Energie, 5 Arbeitskräfte

| Stufe | Kosten gesamt | Energie | Brennstoff pro Std. | Bauzeit |
|---|---|---|---|---|
| 1 | 800 | +150 | 100 Kohle | 35 Sek. |
| 5 | 4.050 | +455 | 304 Kohle | 3 Min. |
| 10 | 30.755 | +1.825 | 1.217 Kohle | 28 Min. |
| 15 | 233.543 | +7.314 | 4.876 Kohle | 5,7 Std. |
| 20 | 1.773.470 | +29.309 | 19.539 Kohle | 3,0 Tage |

### Windrad

Grundkosten Stufe 1: 200 Ferrit, 100 Quarzit (zusammen 300)  
Stufe 1: liefert 40 Energie, 1 Arbeitskräfte

| Stufe | Kosten gesamt | Energie | Brennstoff pro Std. | Bauzeit |
|---|---|---|---|---|
| 1 | 300 | +40 | – | 35 Sek. |
| 5 | 1.519 | +121 | – | 3 Min. |
| 10 | 11.533 | +487 | – | 28 Min. |
| 15 | 87.579 | +1.950 | – | 5,7 Std. |
| 20 | 665.051 | +7.816 | – | 3,0 Tage |

### Wohngebäude

Grundkosten Stufe 1: 100 Ferrit, 200 Gestein (zusammen 300)  
Stufe 1: braucht 10 Energie, Platz für 10 Bewohner

| Stufe | Kosten gesamt | Bewohner | Energiebedarf | Bauzeit |
|---|---|---|---|---|
| 1 | 300 | 10 | 10 | 35 Sek. |
| 5 | 1.519 | 30 | 30 | 3 Min. |
| 10 | 11.533 | 122 | 122 | 28 Min. |
| 15 | 87.579 | 488 | 488 | 5,7 Std. |
| 20 | 665.051 | 1.954 | 1.954 | 3,0 Tage |

### Lager

Grundkosten Stufe 1: 250 Ferrit, 150 Gestein (zusammen 400)  
Stufe 1: braucht 5 Energie, +500 Lagerplatz, 1 Arbeitskräfte

| Stufe | Kosten gesamt | Lagerplatz | Energiebedarf | Bauzeit |
|---|---|---|---|---|
| 1 | 400 | 500 | 5 | 35 Sek. |
| 5 | 2.025 | 2.531 | 15 | 3 Min. |
| 10 | 15.377 | 19.222 | 61 | 28 Min. |
| 15 | 116.772 | 145.965 | 244 | 5,7 Std. |
| 20 | 886.735 | 1.108.419 | 977 | 3,0 Tage |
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

## 6. Noch offen

1. Stimmen die Grundkosten pro Gebäude, oder sollen manche Gebäude bewusst teurer oder billiger sein?
2. Ab welcher Stufe kosten Gebäude auch verarbeitete Rohstoffe (z. B. ab Stufe 5 Stahl, ab Stufe 10 Beton)?
   Das geht erst, wenn es die Stufe-1-Gebäude (Stahlwerk usw.) gibt.
3. Wie lang ist ein Zyklus wirklich? (Hier angenommen: 3 Minuten.)
4. Sollen Arbeitskräfte wirklich mit 1,32 steigen, oder langsamer (dann wird Ausbauen attraktiver als Neubauen)?
5. Bauzeit für alle gleich, oder sollen große Gebäude (z. B. Kraftwerk) länger brauchen?
6. Kann man die Arche ausbauen?

## Für das Grundgerüst

`docs/baukosten.json` enthält alle Grundwerte und Faktoren. Ein Spiel rechnet jede Stufe selbst aus:

```
kosten(stufe)    = grundkosten × 1,5  ^ (stufe − 1)
foerderung(stufe) = foerderung  × 1,32 ^ (stufe − 1)
bauzeit(1) = 35 Sekunden
bauzeit(n) = bauzeit(n − 1) × (1,4 + 0,27 × (1 − 0,8 ^ (n − 2)))
```

❓ Wenn Jan das Grundgerüst baut, kann er die Datei z. B. nach `src/` verschieben. Das entscheidet er.
