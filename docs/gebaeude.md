# Gebäude-Forschungsbaum (Entwurf)

**Teil 1: Stufe 0 – Landung.** Weitere Stufen folgen als eigene Teile.

> Stand 18.12.2026. Grundlage: `docs/rohstoffe.md` (Rohstoff-Forschungsbaum, Energie, Lager, Bevölkerung, Umwelt).
> **Nichts hiervon ist schon entschieden.** Das sind Lutz' Gedanken, mit Claude ausgearbeitet, als Vorschlag
> zum gemeinsamen Besprechen mit Jan. Ohne Markierung = Lutz' Vorschlag. Mit ❓ = zusätzlicher Vorschlag von Claude.
> **Alle Zahlen sind nur Platzhalter ❓**, damit man das Zusammenspiel sieht. Balancing kommt später.
> Die Gebäudenamen findet Lutz unter Vorbehalt gut so.

> **Abgleich mit dem Spiel (25.12.2026, von Claude).** Was gebaut ist, beschreibt `docs/testversion.md`.
> - Gebaut: Stufe 0, Stufe 1 und Stufe 2 ohne Filter und Wasseraufbereitung, aus Stufe 3 die Raffinerie.
> - Noch nicht gebaut: der Rest von Stufe 3 und Stufe 4.
> - Die Landekapsel heißt inzwischen **Arche**.

## Überblick: der Gebäude-Forschungsbaum

Pfeil = „schaltet frei“. Blau = Stufe 0 (Teil 1, Lutz' Vorschlag). Gestrichelt = spätere Stufen, nur grober Vorschlag ❓.
Welches Gebäude genau welches freischaltet, ist für die Stufen 1–4 noch ein Platzhalter.

```mermaid
flowchart LR
  subgraph S0["Stufe 0 – Landung (Teil 1)"]
    direction TB
    LK["🚀 Landekapsel<br/>Startvorrat + erstes Lager"]
    WG["🏠 Wohngebäude"]
    LA["📦 Lager"]
    WR["🌬️ Windrad"]
    KM["⚫ Kohlemine"]
    KK["🏭 Kohlekraftwerk"]
    FM["⛏️ Ferritmine"]
    QB["💎 Quarzitbohrer"]
    SB["🪨 Steinbruch"]
    WP["💧 Wasserpumpe"]
    TH["🌱 Treibhaus"]
  end
  subgraph S1["Stufe 1 – Grundindustrie ❓"]
    direction TB
    SW["Stahlwerk"]
    BW["Betonwerk"]
    GH["Glashütte"]
    GF["Gasförderung"]
    GK["Gaskraftwerk"]
  end
  subgraph S2["Stufe 2 – Erweiterte Förderung ❓"]
    direction TB
    SE["Seltene-Erden-Mine"]
    OB["Ölbohrturm"]
    KW["Kunststoffwerk"]
    SS["Siliziumschmelze"]
    SO["Solaranlage"]
    GT["Geothermiekraftwerk"]
    FI["Filter / Wasseraufbereitung"]
  end
  subgraph S3["Stufe 3 – Hochtechnologie ❓"]
    direction TB
    PW["Plasmawandler"]
    RA["Treibstoff-Raffinerie<br/>→ Raumfahrt"]
    SA["Sauerstoffanlage<br/>für andere Planeten"]
    LS["Legierungsschmiede"]
  end
  subgraph S4["Stufe 4 – Spätes Spiel ❓"]
    direction TB
    DF["Deuteriumförderung"]
    FK["Fusionskraftwerk"]
  end
  LK --> WG & LA & WR & KM & FM & QB & SB & WP
  KM --> KK
  WP --> TH
  FM --> SW
  SB --> BW
  QB --> GH
  KK --> GF
  GF --> GK
  SW --> SE
  GF --> OB
  OB --> KW
  GH --> SS
  SS --> SO
  BW --> GT
  WP --> FI
  SE --> LS
  GK --> PW
  PW --> RA
  PW --> SA
  RA --> DF
  DF --> FK
  classDef s0 fill:#dbeafe,stroke:#1d4ed8,color:#0f172a
  classDef later fill:#f8fafc,stroke:#64748b,stroke-dasharray:4 3,color:#334155
  class LK,WG,LA,FM,QB,SB,WP,KM,TH,KK,WR s0
  class SW,BW,GH,GF,GK,OB,SE,KW,SS,SO,GT,FI,LS,PW,RA,SA,DF,FK later
```

## Stufe 0 – Landung

Lutz: Für Stufe 0 braucht es Gebäude für **Ferrit, Quarzit, Gestein, Wasser, Kohle, Nahrung** und **Energie**
(Kohlekraftwerk, Windrad). **Sauerstoff** braucht auf dem Startplanet kein Gebäude; Sauerstoffgewinnung kommt
erst in Stufe 3 (Hochtechnologie), wenn man andere Planeten besiedelt.

### Fördergebäude und Kraftwerke

Werte pro Zyklus ❓. Wie lang ein Zyklus ist und wie Zeit im Spiel läuft, klären Lutz und Jan als eigenes Thema.

| Gebäude | Erzeugt | Verbraucht laufend | Energie | Arbeitskräfte ❓ | Umwelt ❓ |
|---------|---------|--------------------|---------|-----------------|-----------|
| Ferritmine | 10 Ferrit | – | −50 | 8 | mittel (Abraum) |
| Quarzitbohrer | 8 Quarzit | – | −40 | 6 | gering |
| Steinbruch ❓ | 15 Gestein | – | −20 | 6 | gering (Staub) |
| Wasserpumpe | 30 Wasser | – | −20 | 3 | keine |
| Kohlemine | 10 Kohle | – | −30 | 6 | hoch |
| Treibhaus | 20 Nahrung | 5 Wasser | −20 | 4 | keine, ❓ evtl. leicht positiv |
| Kohlekraftwerk | +150 Energie | 5 Kohle | – | 5 | hoch |
| Windrad | +40 Energie | – | – | 1 (Lutz: wenig, aber nicht 0) | keine |

### Startgebäude: Landekapsel

Lutz: Das Startgebäude ist wichtig. Es bringt gleichzeitig
- einen **Grundstock an Rohstoffen**, mit dem man das Tutorial (#28) durchspielen und die ersten
  Rohstoff-Gebäude bauen kann, und
- den **ersten Lagerbestand**, also Lagerplatz, bevor es ein eigenes Lager gibt.

❓ Zusätzlich: ein paar erste Bewohner (z. B. 5), damit die ersten Gebäude besetzt werden können.
❓ Die Landekapsel kann man nicht abreißen, sie ist der Mittelpunkt der Siedlung auf der Sechseck-Karte (#9).

### Weitere Grundgebäude ❓

Lutz hat sie nicht ausdrücklich genannt, sie ergeben sich aber aus `rohstoffe.md` (Abschnitte 6 und 7):

| Gebäude | Wirkung | Verbraucht laufend | Energie | Arbeitskräfte |
|---------|---------|--------------------|---------|---------------|
| Wohngebäude | 10 Bewohner | Nahrung und Wasser der Bewohner (siehe unten) | −10 | – |
| Lager | +500 Lagerplatz für feste Rohstoffe | – | −5 | 1 |

### Baukosten ❓

In Stufe 0 gibt es noch keinen Stahl, Beton oder Glas. Deshalb kosten alle Stufe-0-Gebäude **nur Grundrohstoffe**,
vor allem Ferrit und Gestein. Der Startvorrat aus der Landekapsel reicht für die ersten Gebäude.
Ab Stufe 1 kosten neue und ausgebaute Gebäude (#15) dann Stahl, Beton und Glas.

## Verbrauch pro Bewohner ❓

(Offene Frage 5 aus `rohstoffe.md`.)

| Pro Bewohner und Zyklus | Menge | Bemerkung |
|-------------------------|-------|-----------|
| Nahrung | 0,4 | Mangel → Zufriedenheit sinkt, schlimmstenfalls sinkt die Einwohnerzahl (Lutz) |
| Wasser | 0,5 | Wohngebäude brauchen Wasser (Lutz) |
| Sauerstoff | 0 auf dem Startplanet | Erst auf anderen Planeten nötig, dann z. B. 0,3 ❓ |

Ein Wohngebäude mit 10 Bewohnern braucht also 4 Nahrung und 5 Wasser pro Zyklus.

## Arbeitskräfte pro Gebäude ❓

(Offene Frage 6 aus `rohstoffe.md`.)

- Jedes Gebäude hat eine feste Zahl an Arbeitsplätzen (Tabelle oben). Freie Bewohner werden automatisch verteilt.
- **Zu wenige Arbeitskräfte:** Das Gebäude läuft anteilig, also mit 4 von 8 Arbeitern → 50 % Leistung.
  Das ist dieselbe Regel wie bei Energiemangel.
- Fehlt beides, zählt der schlechtere Wert (50 % Arbeiter und 80 % Energie → 50 % Leistung).
- ❓ Später: Der Spieler kann Gebäuden eine Priorität geben, damit z. B. Wasser und Nahrung zuerst besetzt werden.

## Beispiel: Eine Startkolonie geht auf ❓

Landekapsel (5 Bewohner ❓), je eins von jedem Fördergebäude, 1 Kohlekraftwerk, **2 Windräder**, 1 Lager,
4 Wohngebäude (zusammen 45 Bewohner):

| Bilanz | Erzeugt | Verbraucht | Ergebnis |
|--------|---------|------------|----------|
| Energie | 150 + 2 × 40 = 230 | 50+40+20+20+30+20+5 + 4 × 10 = 225 | passt knapp |
| Arbeitskräfte | 45 Bewohner | 8+6+6+3+6+4+5+1 + 2 × 1 (Windräder) = 41 | passt |
| Nahrung | 20 | 45 × 0,4 = 18 | +2 |
| Wasser | 30 | 45 × 0,5 + 5 (Treibhaus) = 27,5 | +2,5 |
| Kohle | 10 | 5 (Kraftwerk) | +5 |

Mit nur einem Windrad hätte man 190 Energie für 225 Bedarf, also 84 % Leistung überall.
So merkt der Spieler früh, dass Energie, Arbeitskräfte und Versorgung zusammenhängen.

## Spätere Stufen (nur als Ausblick, noch nicht ausgearbeitet)

| Stufe | Neue Gebäude (Vorschlag ❓, Namen offen) |
|-------|------------------------------------------|
| 1 – Grundindustrie | Stahlwerk, Betonmischwerk, Glashütte, Gasförderung, Gaskraftwerk |
| 2 – Erweiterte Förderung | Ölbohrturm, Spezialmine für Seltene Erden, Kunststoffwerk, Siliziumschmelze, Solaranlage, Geothermiekraftwerk, Filter / Wasseraufbereitung |
| 3 – Hochtechnologie | Legierungsschmiede, Plasmawandler, Raffinerie für Treibstoff, **Sauerstoffgewinnung** (z. B. Elektrolyseanlage ❓, für andere Planeten) |
| 4 – Spätes Spiel | Deuteriumförderung, Fusionskraftwerk |

## Noch offen

1. Zeit im Spiel (Länge eines Zyklus usw.): eigenes Thema, wird separat besprochen.
2. Gehören Wohngebäude und Lager in Stufe 0 (so angenommen)?
3. Wie groß sind die Gebäude auf der Sechseck-Karte (#9, #10), z. B. Kraftwerk größer als Windrad?
4. Welche Nachbarschaften wirken (#12), z. B. Kohlekraftwerk neben Wohngebäude → Zufriedenheit sinkt?
5. Wie viel Startvorrat und Lagerplatz bringt die Landekapsel genau mit?
