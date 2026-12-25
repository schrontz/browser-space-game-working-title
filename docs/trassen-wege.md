# Stromtrassen und Wege (Entwurf)

> Stand 22.12.2026. **Nichts hiervon ist schon entschieden.** Das sind Lutz' Gedanken, mit Claude ausgearbeitet, als
> Vorschlag zum gemeinsamen Besprechen mit Jan. Ohne Markierung = Lutz' Vorschlag oder von ihm angenommen.
> Mit ❓ = zusätzlicher Vorschlag von Claude. **Alle Zahlen sind Platzhalter ❓.**

> **Abgleich mit dem Spiel (25.12.2026, von Claude).** Was gebaut ist, beschreibt `docs/testversion.md`.
> - Gebaut: Trassen, Hochspannung, Umspannwerk, Wege, Straße, Magnetbahn, mit den Kosten und Boni von hier.
> - Weiter offen: ob man Trassen ab Spielbeginn brauchen soll (Frage 2). Im Spiel ist das zurzeit so.

## Worum geht's

Bisher kommen Strom und Arbeiter überall an, egal wo ein Gebäude steht. Mit Trassen und Wegen wird die **Lage** wichtig:
Eine Mine auf einem reichen Feld weit draußen lohnt sich, muss aber erst angeschlossen werden.

- **Strom ist nötig.** Ohne Anschluss steht ein Gebäude still.
- **Wege sind ein Bonus.** Ohne Weg läuft ein Gebäude normal weiter.
- Beides gibt es nur **innerhalb einer Siedlung**, nicht zwischen den Siedlungen.

![Beispiel einer Siedlung mit Trassen und Wegen](trassen-wege-skizze.png)

## Stromtrassen

- Eine Trasse versorgt ihre **eigene Kachel und die 6 Nachbarfelder**.
- Eine Trasse kann auch auf einem Feld mit Gebäude liegen, sie wird dann integriert. Das Feld bleibt voll bebaubar,
  ❓ auch nachträglich.
- ❓ Die Arche versorgt ihre 6 Nachbarfelder von selbst. Das Netz beginnt bei ihr, jede Trasse muss über andere Trassen
  mit ihr verbunden sein.
- ❓ Gebäude geben Strom nicht von selbst weiter, dafür braucht es eine Trasse.
- ❓ Auch Kraftwerke brauchen Anschluss, sonst zählt ihr Strom nicht.
- ❓ Windräder, Wohngebäude und Lager gelten genauso: ohne Anschluss keine Wirkung. Im Lager geht dabei nichts verloren,
  es passt nur nichts Neues hinein.
- Passt zur Umwelt: Ein Kohlekraftwerk kann weg von den Wohngebäuden stehen (kein Nachbarschafts-Malus), kostet dann
  aber eine Trasse.

## Umspannwerk

> Idee von Lutz, Regeln von Claude vorgeschlagen und von Lutz angenommen (22.12.2026). Zahlen sind Platzhalter.

- Die Arche versorgt Trassen nur **bis 5 Felder Entfernung**. Am Anfang (3 Ringe) merkt man davon nichts.
- Wer weiter draußen baut, braucht ein **Umspannwerk**. Es wird per Trasse angeschlossen und versorgt selbst wieder
  5 Felder rundherum.
- Es belegt eine Kachel und kostet 400 Ferrit, 200 Quarzit und 100 Stahl.
- Jede Stufe reicht ein Feld weiter.
- ❓ Ein Umspannwerk kann auch an einem anderen Umspannwerk hängen, so kommt man bis an den Rand der Siedlung.
- ❓ Eine Trasse außerhalb jeder Reichweite führt keinen Strom. Die Strom-Ansicht zeigt das, bevor man baut.

## Wege

- Ein Weg **belegt eine Kachel**, dort steht kein Gebäude. ❓ Eine Trasse darf auf der Wegkachel mitlaufen.
- ❓ Ist der Weg mit der Arche oder einem Lager verbunden, arbeiten Produktionsgebäude und Labore **direkt daneben
  10 % besser**.
- **Wege zu Lagern** (Lutz, 22.12.2026): Auch die Verbindung zwischen Produktion und Lager soll zählen. ❓ Ein Weg zu
  einem Lager reicht also für den Bonus, er muss nicht bis zur Arche führen. Arche und Lager zusammen zählen nicht doppelt.
- ❓ Mehrere Wege neben einem Gebäude zählen nicht doppelt, es gilt der beste.
- Den höheren Bonus erreicht man über die **Forschung** (Lutz), siehe Tabelle.

### Lohnt sich das? ❓

Ein Weg kostet einen Bauplatz. Verglichen mit einer neuen Mine auf Stufe 1, wenn zwei gleiche Minen neben der Wegkachel
liegen (Förderung steigt × 1,32 je Stufe):

| Ausbau | Lohnt sich ab Minen-Stufe |
|---|---|
| Weg, +10 % | 7 |
| Straße, +15 % | 6 |
| Magnetbahn, +20 % | 5 |

Am Anfang baut man also dicht und legt Wege später an. Dafür kann man Gebäude umziehen.

## Kosten und Ausbau ❓

| | Kosten pro Kachel | Wirkung | Voraussetzung |
|---|---|---|---|
| Trasse | 20 Ferrit, 10 Quarzit | Strom 1 Feld weit | keine |
| Hochspannung | + 10 Stahl | Strom 2 Felder weit | Forschung, Energielabor Stufe 3 |
| Weg | 30 Gestein | +10 % | keine |
| Straße | + 20 Beton | +15 % | Forschung, Wirtschaftslabor Stufe 3 |
| Magnetbahn | + 20 Stahl, 10 Seltene Erden | +20 % | Forschung, Wirtschaftslabor Stufe 6 |

- Der Ausbau gilt je Kachel, die Kosten kommen zu den bisherigen dazu.
- Nach der Laborstufen-Regel liegen Hochspannung und Straße auf Stufe 2 im Forschungsbaum, die Magnetbahn auf Stufe 3.

## Bedienung ❓

- Start und Ziel antippen, das Spiel schlägt die kürzeste Strecke mit Kosten vor.
- Gebaut wird sofort, ohne Platz in der Bauliste.
- Eine Ansicht zeigt, wo Strom ankommt. Gebäude ohne Anschluss sind deutlich markiert.
- Abriss gibt 50 % zurück wie bei Gebäuden. Würden dadurch Gebäude den Strom verlieren, warnt das Spiel vorher.
- Bei einem Umzug bleibt die Trasse auf der alten Kachel liegen.

## Bestehende Spielstände ❓

Bei der Einführung bekommen alle stehenden Gebäude kostenlos Trassen, damit kein Spielstand stillsteht. Stehen Gebäude weiter
als 5 Felder von der Arche entfernt, müssen sie dabei auch ohne Umspannwerk weiter Strom bekommen. Wege gibt es
nicht geschenkt.

## Noch offen (Fragen an Jan)

1. Passt die Grundidee: Strom nötig, Wege als Bonus?
2. Soll man das ab Spielbeginn brauchen, oder erst später (z. B. ab einer Arche-Stufe), damit der Einstieg leicht bleibt?
3. Passen Kosten und Bonus? Der Wege-Bonus kommt zu +10 % (saubere Siedlung) und +20 % (Schwerpunkt) dazu.
4. Wie soll das auf der isometrischen Karte aussehen (Leitungen, Masten, Straßen)?
