# Testversion (Montag, 22.12.2026)

> Minimalversion, um das Zusammenspiel einmal auszuprobieren. Umfang laut Lutz' Vorschlag in
> `docs/baukosten.md` (PR #42): Arche, Rohstoffgebäude Stufe 0, Wohngebäude, Lager, Kachelfeld, Zeitbeschleuniger.
> **Noch nicht drin:** Wasser- und Nahrungsverbrauch der Bewohner (kommt direkt nach dem Test), Umwelt,
> Forschung, Arche-Ausbau, verarbeitete Rohstoffe, echte Grafik (die isometrische Karte zeigt nur Platzhalter-Klötzchen, #44).

## So startest du sie

1. Den Branch dieses Pull Requests herunterladen: auf GitHub im PR oben auf den Branch-Namen tippen,
   dann **Code → Download ZIP**. Entpacken.
2. `index.html` im Browser öffnen (Doppelklick genügt, am besten am PC).
3. Mit E-Mail und Passwort ein Konto anlegen. Supabase schickt eine Bestätigungs-Mail; den Link darin anklicken
   (die Seite, die sich danach öffnet, darf einen Fehler zeigen, das Konto ist trotzdem bestätigt).
   Dann in der Testversion einloggen.
4. Spielen: auf eine Kachel tippen → Gebäude wählen. Karte bedienen: mit der Maus ziehen = drehen und neigen,
   Mausrad = zoomen, rechte Maustaste (oder Shift) ziehen = verschieben. Am Handy: ein Finger dreht, zwei Finger zoomen.
   Oben rechts die Zeit auf 10× oder 100× stellen.
   Im Menü ⋯ kann man das Spiel neu starten.

Später kann die Seite über GitHub Pages laufen, dann reicht ein Link (siehe „Offen“ unten).

## Wie es technisch funktioniert

- **Browser** (`index.html`, `src/`): zeigt nur an und schickt Wünsche („baue Windrad auf Kachel 1,0“).
  Die Karte zeichnet `src/karte.js` mit der 3D-Bibliothek three.js (wird beim Start aus dem Netz geladen).
- **Supabase-Datenbank** (`supabase/migrations/`): speichert den Spielstand und rechnet alles.
  Wer das Spiel öffnet, bekommt den Stand anhand der Uhrzeit ausgerechnet (Wartezeiten als Zeitstempel).
  Jeder Spieler sieht nur seine eigenen Daten (RLS).
- Die Zahlen kommen aus `docs/baukosten.json` (PR #42). Wenn sich dort etwas ändert, muss die Tabelle
  `gebaeude_typen` in der Datenbank mit einer neuen Migration angepasst werden.

## Annahmen für den Test (von Claude, bitte im Call prüfen)

Wo Konzept-Dateien schon einen ❓-Vorschlag hatten, ist der übernommen. Alles hier ist leicht änderbar.

1. **Arche:** steht auf der Mittelkachel, bringt 5 Bewohner und 5.000 Lagerplatz je Rohstoff
   (Vorschlag aus `gebaeude.md` und `baukosten.md`). Kann noch nicht ausgebaut werden.
2. **Startvorrat:** wie in `baukosten.json`, Kohle 0.
3. **Nur ein Bauauftrag gleichzeitig** (Neubau oder Ausbau). Während eines Ausbaus läuft das Gebäude auf der alten
   Stufe weiter.
4. **Arbeitskräfte:** Reichen die Bewohner nicht, laufen **alle** Gebäude mit demselben Anteil
   (z. B. 5 Bewohner für 9 Arbeitsplätze → alle mit 56 %).
5. **Energie:** Reicht sie nicht, laufen alle Verbraucher anteilig. Es zählt der schlechtere Wert aus Energie und
   Arbeitskräften (Regel aus `gebaeude.md`). Wohngebäude und Lager brauchen Energie, wirken aber immer voll.
6. **Fehlt Kohle oder Wasser**, laufen Kohlekraftwerk und Treibhaus nur so weit, wie gerade nachgefördert wird.
7. **Lagerplatz gilt für jeden Rohstoff einzeln** und für alle Rohstoffe gleich (auch Wasser, Nahrung, Kohle).
   Ist ein Lager voll, geht weitere Förderung verloren.
8. **Kacheln:** 3 Ringe (37 Kacheln) bebaubar, der 4. Ring ist als Ausblick ausgegraut. Jedes Gebäude belegt
   eine Kachel.
9. **Zeitbeschleuniger** 1×, 10×, 100× gilt pro Spieler und bleibt gespeichert, auch wenn man das Spiel schließt.

## Offen

- **Hosting:** Das Repo ist privat. GitHub Pages geht bei privaten Repos nur mit einem bezahlten GitHub-Konto
  (oder wenn das Repo öffentlich wird). Das entscheidet Jan als Repo-Owner.
- Wasser- und Nahrungsverbrauch der Bewohner (Lutz, 21.12.2026: nach dem Test nachtragen).
