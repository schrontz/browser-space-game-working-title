# Konzept: Browser Space Game (Arbeitstitel)

> Hier steht, WAS wir bauen. Änderungen am Konzept nur nach Absprache zwischen Jan und Lutz.
> Offene Fragen gehören nach unten in „Noch offen“ – nicht raten.
>
> **Status: erster Entwurf von Lutz (16.12.2026).** Alles, was mit ❓ markiert ist, ist ein Vorschlag von Claude
> und muss im nächsten Call bestätigt oder geändert werden. Die einzelnen Ideen stehen zusätzlich als
> Ideen-Issues #8–#23 im Backlog.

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

### Ansichts-Ebenen (von Lutz festgelegt)
Das Spiel hat mehrere Ebenen, zwischen denen man hinein- und herauszoomt. Vom Kleinsten zum Größten:

1. **Siedlung** – hier wird gebaut, auf einer Karte aus Sechseck-Kacheln (siehe nächster Abschnitt).
2. **Kontinent** – der Kontinent des Planeten, auf dem die Siedlung(en) liegen.
3. **Planet** – der gesamte Planet.
4. **Orbit** – der Raum rund um den Planeten.
5. **Sonnensystem** – alle Planeten des Systems.

Galaxien bzw. mehrere Sonnensysteme sind vorerst nicht geplant, aber für spätere Erweiterungen nicht
ausgeschlossen.

Offen ist noch, was man auf den Ebenen 2–5 jeweils tun kann (siehe „Noch offen“).

### Siedlung mit Sechseck-Kacheln (eigene Idee, Abgrenzung zu OGame)
- Was passiert: Jede Siedlung hat eine Karte aus Sechseck-Kacheln. Gebäude stehen sichtbar
  auf Kacheln. Manche Felder haben Vorkommen (z. B. „reiche Ferritader“) oder Vorläufer-Ruinen.
  **Nachbarschaftsboni:** z. B. eine Raffinerie neben einer Plasmaquelle produziert mehr.
- Wie steuert man es: Gebäude auf eine freie Kachel setzen, später ausbauen (Stufe 1, 2, 3 …).
- Warum macht es Spaß: Echte Aufbau-Tüftelei statt nur „nächste Stufe klicken“. Jede Siedlung sieht anders aus.
- ❓ Noch offen: die Nachbarschaftsboni im Detail.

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

## Technik-Vorschlag: Multiplayer (noch nicht entschieden)

> **Vorschlag von Jan + Claude, 16.12.2026 – im nächsten Call mit Lutz besprechen.** Gehört zu Issue #3 „Technik festlegen“. Erst nach der Absprache in `CLAUDE.md` unter „Technik“ übernehmen.

**Feststeht:** Das Spiel wird Multiplayer. Der Ablauf läuft über **Wartezeiten** (z. B. Gebäude bauen, Produktion), nicht in Echtzeit. Echtzeit-Elemente für PvP vielleicht irgendwann später.

**Vorgeschlagener Aufbau:**

| Teil | Womit | Was es macht |
|------|-------|--------------|
| Frontend | HTML + JavaScript, gehostet auf **GitHub Pages** | Das, was man im Browser sieht und anklickt |
| Logins | **Supabase** Auth | Konto anlegen, einloggen |
| Spielstand | **Supabase** Datenbank (Postgres) | Planeten, Gebäude, Ressourcen aller Spieler |
| Spiellogik | **Supabase** (Datenbank-Funktionen / Edge Functions) | Prüft und berechnet, was passiert |
| Später: Echtzeit | **Supabase** Realtime | Live-Updates, z. B. für einfaches PvP |

**Grundregeln dahinter:**

- **Der Server entscheidet, nicht der Browser.** Der Browser schickt nur Wünsche („baue Mine“), der Server prüft, ob das geht. Sonst kann jeder schummeln.
- **Wartezeiten als Zeitstempel.** Gespeichert wird „Mine fertig um 14:32“. Wer das Spiel öffnet, bekommt den Stand anhand der Uhrzeit ausgerechnet. Dafür muss kein Server dauerhaft laufen.
- **Klein anfangen.** Erst wenn Supabase Realtime für PvP nicht mehr reicht, kommt ein eigener Spielserver dazu.

**Warum so:** GitHub Pages und Supabase haben kostenlose Einstiegsstufen, wir müssen keinen eigenen Server betreiben, und Claude kennt beides gut.


Vorschlag – so klein, dass wir es wirklich fertig bekommen:

- [ ] Eine Siedlung mit kleiner Sechseck-Karte (die anderen Ebenen erstmal nur als einfache Ansicht oder noch gar nicht ❓)
- [ ] Drei Rohstoffe + Energie, die mit der Zeit wachsen (auch wenn das Spiel geschlossen ist)
- [ ] 4–5 Gebäudetypen (Ferritmine, Quarzitbohrer, Plasmaextraktor, Kraftwerk, Forschungslabor), ausbaubar
- [ ] Bauzeiten in echter Zeit
- [ ] Spielstand wird im Browser gespeichert
- [ ] Nur ein Spieler, kein Server ⚠️ **Widerspricht** Jans Wunsch nach Multiplayer (siehe Technik-Vorschlag in PR #26) – im Call klären, siehe „Noch offen“

## Später vielleicht

- Forschungsbaum
- Flotten, Expeditionen, Vorläufer-Ruinen und Artefakte
- Mehrere Planeten und Planetentypen
- Galaxie-Ebene / mehrere Sonnensysteme
- Computergegner (Piraten)
- Mehrspieler mit Server, Allianzen, Handel zwischen Spielern
- Ereignisse (Meteoritenschauer, Sonnenstürme …)

## Noch offen

Fragen, die wir im nächsten Call klären müssen:

- [ ] **Einzelspieler oder Mehrspieler – schon in Version 1?** Lutz' Entwurf sieht für den MVP nur einen Spieler
  ohne Server vor. Jan möchte, dass das Spiel Multiplayer wird (Technik-Vorschlag mit Supabase in PR #26).
  Zu klären: Ab wann Multiplayer, und was machen Spieler miteinander (handeln, kämpfen, zusammenarbeiten)? → #22, #3
- [ ] Wie schnell soll das Spiel laufen? Echte Stunden/Tage wie bei OGame oder schneller (Minuten)?
- [ ] Gefällt das Setting (Archen, verschwundene Vorläufer)? Namen für Sternhaufen, Vorläufer, Spiel?
- [ ] Rohstoffnamen Ferrit / Quarzit / Plasma okay?
- [ ] Was macht man auf den Ebenen Kontinent, Planet, Orbit und Sonnensystem? Vorschläge von Claude:
  Kontinent = Orte für weitere Siedlungen, Vorkommen und Ruinen; Planet = Klima/Planetentyp und mehrere
  Kontinente; Orbit = Raumwerft, Raumstation, Flotten im Anflug; Sonnensystem = andere Planeten, Flüge, Besiedlung.
- [ ] Kann man auf einem Planeten mehrere Siedlungen haben?
- [ ] Welche Ebenen gehören schon in Version 1?
- [ ] Wie viel Kampf soll es geben (Variante A, B oder C)?
- [ ] Ist der MVP-Umfang richtig – zu viel, zu wenig?
- [ ] Grafikstil und Farben

- Technik-Vorschlag oben (Multiplayer mit GitHub Pages + Supabase) annehmen? → Issue #3
- [ ]
