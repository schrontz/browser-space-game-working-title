# Browser-Code: Kern und Module

Der Browser zeigt nur an. Gerechnet und geprüft wird in der Datenbank (`supabase/module/`).
Der Browser-Code ist genauso aufgeteilt wie die Datenbank: ein Kern, der für alle gleich bleibt,
und ein Modul pro Thema, das sich über feste Andockstellen einklinkt.

```
src/
  config.js            Verbindung zu Supabase
  oberflaeche.js       Aussehen eines Planeten: Steckbrief und Klimazone → Farben und Muster (für Karte, Globus und Sonnensystem)
  kachelboden.js       Bodentextur, Kacheln, Schatten, leuchtende Ränder, Wald und Berge für karte.js
  einfach.js           einfache Grafikstufe: schlichte Kacheln, Masten und Farben statt Texturen
  karte.js             isometrische 3D-Darstellung (three.js), für Siedlung und Kontinent
  netzbau.js           Aussehen der Wege und Stromtrassen, abhängig von Steckbrief und Klimazone
                       (alle Varianten ansehen: werkzeuge/vorschau-netz.html)
  globus.js            Planet als drehbare Kugel (three.js)
  sonnensystem.js      Sonne, Umlaufbahnen und Planeten (three.js)
  ringmenue.js         Ringmenü aus Sechsecken, kennt das Spiel nicht: zeichnet einen Baum von Einträgen
  kaertchen.js         kleines Feld mit Text und Knöpfen auf einer Karte, z. B. neben dem Ringmenü
  hoehle.js            Höhle selbst erkunden: 2D-Spiel von oben, kennt das übrige Spiel nicht
  style.css
  handy-weiche.js      entscheidet beim Start, ob die Handy-Ansicht gilt (window.HANDY), wird als erstes geladen
  handy.css            Aussehen der Handy-Ansicht, wird nur am Handy geladen
  kern/
    grundlagen.js      Zustand, Hilfen, Server-Aufrufe, Spielwerte (regel), Andockstellen (modul)
    karte.js           Siedlungskarte: Daten an karte.js geben, Klicks annehmen
    kopf.js            Kopfzeile, Auftragsbox, Klicks auf Knöpfe, Sekundentakt
    start.js           Anmeldung und Start (wird als letztes geladen)
  module/
    welt.js            Vorkommen und Rohstoffgehalt
    netz.js            Stromtrassen und Wege
    umwelt.js          Umweltwert und Nachbarschaft
    gebaeude.js        Bauen, Ausbauen, Bauliste, Seitenleiste einer Kachel
    baumenue.js        was im Ringmenü der Siedlung liegt: Bereiche, Gebäude und Aktionen einer Kachel
    forschung.js       Forschungsbaum und Labore
    erkundung.js       Kacheln erkunden
    boden.js           sagt der Siedlungskarte Planet, Klimazone und unerkundete Kacheln
    siedlungen.js      mehrere Siedlungen, Schwerpunkt
    kontinent.js       Kontinentkarte, Erkundungstrupps, Siedlerkapseln
    kontinentmenue.js  das Ringmenü an einem Feld der Kontinentkarte (Einträge: feldTeile in kontinent.js)
    hoehlen.js         offene Höhlen: selbst erkunden (öffnet hoehle.js) oder würfeln
    planeten.js        Planet-Ansicht und Steckbrief
    sonnensystem.js    Sonnensystem-Ansicht: Planetenliste, Umlaufzeiten, Zeitraffer-Vorschau
    logistik.js        Transporte zwischen Siedlungen
    funde.js           Ansicht „Funde“: gefundene Schnipsel der Geschichte nachlesen
    produktion.js      Fenster mit Produktion, Boni und Verbrauch je Rohstoff
    grafik.js          Auswahl der Grafikstufe im Menü (Detailliert oder Einfach)
    ansichten.js       blendet Forschung, Umwelt, Kontinent, Planet, Sonnensystem und Transporte erst ein, wenn sie
                       freigeschaltet sind, mit Hinweis „Neu: …“
    handy.js           Handy-Ansicht: Leiste, Blatt, eigene Seiten (als letztes Modul geladen, am Laptop ohne Wirkung)
```

Die Modulnamen sind dieselben wie unter `supabase/module/` (nur `ansichten`, `baumenue`, `boden`, `grafik`, `handy`, `hoehlen`, `kontinentmenue` und `produktion` gibt es allein im Browser; die Höhlen-Regeln liegen in der Datenbank bei `kontinent`).

## Wie die Dateien zusammenhängen

Alle Dateien sind einfache Skripte ohne Build-Schritt. Was eine Datei auf oberster Ebene mit
`const`, `let` oder `function` anlegt, sehen alle anderen Dateien. Deshalb gilt:

- **Die Reihenfolge in `index.html` zählt:** erst `kern/grundlagen.js`, `kern/karte.js` und `kern/kopf.js`,
  dann die Module, zuletzt `kern/start.js`.
- **Namen müssen eindeutig sein.** Eine Hilfsfunktion, die nur ein Modul braucht, bekommt einen
  Namen, der zum Modul passt (z. B. `netzKosten`, nicht `kosten`).

## Andockstellen

Ein Modul meldet sich am Ende seiner Datei mit `modul({ … })` an. Alle Teile sind freiwillig:

| Teil | Was das Modul liefert | Beispiel |
|---|---|---|
| `knoepfe` | Was passiert, wenn ein Knopf mit `data-…` geklickt wird | `forschen: (b) => rufe('spiel_forschen', …)` für `<button data-forschen="…">` |
| `zeichnen()` | Wird nach jedem Laden aufgerufen, z. B. für ein eigenes Fenster | Forschungsbaum, Transporte |
| `kopf()` | HTML für ein Kästchen in der Kopfzeile | Umweltwert, Forschungspunkte |
| `auftraege()` | `{ name, anzahl, html() }` für die Auftragsbox, oder `null` | Bau, Forschung, Kacheln, Expeditionen |
| `faellig()` | `true`, wenn gerade etwas fertig wird und neu geladen werden muss | Transport kommt an |
| `ticken()` | Jede Sekunde Restzeiten und Balken nachführen | Restzeit der Forschung |

Die Module laufen in der Reihenfolge, in der `index.html` sie lädt. In dieser Reihenfolge erscheinen
auch ihre Kästchen in der Kopfzeile und ihre Abschnitte in der Auftragsbox.

Die Seitenleiste einer Kachel (`zeichnePanel` in `module/gebaeude.js`) ruft Abschnitte anderer Module
direkt auf, z. B. `gehaltText` (welt) oder `netzKachelHtml` (netz).

## Ringmenü

Tippt man auf eine Kachel, öffnet sich um sie herum ein Ring aus Sechsecken. Kosten und Knopf für das, was im Ring gewählt ist,
stehen im Kärtchen daneben (`karte()` des Eintrags, `kaertchen.js`). Die Seitenleiste zeigt weiter die Eigenschaften der Kachel,
dazu oben ausführliche Werte (`mehr()`). Ist die Karte zu schmal für das Kärtchen (Handy), steht alles in der Seitenleiste.

- **Neues Gebäude:** Typ in `BAU_BEREICHE` (`module/baumenue.js`) in den passenden Bereich eintragen und ein Symbol in `SYMBOLE`
  (`ringmenue.js`) ergänzen. Ohne Eintrag erscheint es unter „Wohnen und Lager“, ohne Symbol mit einem Hammer.
- **Neue Aktion** für Gebäude oder Wege: Eintrag in `ringFuerGebaeude` bzw. `ringFuerWeg`. Welche Felder ein Eintrag hat, steht oben in `ringmenue.js`.
- Mehr Einträge, als in einen Ring passen, landen von selbst hinter „Mehr“; mehr Ebenen machen die Sechsecke kleiner.
- **Neue Möglichkeit an einem Feld des Kontinents:** Eintrag in `feldTeile` (`module/kontinent.js`).
- **Andere Ansichten** (z. B. Planet, Vorbild: `module/kontinentmenue.js`) können dasselbe Menü nutzen: `Ringmenue.erstelle(container, { eintraege, geaendert })` mit eigenem Baum.
  Von der Karte braucht es dafür `ort(q, r)`, `verschieben(dx, dy)` und `horche('klick' | 'bild', …)`.

## Aufteilung des Bildschirms

Das Spiel füllt genau den Bildschirm, die Seite selbst scrollt nicht. Kopfzeile und Karte stehen fest,
die Seitenleiste (`#panel`) scrollt für sich. Eigene Fenster (`.forschung-ebene`) gehören in `index.html`
in `.flaeche`: Dann liegen sie unter der Kopfzeile, und die Rohstoffe bleiben sichtbar. Scrollt in einem
Fenster ein innerer Bereich, der bei jedem Laden neu gezeichnet wird, muss das Modul die Stelle merken
(Beispiel: `zeichneForschung`).

## Handy-Ansicht

`handy-weiche.js` setzt `window.HANDY`. Ist es `false` (Laptop, Tablet, schmales Fenster), läuft alles wie ohne Handy-Ansicht.

- Neues für das Handy gehört in `module/handy.js` und `handy.css`. Nur was tief in der Karte oder im Ring steckt, fragt dort selbst
  nach `window.HANDY` (`karte.js`, `ringmenue.js`, `kaertchen.js`).
- Kopfzeile und Seitenleiste laufen am Handy unsichtbar weiter. Ein neues Modul mit `auftraege()` oder Text in der Seitenleiste einer
  Kachel erscheint deshalb von selbst, unter „Aufträge“ und unter „Alles zu dieser Kachel“.
- Ein neuer Knopf in der Kopfzeile erscheint am Handy **nicht** von selbst. Er braucht einen Eintrag in `hMehr` oder bei „Wohin?“ (`hBlattHtml`).
- Zum Testen am Laptop: in den Entwicklerwerkzeugen des Browsers (F12) ein Handy nachstellen und neu laden.

## Aussehen des Bodens

`aussehen(steckbrief, zone)` in `src/oberflaeche.js` macht aus dem Planeten-Steckbrief und der Klimazone Farben und Muster.
Siedlung, Kontinent und Globus malen damit je eine Textur, einmal und nur neu, wenn sich etwas ändert. Dabei gilt:

- Das Licht kommt immer aus der Richtung `LICHT`, auch für die Gebäude. So passt ein späterer Schattenwurf dazu.
- Was der Zustand einer Kachel ist (gewählt, Strom, geplante Strecke, erreichbar), zeigt ein leuchtender Rand (`RAND` in
  `src/karte.js`), nicht die Bodenfarbe.
- Unerkundete Felder liegen im Schatten. Der Browser kennt ihr Gelände nicht und zeigt auch keine Andeutung davon.
- Gemalt wird im „Ofen“ (`ofen()` in `src/oberflaeche.js`): Übersetzen nebenher, sofort eine kleine Fassung, dann je Bild ein
  Streifen. Schafft die Grafikkarte die Muster nicht, malt `ersatz()` (Karte und Globus) einfache Farbflächen.
- Muster klein halten: Ein großes Grafikprogramm lässt sich auf manchen Rechnern nur sehr langsam oder gar nicht übersetzen.
  Was nur manche Planeten brauchen, gehört hinter einen Schalter `MIT_…`. In Schleifen `texelFetch` statt `texture2D`.
- Vorkommen malt `lager()` in `src/kachelboden.js` in den Boden, Brocken und Kristalle kommen aus `brocken()`. Neuer Rohstoff
  mit Vorkommen: Nummer in `VORKOMMEN` und ein Muster in `lager()` ergänzen.
- Die Zufallszahl fürs Aussehen kommt nicht vom Welt-Seed, der bleibt auf dem Server.
- Die Oberkante der Kacheln ist flach (y = 0,125 in der Siedlung), Unebenheiten sind nur in die Textur gerechnet.

## Zwei Grafikstufen

Im Menü (⋯) wählt jeder „Detailliert“ oder „Einfach“, gemerkt wird das im Browser (`localStorage`, `grafikstufe`).
`Einfach.an` sagt `karte.js`, `globus.js` und `sonnensystem.js`, welche Stufe gilt. Gezeichnet wird immer nur diese eine.

- Beide Stufen bekommen dieselben Daten. Was eine Kachel ist, steht in der Liste in `karte.js` (`zustand`, `weg`,
  `schatten`, `vorkommen` …), das Aussehen dazu in `kachelboden.js` und `netzbau.js` (detailliert) oder `einfach.js`.
- Neue Grafik mit Spielinformation (z. B. ein neuer Zustand) in beiden Stufen zeigen und prüfen. Reiner Schmuck
  gehört nur in die detaillierte Stufe.
- Die Farben in `einfach.js` sind fest und passen zur Heimat. Kommen andere Planeten dazu, müssen sie sich nach dem
  Steckbrief richten (Vorbild: `ersatz()` in `globus.js`).

## Ansichten freischalten

Welche Ansicht wann erscheint, steht in der Liste `ANSICHTEN` in `src/module/ansichten.js`. Eine neue Ansicht bekommt
dort einen Eintrag (`name`, `text` für den Hinweis, `knopf`, `offen()`, `zeigen()`) und ihr Knopf in `index.html` das
Attribut `hidden`. Kästchen und Abschnitte in der Auftragsbox fragen mit `ansichtOffen('…')`.
Welche Rohstoffe in der Kopfzeile stehen, entscheidet `rohstoffSichtbar` in derselben Datei.

## Spielwerte

Spielwerte stehen in der Tabelle `regeln` in der Datenbank. Der Browser lädt sie nach dem Einloggen
einmal und liest sie mit `regel(name)` bzw. `regel(name, 'kontinent')`. Beispiele: `regel('rohstoffe')`,
`regel('umwelt_stufen')`. Zahlen wie Schwellen, Boni oder Dauer bitte nicht in den Browser-Code schreiben,
sondern von dort oder aus dem Stand (`spiel_laden`) holen.

Noch doppelt (stehen in Datenbank-Funktionen statt in `regeln`, der Browser rechnet sie nach):
die Labor-Formeln in `laborWerte` (forschung.js), das Forschungstempo 0,9 je Stufe in `erkundenText`
(erkundung.js) und die Laborstufen 1, 3, 6 und 10 im Forschungsbaum.

## Neuer Bonus auf die Produktion

Das Fenster „Produktion“ rechnet nach, was jeder Bonus bringt (`PRODUKTION_BONI` in `module/produktion.js`). Kommt in der
Datenbank ein `_mod_…` auf `erzeugt` dazu, dort eine Zeile ergänzen. Fehlt sie, erscheint die Differenz als „Sonstiges“.

## Ein neues Modul anlegen

1. Datei `src/module/<thema>.js` anlegen, oben ein Kommentar, was das Modul macht.
2. Am Ende `modul({ name: '<thema>', … })` mit den Andockstellen, die es braucht.
3. In `index.html` ein `<script>` vor `kern/start.js` einfügen.
4. Die Versionsnummer `?v=…` in `index.html` an allen Stellen hochzählen.
5. Den Kern (`src/kern/`) nicht ändern. Fehlt eine Andockstelle, als eigenen kleinen PR vorschlagen.
