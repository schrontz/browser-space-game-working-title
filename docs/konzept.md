# Konzept: Browser Space Game (Arbeitstitel)

> Hier steht, WAS wir bauen. Änderungen am Konzept nur nach Absprache zwischen Jan und Lutz.
> Offene Fragen gehören nach unten in „Noch offen“ – nicht raten.
>
> **Status: erster Entwurf (16.12.2026).** Alles, was mit ❓ markiert ist, ist ein Vorschlag von Claude
> und muss im nächsten Call bestätigt oder geändert werden.

## Die Idee in einem Satz

Ein Science-Fiction-Aufbauspiel im Browser: Man baut auf einem fremden Planeten eine Kolonie auf, erforscht
Technologien, schickt Flotten los und dehnt sich nach und nach auf weitere Welten aus.

## Hintergrund / Setting ❓

**Vorschlag:** Die Menschheit hat Archen in einen fernen Sternhaufen geschickt – die Verbindung zur Erde ist
abgerissen. Jeder Spieler ist Kommandant einer gelandeten Arche und muss aus einem kargen Landeplatz eine
funktionierende Kolonie machen. Im Sternhaufen gibt es Ruinen einer verschwundenen Zivilisation (die
„Vorläufer“ – Name offen), deren Technik man ausgraben und erforschen kann.

Arbeitsnamen (alle ❓):
- Sternhaufen: „Der Drift“
- Vorläufer-Zivilisation: „Die Stillen“

## Spielgefühl

- [x] Langsames, befriedigendes Wachsen – „die Kolonie wird jeden Tag ein Stück größer“
- [x] Planen und Tüfteln: Wo baue ich was hin, was forsche ich zuerst?
- [x] Vorfreude: Man startet etwas, kommt später wieder und schaut, was fertig ist
- [ ] ❓ Spannung durch Konflikte (Piraten, andere Spieler?) – wie viel davon wollen wir?

## Vorbilder

| Spiel | Was wir übernehmen | Was wir anders machen |
|-------|--------------------|-----------------------|
| OGame | Planeten, Rohstoffe, Gebäude, Forschung, Flotten; Dinge brauchen echte Zeit; Ausbau auf mehrere Planeten | Eigene Namen, eigenes Setting; sichtbare Planetenoberfläche statt reiner Listen; Planeten mit Eigenschaften; kein „Farmen“ von inaktiven Spielern als Kernmechanik ❓ |
| [ ]   | [ ]                | [ ]                   |

## Kern-Spielschleife

1. **Rohstoffe sammeln** – Förderanlagen produzieren laufend, auch wenn man nicht online ist.
2. **Bauen und Forschen** – Rohstoffe in neue/größere Gebäude und Technologien stecken (dauert echte Zeit).
3. **Hinausgehen** – Flotten bauen, Nachbarsysteme erkunden, Ruinen plündern, neue Planeten besiedeln.
4. → Mehr Planeten und bessere Technik = mehr Rohstoffe = zurück zu 1.

## Mechaniken

### Rohstoffe ❓
- Was passiert: Drei Grundrohstoffe plus Energie.
  - **Ferrit** – Baumetall, braucht man für fast alles
  - **Quarzit** – für Elektronik und Forschung
  - **Plasma** – Treibstoff für Flotten und Hochtechnologie
  - **Energie** – kein Lager, sondern ein Gleichgewicht: zu wenig Energie → Förderung läuft langsamer
- Wie steuert man es: Förderanlagen bauen und ausbauen, Kraftwerke bauen.
- Warum macht es Spaß: Man sieht die Zahlen wachsen und muss abwägen, wohin die Rohstoffe fließen.

### Planetenoberfläche mit Bauplätzen (eigene Idee, Abgrenzung zu OGame) ❓
- Was passiert: Jeder Planet hat eine kleine Karte aus Feldern (z. B. Sechsecke). Gebäude stehen sichtbar
  auf Feldern. Manche Felder haben Vorkommen (z. B. „reiche Ferritader“) oder Vorläufer-Ruinen.
  **Nachbarschaftsboni:** z. B. eine Raffinerie neben einer Plasmaquelle produziert mehr.
- Wie steuert man es: Gebäude auf ein freies Feld setzen, später ausbauen (Stufe 1, 2, 3 …).
- Warum macht es Spaß: Echte Aufbau-Tüftelei statt nur „nächste Stufe klicken“. Jeder Planet sieht anders aus.

### Planeten mit Eigenschaften ❓
- Was passiert: Planeten sind unterschiedlich – Eiswelt, Wüstenwelt, Vulkanwelt, Gasriesen-Mond … Jeder Typ
  hat Vor- und Nachteile (z. B. Vulkanwelt: viel Energie aus Erdwärme, aber weniger Bauplätze).
- Wie steuert man es: Man wählt aus, welche Planeten man besiedelt, und spezialisiert sie.
- Warum macht es Spaß: Entscheidungen haben Folgen, kein Planet ist eine Kopie des anderen.

### Forschung ❓
- Was passiert: Ein Technologiebaum (z. B. Antriebe, Energie, Bergbau, Waffen, Vorläufer-Technik).
  Forschung schaltet neue Gebäude, Schiffe und Boni frei.
- Wie steuert man es: Im Forschungslabor eine Technologie starten, sie dauert eine bestimmte Zeit.
- **Twist:** Manche Technologien kann man nur erforschen, wenn man vorher ein passendes Vorläufer-Artefakt
  gefunden hat (siehe Expeditionen).
- Warum macht es Spaß: Klare Ziele („noch 2 Stufen, dann habe ich den Sprungantrieb“).

### Flotten und Expeditionen ❓
- Was passiert: Schiffe bauen (Transporter, Erkunder, Kolonieschiff, Kriegsschiffe …) und auf Missionen
  schicken. Flüge dauern echte Zeit und kosten Plasma.
- Missionsarten (Vorschlag): Erkunden, Rohstoffe transportieren, Planet besiedeln, Ruinen untersuchen
  (Chance auf Artefakte/Rohstoffe, aber auch Risiko), Kampf.
- Warum macht es Spaß: Man schickt etwas ins Unbekannte und ist gespannt, was zurückkommt.

### Bedrohungen / Kampf ❓ (große offene Frage)
- Variante A: Nur computergesteuerte Gegner (Piraten, erwachende Vorläufer-Drohnen).
- Variante B: Echte Mitspieler, die sich gegenseitig angreifen können (wie OGame).
- Variante C: Zuerst A, später B.

## Look & Sound

- **Grafikstil:** ❓ Vorschlag: schlichte 2D-Grafik von oben bzw. Sechseck-Karte, klare Icons, viel UI.
  Leicht für uns selbst umzusetzen.
- **Farben / Stimmung:** ❓ Vorschlag: dunkles Weltall-Blau/Schwarz mit leuchtenden Akzentfarben pro Rohstoff
  (Ferrit = grau/orange, Quarzit = türkis, Plasma = violett).
- **Sound:** ❓ Erstmal keiner, später vielleicht leise Ambient-Musik.

## Umfang Version 1 (MVP) ❓

Vorschlag – so klein, dass wir es wirklich fertig bekommen:

- [ ] Ein Planet mit kleiner Sechseck-Karte
- [ ] Drei Rohstoffe + Energie, die mit der Zeit wachsen (auch wenn das Spiel geschlossen ist)
- [ ] 4–5 Gebäudetypen (Ferritmine, Quarzitbohrer, Plasmaextraktor, Kraftwerk, Forschungslabor), ausbaubar
- [ ] Bauzeiten in echter Zeit
- [ ] Spielstand wird im Browser gespeichert
- [ ] Nur ein Spieler, kein Server

## Später vielleicht

- Forschungsbaum
- Flotten, Expeditionen, Vorläufer-Ruinen und Artefakte
- Mehrere Planeten und Planetentypen
- Computergegner (Piraten)
- Mehrspieler mit Server, Allianzen, Handel zwischen Spielern
- Ereignisse (Meteoritenschauer, Sonnenstürme …)

## Noch offen

Fragen, die wir im nächsten Call klären müssen:

- [ ] Einzelspieler oder Mehrspieler? (Mehrspieler braucht einen Server – deutlich mehr Aufwand.)
- [ ] Wie schnell soll das Spiel laufen? Echte Stunden/Tage wie bei OGame oder schneller (Minuten)?
- [ ] Gefällt das Setting (Archen, verschwundene Vorläufer)? Namen für Sternhaufen, Vorläufer, Spiel?
- [ ] Rohstoffnamen Ferrit / Quarzit / Plasma okay?
- [ ] Sechseck-Karte mit Nachbarschaftsboni – ja oder lieber klassische Gebäudeliste?
- [ ] Wie viel Kampf soll es geben (Variante A, B oder C)?
- [ ] Ist der MVP-Umfang richtig – zu viel, zu wenig?
- [ ] Grafikstil und Farben
