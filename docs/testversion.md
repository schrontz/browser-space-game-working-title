# Testversion (Montag, 22.12.2026)

> Minimalversion, um das Zusammenspiel einmal auszuprobieren. Umfang laut Lutz' Vorschlag in
> `docs/baukosten.md` (PR #42): Arche, Rohstoffgebäude Stufe 0, Wohngebäude, Lager, Kachelfeld, Zeitbeschleuniger.
> Erweitert am 21.12.2026 (Lutz): Bauliste, Abriss, Arche-Ausbau, rohstoffreiche Felder, Priorisierung.
> **Noch nicht drin:** Umwelt, Forschung, Wasseraufbereitung, echte Grafik (die isometrische Karte zeigt nur
> Platzhalter-Klötzchen, #44).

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

Seit 21.12.2026 läuft sie auch über GitHub Pages.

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
   (Vorschlag aus `gebaeude.md` und `baukosten.md`). Ausbau siehe Punkt 10.
2. **Startvorrat:** wie in `baukosten.json`, Kohle 0.
3. **Bauliste** (Lutz): 2 Aufträge laufen gleichzeitig, 5 warten. ❓ Kosten werden beim Einreihen abgezogen,
   Abbrechen gibt alles zurück. Ein Gebäude wird nie doppelt gleichzeitig ausgebaut; man kann nur den letzten
   Auftrag eines Gebäudes abbrechen. Während eines Ausbaus läuft das Gebäude auf der alten Stufe weiter.
4. **Arbeitskräfte:** Reichen die Bewohner nicht, laufen alle Gebäude mit demselben Anteil
   (z. B. 5 Bewohner für 9 Arbeitsplätze → alle mit 56 %).
   **Priorisierung** (Lutz, wahlweise): ❓ Jedes Gebäude hat Vorrang hoch, normal oder niedrig (Standard normal).
   Arbeitskräfte und Energie gehen zuerst an „hoch“, dann „normal“, dann „niedrig“. Achtung: Auch Windrad und
   Kraftwerk brauchen Arbeitskräfte. Stehen sie auf „niedrig“, fehlt am Ende die Energie.
5. **Energie:** Reicht sie nicht, laufen alle Verbraucher anteilig. Es zählt der schlechtere Wert aus Energie und
   Arbeitskräften (Regel aus `gebaeude.md`). Wohngebäude und Lager brauchen Energie, wirken aber immer voll.
6. **Fehlt Kohle oder Wasser**, laufen Kohlekraftwerk und Treibhaus nur so weit, wie gerade nachgefördert wird.
7. **Lagerplatz gilt für jeden Rohstoff einzeln** und für alle Rohstoffe gleich (auch Wasser, Nahrung, Kohle).
   Ist ein Lager voll, geht weitere Förderung verloren.
8. **Kacheln:** 3 Ringe (37 Kacheln) bebaubar, der nächste Ring ist als Ausblick ausgegraut. Jedes Gebäude belegt
   eine Kachel.
9. **Zeitbeschleuniger** 1×, 10×, 100× gilt pro Spieler und bleibt gespeichert, auch wenn man das Spiel schließt.
10. **Arche-Ausbau** (Lutz): ❓ jede Stufe bringt einen neuen Ring, bis Stufe 6 (= 8 Ringe). Kosten Stufe 2:
    1.000 Ferrit, 1.000 Gestein, 500 Quarzit, danach × 1,5 pro Stufe; Bauzeit nach der normalen Formel.
    Lagerplatz und Bewohner der Arche bleiben gleich.
11. **Abriss** (Lutz): ❓ sofort, 50 % der Kosten der aktuellen Stufe zurück. Nicht die Arche, nicht während
    eines Bauauftrags für das Gebäude.
12. **Rohstoffreiche Felder** (Lutz): ❓ zufällig verteilt für Ferrit, Quarzit, Gestein, Kohle und Wasser, je 2 in
    den ersten 3 Ringen und je 1 in jedem neuen Ring. Das passende Fördergebäude bringt dort +50 %.
    Andere Gebäude dürfen dort auch stehen.
13. **Grundindustrie** (Lutz, 21.12.2026). Werte pro Stunde auf Stufe 1, steigen wie alle Gebäude:

    | Gebäude | Braucht | Macht | Energie / Arbeiter | Kosten Stufe 1 | Freigeschaltet durch |
    |---|---|---|---|---|---|
    | Stahlwerk | 100 Ferrit + 50 Kohle | 50 Stahl | −60 / 8 | 400 Ferrit, 300 Gestein, 100 Quarzit | Ferritmine Stufe 3 |
    | Betonmischwerk | 100 Gestein + 50 Wasser | 75 Beton | −30 / 5 | 300 Ferrit, 200 Gestein | Steinbruch Stufe 3 |
    | Glashütte | 100 Quarzit | 50 Glas | −50 / 5 | 300 Ferrit, 200 Gestein, 100 Quarzit | Quarzitbohrer Stufe 3 |
    | Gasförderung | – | 150 Gas | −30 / 5 | 300 Ferrit, 150 Gestein | Kohlemine Stufe 3 |
    | Gaskraftwerk | 100 Gas | +200 Energie | – / 4 | 500 Ferrit, 300 Gestein, 200 Quarzit | Gasförderung Stufe 1 |
    | Gastank | – | 500 Platz für Gas | – | 300 Ferrit, 100 Quarzit | Kohlemine Stufe 3 ❓ |

    - **Gas** braucht eigene Felder (wie die anderen Vorkommen: 2 in den ersten 3 Ringen, 1 je neuem Ring) und lagert
      nur im **Gastank**. Die Arche hat keinen Gas-Platz. Die Gasförderung geht nur auf einem Gas-Feld und bekommt
      dort keinen zusätzlichen Bonus.
    - **Ab Stufe 4** kosten alle Grundgebäude zusätzlich Stahl (10 % ihrer Ferrit-Kosten), das Wohngebäude
      zusätzlich Beton (10 % der Gestein-Kosten) und das Treibhaus Glas (10 % der Quarzit-Kosten).
    - ❓ Der Gastank wird zusammen mit der Gasförderung freigeschaltet.
14. **Verbrauch der Bewohner** (Lutz, 21.12.2026): Jeder Bewohner (auch die 5 aus der Arche) braucht pro Stunde
    8 Nahrung und 10 Wasser (aus `gebaeude.md`: 0,4 und 0,5 pro Zyklus à 3 Minuten). Bei Mangel arbeiten nur
    entsprechend weniger Bewohner (halbe Nahrung → 50 % der Arbeitskräfte). Zufriedenheit und Abwandern kommen später.
15. **Gebäude umziehen** (Lutz): sofort auf eine freie Kachel, kostet 25 % der Baukosten der aktuellen Stufe.
    Nicht die Arche, nicht während eines Bauauftrags. Gebäude, die ein Vorkommen-Feld brauchen, nur auf ihr Feld.
16. **Stufe 2** (Lutz). Werte pro Stunde auf Stufe 1:

    | Gebäude | Braucht | Macht | Energie / Arbeiter | Kosten Stufe 1 | Freigeschaltet durch |
    |---|---|---|---|---|---|
    | Ölbohrturm (nur Öl-Feld) | – | 120 Öl | −40 / 6 | 500 Ferrit, 300 Gestein, 50 Stahl | Gasförderung Stufe 3 |
    | Seltene-Erden-Mine (nur SE-Feld) | – | 60 Seltene Erden | −50 / 8 | 600 Ferrit, 300 Gestein, 50 Stahl | Quarzitbohrer Stufe 5 |
    | Kunststoffwerk | 100 Öl + 25 Kohle | 50 Plastik | −50 / 6 | 400 Ferrit, 200 Gestein, 50 Stahl, 50 Beton | Ölbohrturm Stufe 1 |
    | Siliziumschmelze | 100 Quarzit | 40 Silizium | −80 / 6 | 400 Ferrit, 200 Gestein, 50 Stahl | Glashütte Stufe 3 |
    | Solaranlage | – | +60 Energie | – / 1 | 200 Ferrit, 50 Glas, 30 Silizium | Siliziumschmelze Stufe 1 |
    | Geothermiekraftwerk | – | +250 Energie | – / 4 | 600 Ferrit, 100 Stahl, 300 Beton | Gaskraftwerk Stufe 3 |

    - Öl- und Seltene-Erden-Felder sind seltener: je 1 in den ersten 3 Ringen, je 1 pro neuem Ring.
    - Öl lagert wie Gas im Gastank (Tankplatz gilt für Gas und Öl jeweils einzeln).
    - Plastik aus Öl + Kohle ist ein Vorschlag von Claude (in `rohstoffe.md` noch offen).
    - Filter / Wasseraufbereitung fehlt bewusst, weil sie zur Umwelt gehört.
17. **Rohstoffgehalt jeder Kachel** (Lutz, 21.12.2026): Jede Kachel hat für Ferrit, Quarzit, Gestein, Kohle
    und Wasser einen Gehalt. Die Mine fördert dort Grundmenge × Gehalt.
    | Stufe | Förderung | Anteil |
    |---|---|---|
    | kaum | 25 % | etwa 20 % der Kacheln |
    | wenig | 60 % | etwa 30 % |
    | normal | 100 % | etwa 40 % |
    | reich | 150 % | die Vorkommen-Felder aus Punkt 12 |
    - Der Gehalt ist zufällig, aber für jeden Spieler und jede Kachel fest. Er wird nicht weniger.
    - Gas, Öl und Seltene Erden bleiben unverändert: nur auf ihren eigenen Feldern.
    - Anzeige: Kachel antippen zeigt den Gehalt aller 5 Rohstoffe. Oben im Seitenbereich kann man den Gehalt
      eines Rohstoffs auf allen freien Kacheln einblenden. Beim Umziehen einer Mine erscheint er automatisch.
18. **Forschung** (Lutz, 21.12.2026, nach `docs/forschung.md` aus PR #47). Eigene Migration
    `20261221140000_forschung.sql` und eigener Commit, damit man sie als Ganzes zurücknehmen kann.
    - Vier Labore (je eins pro Spieler): Wirtschaft und Kolonie ab Arche Stufe 3, Energie und Umwelt ab Arche Stufe 4.
      Kosten 400 Ferrit, 200 Quarzit, 100 Gestein. ❓ Annahme von Claude: jedes Labor braucht 30 Energie und 4 Arbeiter.
    - Labor Stufe n: 10 × 1,32^(n−1) Punkte pro Stunde (mal Leistung bei Energie-/Arbeitermangel),
      Vorrat 300 × 1,5^(n−1), jede Stufe forscht 10 % schneller. Gemeinsamer Punktetopf.
      Der Vorrat ist nie kleiner als die teuerste Forschung, die man gerade starten könnte.
    - Ein Auftrag pro Labor gleichzeitig, gemeinsame Warteliste = Anzahl Labore + 1.
      Punkte und Rohstoffe werden beim Einreihen abgezogen und beim Abbrechen voll erstattet.
    - Kosten nach Stufe im Baum (Tabelle in `docs/forschung.md`). ❓ Annahmen von Claude: Stufe 3 kostet zusätzlich
      200 Silizium und 200 Plastik, Stufe 4 zusätzlich 200 Seltene Erden. Forschungen mit Stufen kosten
      150 Ferrit und 100 Quarzit (×1,5 je Stufe).
    - ❓ Zuordnung zur Stufe im Baum (Annahme von Claude): Stufe 1 = W2, W3, W7, U2, K4; Stufe 2 = W4, W5, E4, U3, K5;
      Stufe 3 = W6, E3, E5, U4, U5, K6; Stufe 4 = E6.
    - Wirkungen, die schon gehen: W1 (+5 % Grundrohstoffe), E2 (−5 % Energieverbrauch), K1 (+1 Ring),
      K2 (❓ +5 % Bewohner pro Wohngebäude), K3 (❓ Treibhaus +5 % Nahrung, −5 % Wasser), alle Freischaltungen.
      Die übrigen (Umwelt, Legierungen, Plasma, Fusion, Erkundung, Siedlerkapsel, Atemluft) stehen schon im Baum,
      wirken aber erst, wenn es die Gebäude bzw. die Umwelt gibt.
    - Schon gebaute Gebäude bleiben, auch wenn jetzt eine Forschung dafür nötig wäre.
19. **Umwelt** (Lutz, 21.12.2026). Eigene Migration `20261221150000_umwelt.sql` und eigener Commit.
    - Ein Wert für die ganze Siedlung: Ausstoß aller Gebäude minus Selbstreinigung der Natur.
      ❓ Annahme von Claude: ein fester Wert wie die Energie, er sammelt sich nicht an.
    - Ausstoß auf Stufe 1 (×1,32 je Stufe): Kohlekraftwerk 10 (stark); Kohlemine, Stahlwerk, Kunststoffwerk 5 (mittel);
      Gaskraftwerk, Ölbohrturm, Ferritmine 2 (leicht); alle anderen 0. ❓ Die Zahlen sind von Claude.
      Natur reinigt ❓ 10. Ein Kohlekraftwerk allein bleibt also noch sauber.
    - Stufen ❓: sauber unter 10 (+10 % Leistung für alle Gebäude, Lutz), belastet ab 10 (keine Folgen),
      verschmutzt ab 30 (Bewohner arbeiten 10 % schlechter, Treibhaus und Wasserpumpe −20 %),
      kritisch ab 60 (Bewohner −25 %, Treibhaus und Wasserpumpe −50 %).
    - Nachbarschaft (Lutz): Ein Wohngebäude direkt neben einem Kohlekraftwerk hat ❓ 20 % weniger Bewohner.
    - Keine Zufriedenheit (Lutz: erst mit Jan besprechen).
    - U1 Nachhaltigkeit wirkt jetzt: −5 % Ausstoß je Stufe. Kläranlage, Filter und Renaturierung kommen später.

20. **Kacheln erkunden** (Lutz, 21.12.2026). Eigene Migration `20261221160000_kacheln_erkunden.sql` und eigener Commit.
    - Die ersten 4 Ringe kennt man. Dahinter sind Rohstoffgehalt und Sonderfelder (Gas, Öl, Seltene Erden) versteckt.
      Auf der Karte steht dort „?“.
    - Erkunden braucht die Forschung K4 Erkundung (Kolonielabor). Je Stufe: +1 Erkundung gleichzeitig und 10 % schneller.
    - Kosten: 50 Ferrit + 10 Forschungspunkte. Dauer: 5 Min. in Ring 5, je weiterem Ring 2 Min. mehr.
    - Eigene Erkundungsliste (in der Box mit den Bauaufträgen), mit Abbrechen (Kosten kommen zurück).
      ❓ Annahme von Claude: 5 Warteplätze wie bei der Bauliste.
    - Blind bauen geht: Eine Mine auf unerkundetem Feld zeigt nur den Gehalt ihres Rohstoffs.
    - ❓ Annahme von Claude: Gebäude für Sonderfelder (Gasförderung, Ölbohrturm, Seltene-Erden-Mine) nur auf erkundeten Kacheln,
      sonst wüsste man ja nicht, wo das Feld ist.
    - Erkunden geht nur innerhalb der bebaubaren Ringe (Grenze bleibt die Arche-Stufe).

21. **Laborstufe als Voraussetzung** (Lutz, 21.12.2026 abends). Eigene Migration `20261221170000_laborstufe.sql`.
    - Es zählt das eigene Labor der Forschung. Baum-Stufe 1/2/3/4 braucht Laborstufe 1/3/6/10.
    - Forschungen mit Stufen (z. B. Effizienter Bergbau, Erkundung): Stufe n braucht Laborstufe n.
    - Im Forschungsbaum steht dann z. B. „Braucht Wirtschaftslabor Stufe 3.“

22. **Welt aus einem Seed** (Jan, 22.12.2026, #49). Eigene Migration `20261222100000_welt_seed.sql`.
    - Jeder Spielstand hat einen Ort mit einem Seed. Vorkommen und Rohstoffgehalt werden daraus berechnet.
      Anzahl der Felder und Anteile bleiben wie in Punkt 12, 16 und 17.
    - Bestehende Spielstände behalten Vorkommen und Gehalt.
    - ❓ Beim Neustart gibt es einen neuen Seed, also eine ganz neue Welt. Bisher wurden nur die Vorkommen
      neu verteilt, der Gehalt blieb gleich.

23. **Forschung und Erkundung brauchen Arbeiter und Energie** (Lutz, 22.12.2026). Migration `20261222120000_auftragsbedarf_leistung.sql`.
    - Laufende Forschung: Baum-Stufe 1/2/3/4 braucht 5/10/20/40 Arbeiter und 20/40/80/160 Energie.
      Forschungen mit Stufen zählen nach der nötigen Laborstufe (1–2 → wie Stufe 1, 3–5 → 2, 6–9 → 3, ab 10 → 4).
    - Jede laufende Erkundung braucht 3 Arbeiter und 10 Energie.
    - Sie bekommen, was die Gebäude übrig lassen. Neue starten von selbst, sobald genug frei ist (bis dahin Hinweis in der Liste,
      abbrechen geht). Fehlt während des Laufens etwas, pausieren sie und laufen später an derselben Stelle weiter.
24. **Gebäude drosseln** (Lutz, 22.12.2026): 0/25/50/75/100 %. Produktion, Verbrauch, Arbeiter, Energie und
    ❓ Umweltbelastung sinken gleich stark. Die Priorität bleibt zusätzlich.
25. **Erkundungskosten je Ring** (Lutz, 22.12.2026): Ring 5 = 50 Ferrit + 10 Punkte, je weiterem Ring 20 % mehr (gerundet).
26. **Anzeige** (Lutz, 22.12.2026): Forschungsbaum als Netz (Skilltree), Zahlen mit höchstens einer Nachkommastelle,
    „Aufträge“ als aufklappbarer Reiter mit Bau, Forschung und Erkundung.
27. **Kontinent-Ansicht** (Lutz, 22.12.2026, Konzept docs/kontinent.md): jeder Spieler hat einen eigenen Kontinent mit
    61 großen Feldern (4 Ringe um die Hauptsiedlung). Bekannt sind am Anfang das eigene Feld und die 6 Nachbarn, der Rest
    liegt im Nebel. Das Gelände wird aus dem Seed berechnet. ❓ Geländearten See, Ebene, Wald, Hügel, Gebirge
    (Vorschlag von Claude); das Feld der Hauptsiedlung ist immer Ebene. Knopf „Kontinent“ oben, zurück über „Siedlung“
    oder das Haus.
28. **Erkundungstrupps** (Lutz, 22.12.2026, Konzept docs/kontinent.md): neue Forschung „Erkundungstrupps“ (Kolonielabor,
    Stufe 2 im Baum, braucht K4) schaltet das Expeditionszentrum frei (nur einmal, 1 Trupp je Stufe, höchstens 5).
    Trupp ausbilden: 300 Ferrit + 100 Stahl, 20 Minuten. ❓ Ausbildung einer nach dem anderen. Reise nur zu Feldern im Nebel,
    die an erkundetes Gebiet grenzen: 1 Stunde und 100 Nahrung + 100 Wasser je Feld Entfernung, unterwegs fehlen
    5 Arbeitskräfte (❓ Losschicken nur, wenn 5 frei sind; die Zahl ist eine Regel und leicht änderbar).
    Risiko: 15 % später zurück (❓ 50 % länger), 2 % (Nachbarfeld) bis 4 % (Ring 4) Trupp verloren, dann bleibt das Feld im
    Nebel. Danach ein kurzer Bericht. Noch nicht dabei: Funde, Höhlen (Schritt 3), Geländefahrzeuge und Sicherheitsausrüstung.
29. **Höhlen** (Lutz, 22.12.2026, Konzept docs/kontinent.md): ❓ etwa jedes vierte Feld hat eine Höhle (aus dem Seed, nie auf
    See). Kommt ein Trupp an (nach der halben Reisezeit), fragt er: untersuchen oder weiterziehen? Untersuchen: 8 % Risiko,
    den Trupp zu verlieren, statt des normalen Risikos; dafür 500 bis 1.500 eines Rohstoffs (❓ Ferrit, Quarzit, Gestein
    oder Kohle). Ohne Antwort zieht der Trupp weiter. ❓ Eine nicht untersuchte Höhle ist danach weg. Offene Fragen
    zeigt ein ❗ am Knopf „Kontinent“ und auf der Karte.
30. **Umbau für mehrere Siedlungen** (Kontinent Schritt 4, technisch, für Spieler unsichtbar): Gebäude, Lager und
    Aufträge gehören zu einer Siedlung. Die Hauptsiedlung behält die Kennung des Spielers, darum bleiben alle Spielstände
    gleich. Forschungen, Kontinent, Trupps und Reisen gehören dem Spieler. Forschungsaufträge und Forschungspunkte liegen
    in der Siedlung mit den Laboren, Trupps nutzen Vorräte und Arbeitskräfte der Siedlung mit dem Expeditionszentrum.
    Expeditionszentrum und Labore gibt es nur einmal pro Spieler.
31. **Siedlerkapsel und weitere Siedlungen** (Kontinent Schritt 5): Forschung Siedlerkapsel (K5, braucht jetzt K1 und
    Erkundungstrupps). Kapsel im Expeditionszentrum: 5.000 Ferrit, 3.000 Gestein, 500 Stahl, 4 Stunden, jede weitere das
    Doppelte (❓ eine nach der anderen). Reise 1 Stunde pro Feld. Ziel: ein erkundeter Siedlungsplatz (❓ etwa jedes zweite
    Feld mit Ebene, Wald oder Hügel, mindestens ein Feld Abstand zu anderen Siedlungen; Trupps melden ihn im Bericht).
    Die neue Siedlung startet mit kleiner Arche, 3 Ringen und Startvorrat, ihre Nachbarfelder sind bekannt. Höchstens
    4 Siedlungen und zusammen 610 Kacheln; eine Siedlung höchstens 10 Ringe. Wechseln über die Kontinent-Karte.
    Landvermessung hat 2 Stufen und wirkt nur in der Siedlung mit dem Kolonielabor; darüber fallen unbebaute Ringe weg.
    Alle Siedlungen laufen mit demselben Zeitfaktor.
32. **Transporte** (Kontinent Schritt 6): Logistikzentrum (500 Ferrit, 300 Gestein, 100 Stahl; −30 Energie, 4 Arbeiter;
    mit der Forschung Siedlerkapsel), 1 Transporter je Stufe, Ladung 1.000, +32 % je Stufe. Fahrzeit 30 Minuten pro Feld.
    Unterwegs bindet ein Transporter 10 Arbeiter und ❓ 20 Energie der Startsiedlung und fährt ❓ danach leer zurück.
    Einzelne Lieferungen und feste Routen („alle X Stunden“) im eigenen Menüpunkt „Transporte“. ❓ Fehlt bei einer Route
    etwas, fällt die Fahrt aus und es gibt einen Hinweis. Es geht nichts verloren.
33. **Schwerpunkte und reiche Lagen** (Kontinent Schritt 7): Eine Siedlung mit höchstens 5 Ringen wählt Bergbau,
    Industrie oder Landwirtschaft und produziert dort 20 % mehr. Wächst sie über 5 Ringe, ruht der Bonus. ❓ Die erste Wahl
    ist kostenlos und gilt sofort. Wechseln kostet 5.000 Ferrit und 500 Stahl und braucht 12 Stunden Umstellung ohne Bonus.
    ❓ Zuordnung: Bergbau = Minen, Bohrer, Steinbruch, Gas- und Ölförderung; Industrie = Stahl, Beton, Glas, Kunststoff,
    Silizium; Landwirtschaft = Treibhaus und Wasserpumpe. ❓ Etwa jedes fünfte Feld auf dem Kontinent ist reich an Öl, Gas
    oder Seltenen Erden (auf der Karte am Boden und am Kürzel zu erkennen, siehe Punkt 43; aus dem Seed). Eine Siedlung dort fördert davon ❓ 50 % mehr. Die Hauptsiedlung
    in der Mitte hat keine reiche Lage, bestehende Spielstände ändern sich also nicht.

## Später (Lutz, 21.12.2026)

- Erschöpfung: Der Gehalt einer Kachel nimmt beim Abbauen ab (vorgemerkt von Lutz, 21.12.2026).

## Offen
34. **Kontinent isometrisch und mit eigener Form** (Wunsch von Lutz nach dem ersten Test, 22.12.2026): Die Kontinentkarte
    ist jetzt 3D wie die Siedlung (ziehen = drehen, Mausrad oder zwei Finger = zoomen). Jeder Kontinent hat aus dem Seed
    eine eigene, meist langgestreckte Form mit unregelmäßiger Küste. ❓ Etwa 75 Felder (63 bis 87), 1,5- bis 2,5-mal so
    lang wie breit. Die Hauptsiedlung und ihre Nachbarn gehören immer dazu. Bestehende Spielstände bekommen die neue Form,
    erkundete Felder, Siedlungen und Ziele unterwegs bleiben dabei erhalten. Das Verlust-Risiko eines Trupps steigt jetzt
    bis zum äußersten möglichen Feld (8 Felder) auf 4 %, auf 4 Felder Entfernung sind es knapp 3 %.
35. **Forschungsbaum kompakter**: In den Kästen stehen nur noch Name, Stand und der Knopf. Beschreibung, Kosten, Dauer,
    Bedarf und Voraussetzungen erscheinen im Hinweis am Mauszeiger, am Handy beim Antippen des Kastens.
36. **Stromtrassen und Wege** (Konzept docs/trassen-wege.md aus PR 58, Go von Lutz nach Absprache mit Jan, 22.12.2026):
    Gebäude arbeiten nur, wo Strom ankommt. Die Arche versorgt ihre Nachbarfelder, eine Trasse auf versorgtem Gebiet ihr
    Feld und die Nachbarn. Ohne Strom steht ein Gebäude still, auch Kraftwerke, Wohngebäude und Lager (im Lager geht
    nichts verloren). Wege belegen eine freie Kachel. Hängen sie über andere Wege an der Arche oder an einem Lager
    (Wunsch von Lutz), arbeiten Produktionsgebäude und Labore daneben besser. Bedienung: Knopf „Stromtrassen und Wege“,
    Anfang und Ende antippen, das Spiel schlägt die günstigste Strecke vor. Gebaut wird sofort, Abriss gibt die Hälfte
    zurück. Umspannwerk (Go von Lutz, 22.12.2026): Trassen wirken nur bis 5 Felder um die Arche oder um ein
    angeschlossenes Umspannwerk. Das Umspannwerk belegt eine Kachel, braucht selbst eine Trasse, versorgt seine Nachbarn
    und reicht je Stufe ein Feld weiter; Umspannwerke dürfen aneinanderhängen. Bestehende Spielstände haben kostenlos
    Trassen bis zu jedem Gebäude bekommen, wo nötig auch ein Umspannwerk (Stufe 1). Alle ❓ von Claude:
    - Ab Spielbeginn nötig (Regel `strom_ab_arche_stufe` = 1; höher gesetzt, braucht man Trassen erst ab dieser Arche-Stufe).
    - Kosten: Trasse 20 Ferrit + 10 Quarzit, Hochspannung + 10 Stahl (2 Felder weit), Weg 30 Gestein (+10 %),
      Straße + 20 Beton (+15 %), Magnetbahn + 20 Stahl + 10 Seltene Erden (+20 %). Der beste Weg daneben zählt.
    - Neue Forschungen: Hochspannung (Energielabor, braucht Metallurgie), Straßenbau (Wirtschaftslabor, braucht Baustoffe),
      Magnetbahn (Wirtschaftslabor, braucht Straßenbau und Tiefbohrung).
    - Der Bonus gilt für alles, was Rohstoffe erzeugt, und für Forschungspunkte, nicht für Energie.
    - Ein Lager zählt für Wege nur, wenn es fertig ist und Strom hat. Der Gastank zählt nicht.
    - Umspannwerk: 400 Ferrit, 200 Quarzit, 100 Stahl, höchstens Stufe 5 (9 Felder), keine Energie, keine Arbeiter,
      keine Forschung nötig.
37. **Planet als Globus** (Go von Lutz, 23.12.2026, Konzept `docs/planet.md`, Schritt 1). Migration `20261223162139_planet_globus.sql`.
    - Knopf „Planet“ oben: drehbare Kugel (ziehen = drehen, Mausrad oder zwei Finger = zoomen, Pfeiltasten gehen auch).
      Ein Klick auf den eigenen Kontinent öffnet die Kontinentkarte. Rechts steht der Steckbrief des Planeten.
    - Der Planet hat 5 Kontinente. Lage, Zone und Größe kommen aus dem Seed, der Startkontinent liegt in der gemäßigten
      Zone. Sichtbar ist nur der Startkontinent, die anderen vier liegen unter Wolken, bis der Satellit sie aufdeckt (Punkt 39).
    - Der Umriss auf dem Globus ist derselbe wie auf der Kontinentkarte. Erkundete Felder zeigen ihr Gelände.
    - ❓ Annahmen von Claude: Breitengrade der Zonen, Größe der Kontinente auf der Kugel (27, 22 oder 17 Grad), jede Zone
      kommt mindestens einmal vor. Alles steht in der Tabelle `regeln`, Bereich `planet`.
    - Die Stärken der Zonen bei den Rohstoffen wirken auf neuen Kontinenten (Punkt 39).
38. **Raumfahrtlabor, Raffinerie und Treibstoff** (Go von Lutz, 23.12.2026, Konzept `docs/planet.md`, Schritt 2). Migration `20261223182854_planet_raumfahrt.sql`.
    - Raumfahrtlabor: ab Arche Stufe 5, Kosten wie die anderen Labore, nur einmal. Es bringt wie jedes Labor Forschungspunkte
      und einen Platz mehr in der Warteliste.
    - Sechs Forschungen im Forschungsbaum. Treibstofftechnik (braucht Gastechnik) schaltet die Raffinerie frei. Die übrigen
      fünf wirken auf Startrampe, Satellit und Landefähre (Punkt 39).
    - Raffinerie: macht aus 100 Gas 50 Treibstoff pro Stunde, 500 Ferrit, 300 Gestein, 100 Stahl, −60 Energie, 6 Arbeiter,
      Umwelt +5 ❓. Treibstoff lagert wie Gas und Öl nur im Gastank (500 je Rohstoff auf Stufe 1).
    - Ist der Tank voll, verbraucht die Raffinerie weiter Gas, wie alle anderen Fabriken bei vollem Lager auch. Dann die
      Leistung senken.
39. **Satellit, Landefähre und neue Kontinente** (Go von Lutz, 23.12.2026, Konzept `docs/planet.md`, Schritte 3 bis 5). Migration `20261223193823_planet_erkunden.sql`.
    - Startrampe: nach Raketentechnik, Baumenü „Forschung und Raumfahrt“. Nur einmal, 1.000 Ferrit, 1.000 Beton, 500 Stahl,
      −80 Energie, 10 Arbeiter. Jede Stufe macht Satellit und Fähre 10 % schneller.
    - Satellit: in der Ansicht „Planet“ bauen (500 Stahl, 300 Silizium, 200 Plastik, 500 Treibstoff, 4 Std.). Er startet von
      selbst und deckt den Planeten in 48 Std. von Süd nach Nord auf. Die Wolken verschwinden, die Kontinente erscheinen
      nacheinander.
    - Landefähre: auf der Karte eines entdeckten Kontinents losschicken (1.000 Stahl, 300 Silizium, 300 Plastik,
      1.000 Treibstoff, 2 Std.). Sie bringt einen bereiten Trupp hin, der dort bleibt und von der Mitte aus erkundet. Eine
      fertige Siedlerkapsel fliegt mit einer eigenen Fähre zu einem erkundeten Platz.
    - Bezahlt wird aus dem Lager der Siedlung mit der Startrampe.
    - Siedlungen: insgesamt 4 und 1 je entdecktem Kontinent, dazu die Höchstzahl und der Kachelvorrat je Kontinent.
      Ab der zweiten Siedlung gibt es oben eine Liste zum Wechseln.
    - Reiche Lagen folgen auf neuen Kontinenten der Klimazone. Transporter fahren nicht übers Meer.
40. **Ansichten erst nach Freischaltung** (Wunsch und Go von Lutz, 24.12.2026). Nur Browser, keine Migration, keine Spielregel geändert.
    - Am Anfang sieht man nur die Siedlung. Dazu kommen: Umwelt mit dem ersten fertigen Gebäude, das die Umwelt belastet
      (meist die Ferritmine), Forschung, sobald ein Labor baubar ist (Arche Stufe 3), Kontinent, sobald das
      Expeditionszentrum baubar ist (Forschung Erkundungstrupps), Planet, sobald das Raumfahrtlabor baubar ist (Arche Stufe 5).
    - ❓ Transporte erscheinen mit der zweiten Siedlung auf demselben Kontinent (Annahme von Claude, vorher ist das Fenster leer).
    - Jedes Mal erscheint unter der Kopfzeile ein Hinweis „Neu: …“, bis man ihn wegtippt oder die Ansicht öffnet. Auf einem
      Gerät, auf dem man zum ersten Mal spielt, gibt es für schon Freigeschaltetes keine Hinweise.
    - Gesperrte Gebäude im Baumenü bleiben wie bisher ausgegraut sichtbar.
    - Oben in der Leiste stehen nur Rohstoffe, die schon in der Produktion sind (Wunsch von Lutz, 24.12.2026). ❓ Außerdem
      alles, wovon man etwas besitzt, und was ein fertiges Gebäude oder die Bewohner verbrauchen, damit man einen Mangel sieht.
41. **Wege und Trassen im neuen Aussehen** (Wunsch und Go von Lutz, 24.12.2026, Stil nach Jans Vorlage „Planetenoberflächen“). Nur Browser,
    keine Migration, keine Spielregel und keine Kosten geändert. Code: `src/netzbau.js`.
    - Weg = Platten mit Bodenlichtern, Straße = Fahrbahn mit Lichtkanten, Magnetbahn = leuchtende Schiene mit Spulenbögen. Wege verbinden
      sich mit Nachbarwegen und bekommen eine Zufahrt zu Gebäuden daneben. Hochspannung hat höhere Masten und zwei Leitungen.
    - Trassen sind bewusst klein und gedämpft (Wunsch von Lutz, 24.12.2026) und leuchten nur im Modus „Stromtrassen und Wege“ voll. Liegen sie
      flächig nebeneinander, wird jeder Mast nur einmal angeschlossen gezeichnet statt mit allen Nachbarn. Das ist nur Optik.
    - Licht an = angeschlossen, Licht aus = nicht angeschlossen (Wege ohne Bonus, Trassen ohne Strom).
    - Das Aussehen folgt aus Steckbrief und Klimazone: arktisch mit Heizstreifen, Füßen und Isolierscheiben, trocken sandfarben mit
      Sonnensegeln, tropisch grünlich und angehoben. Der Startkontinent ist gemäßigt.
    - Schon vorbereitet, im Spiel erst mit anderen Planeten zu sehen: Röhren über den Wegen ohne atembare Luft, geschützte Leitungen
      bei Hitze und hohem Druck, Schwimmkörper auf Ozeanwelten, Schwebetechnik auf Gasriesen.
    - ❓ Annahmen von Claude: alle Farben und Bauteile, und um wie viel Grad sich die Zonen fürs Aussehen unterscheiden
      (tropisch +13, trocken +17, arktisch −35).
    - Vorschau aller Varianten ohne Anmeldung: `werkzeuge/vorschau-netz.html`
      (https://schrontz.github.io/browser-space-game-working-title/werkzeuge/vorschau-netz.html).
42. **Bodentexturen für Kacheln, Kontinent und Planet** (Go von Lutz, 24.12.2026, nach Jans Entwurf „Planetenoberflächen“). Nur Browser,
    keine Migration, keine Spielregel geändert.
    - Siedlung und Kontinent: Der Boden läuft ohne Kanten über die Kacheln, das Raster ist nur noch eine feine Linie. Er richtet sich
      nach Steckbrief und Klimazone (gemäßigt, tropisch, trocken, arktisch). Um den Kontinent liegt Meer mit flacher Küste.
    - Unerkundete Felder liegen im Schatten, erst das Erkunden zeigt den Boden (Wunsch von Lutz).
    - Planet: dieselben Muster auf der Kugel, dazu Lufthülle und Wolken. Unerkundetes Land ist als dunkler Umriss zu sehen.
    - Gebäude bleiben Platzhalter, ohne Schattenwurf. Lutz und Jan besprechen sie gemeinsam. Die Karte bleibt drehbar.
    - ❓ Annahmen von Claude: leuchtende Ränder für gewählt (türkis), Strom (gelb), geplante Strecke (grün) und erreichbar
      (hellblau); Bäume, Felsen und Berge auf dem Kontinent; Temperatur der Zonen (tropisch +13 °C, trocken +17 °C, arktisch −35 °C).
    - Andere Planetentypen (z. B. Eis, Lava, Wüste) sind vorbereitet, im Spiel gibt es bisher nur die Heimat.
      Ansehen: `werkzeuge/vorschau-netz.html`.
43. **Vorkommen am Boden sichtbar** (Wunsch von Lutz, 24.12.2026). Nur Browser, keine Migration, keine Spielregel geändert.
    - Kacheln mit einem Vorkommen zeigen es im Boden: Ferrit rostrote Erzadern, Quarzit helle Kristalle, Gestein Geröll, Kohle
      schwarze Flöze, Wasser ein Teich, Gas gelbe Kruste mit Löchern, Öl schwarze Lachen, Seltene Erden leuchtende violette Adern.
    - Genauso auf dem Kontinent bei den reichen Lagen. Dort steht jetzt das Kürzel des Rohstoffs (Ö, Ga, SE …) statt 💎.
    - Wasser ist auf kalten Böden zugefroren, auf sehr heißen Planeten eine Salzkruste.
    - Unerkundete Felder verraten nichts, der Server schickt ihre Vorkommen nicht mit.
    - ❓ Annahmen von Claude: alle Farben und Formen. Die Kürzel bleiben zusätzlich stehen.
44. **Grafik wählbar: „Detailliert“ oder „Einfach“** (Go von Lutz, 24.12.2026). Nur Browser, keine Migration, keine Spielregel geändert.
    - Umschalten im Menü ⋯ oben, wirkt sofort in Siedlung, Kontinent und Planet. Voreingestellt ist „Detailliert“.
    - „Einfach“ sieht aus wie das Grundgerüst vor den Texturen: dunkle Kacheln, Wege als farbige Kacheln, Kontinent und
      Planet in schlichten Farben. Alle Spielinformationen bleiben sichtbar, Vorkommen zeigt das Kürzel (F, W, Ö …).
    - Gezeichnet wird immer nur die gewählte Stufe. Bei „Einfach“ werden die aufwendigen Bodentexturen gar nicht erst gemalt.
    - Die Wahl merkt sich der Browser, nicht das Spielkonto: Auf einem anderen Gerät wählt man neu.
    - ❓ Annahmen von Claude: Masten und Leitungen sind auch bei „Einfach“ klein und gedämpft (wie von Lutz bei „Detailliert“
      gewünscht) und leuchten nur beim Verlegen. Unerkundete Kacheln sind etwas dunkler, Wege ohne Anschluss auch.
45. **Sonnensystem ansehen** (Go von Lutz, 24.12.2026, `docs/sonnensystem.md`). Braucht die Migration `20261224222542_sonnensystem.sql`.
    - Jeder Spieler hat sein eigenes Sonnensystem aus dem Seed: vier Arten von Sonnen, am Start drei davon, mit 5 bis 8 Planeten.
      Bestehende Spielstände bekommen ihres automatisch dazu, an der Heimat ändert sich nichts.
    - Knopf „Sonnensystem“ oben, sobald der eigene Satellit in der Umlaufbahn ist ❓. Vor der Migration bleibt er unsichtbar.
    - Klick auf einen Planeten zeigt Typ, Umlaufzeit, Entfernung, nächste Annäherung und Steckbrief. „Zeitraffer ansehen“ ist nur eine Vorschau.
    - Ein Heimatjahr dauert 14 Tage, der längste Umlauf 89 Tage (Wunsch von Lutz: höchstens 1 bis 3 Monate).
    - Nur ansehen: Hinfliegen und Besiedeln besprechen Lutz und Jan noch.
    - Aussehen wie die übrigen Ansichten (Wunsch von Lutz): „Detailliert“ nimmt dieselben Bodenmuster, Farben, Wolken und dieselbe
      Lufthülle wie Karte und Planet, „Einfach“ bleibt bei einer Farbe je Planet. Wo auf einem Planeten Land und Meer liegen, ist hier nur Optik.
    - ❓ Annahmen von Claude: Planeten heißen vorerst „Planet 1“, „Planet 2“ …; Farben und Größen in der Ansicht.
46. **Ringmenü auf der Karte** (Idee von Jan, von Lutz freigegeben, 25.12.2026). Nur Browser, keine Migration, keine Spielregel geändert.
    - Tipp auf eine Kachel öffnet einen Ring aus Sechsecken mit sechs Bereichen: Rohstoffe, Verarbeitung, Energie, Wohnen und Lager,
      Wege und Transport, Forschung und Raumfahrt. Der zweite Ring zeigt die Gebäude, der gewählte Bereich bleibt markiert, die anderen werden blasser.
    - Ein Tipp auf ein Gebäude zeigt Kosten und Wirkung in der Seitenleiste, erst der Knopf „Bauen“ baut.
    - Was hier nicht geht, hat ein Schloss und nennt beim Antippen den Grund. Orange Schrift: Es fehlen Rohstoffe, oder die Bauliste ist voll.
    - Auf Gebäuden: Ausbauen, Betrieb (Leistung und Vorrang), Strom, Umziehen, Abreißen, bei Laboren die Forschung. Auf Wegen: Ausbauen,
      Strecke, Abreißen. Unerkundete Kacheln: Erkunden oder Bauen.
    - Die Seitenleiste zeigt nur noch die Eigenschaften der Kachel. Am Handy ist die Karte dafür etwas höher.
    - Schließen: Kreuz in der Mitte, Esc oder ein Tipp neben die Karte. Kontinent und Planet sind unverändert.
    - Nachbesserung (Rückmeldung von Jan, 25.12.2026): Nach dem Bau einer Strecke aus dem Ring heraus ist das Verlegen beendet, ein Tipp
      öffnet wieder das Menü. Auf einem leeren Weg gibt es „Bauen“ mit Schloss: Der Weg muss erst weg, das geht direkt dort, danach
      erscheinen die Bereiche. Ein Tipp neben die Karte hebt die Auswahl auf. Wechselt man die Siedlung oder Ansicht, ist ein begonnener Umzug abgebrochen.
47. **Zeitrechnung repariert** (Spiel-Check vom 26.12.2026, abgesprochen von Jan und Lutz, 27.12.2026). Braucht die Migration `spielstand_nachholen`.
    - Wer lange weg war und Routen nutzt, kann wieder laden. Dauert das Nachrechnen länger als 3 Sekunden, geht es in Etappen weiter,
      dazu erscheint „Deine Siedlungen holen die Zeit … nach“. Bauen und andere Spielzüge gehen erst danach.
    - Lieferungen und fertige Forschungen wirken auch offline zum richtigen Zeitpunkt in allen Siedlungen.
    - Zwei Tabs oder Geräte gleichzeitig stören sich nicht mehr.
    - ❓ Höchstens 20 feste Routen je Siedlung, als Schutz vor Überlast (Spielwert `routen_max`).
48. **Nachholen und Laden schneller** (vorgeschlagen und von Jan und Lutz freigegeben, 27.12.2026). Braucht die Migration `bilanz_zwischenspeicher`.
    - Der Server merkt sich Stromnetz, Umwelt, Boni und Gebäudewerte, bis sich etwas daran ändert. Keine Spielregel und keine Zahl geändert.
    - Lange Abwesenheit mit vielen Routen ist im Test etwa 4-mal so schnell nachgeholt.
49. **Höhlen selbst erkunden** (Go von Lutz, 27.12.2026). Braucht die Migration `hoehlen_selbst_erkunden`.
    - Offene Höhlen tragen auf der Kontinentkarte ein 🕳️. Auch früher übersprungene Höhlen sind wieder da.
    - „Selbst erkunden“ öffnet ein 2D-Spiel von oben: Rohstoffe abbauen, Steinschlag ausweichen, rechtzeitig zum Ausgang.
      „Würfeln“ entscheidet wie bisher der Zufall (8 % Risiko, 500 bis 1.500). „Später“ lässt die Höhle offen.
    - ❓ Selbst erkundet liegen 1.000 bis 1.500 darin (Spielwerte `hoehle_selbst_min`, `hoehle_selbst_max`).
    - ❓ Für eine offene Höhle braucht es nur einen bereiten Trupp auf dem Kontinent, keine neue Reise. Auf einer laufenden Reise geht
      der Trupp vor Ort hinein und bringt die Funde bei der Rückkehr mit.
    - ❓ Ohne Funde, nach „Abbrechen“ oder nach einem Einsturz bleibt die Höhle offen. Wer die Seite mittendrin schließt, fängt von vorn an.
    - Das 2D-Spiel läuft im Browser. Der Server begrenzt die Beute, kann einen verschwiegenen Einsturz aber nicht erkennen.
      Vor einer Öffnung für fremde Spieler noch einmal ansehen.
    - Das Tor tief in der Höhle war zuerst ein Platzhalter, seit Punkt 52 geht es auf.
50. **Bestätigen am Ringmenü, Produktionsübersicht, Menü auf dem Kontinent** (Wünsche und Go von Lutz, 27.12.2026). Nur Browser, keine Migration, keine Spielregel geändert.
    - Kosten und Knopf stehen jetzt in einem Kärtchen direkt neben dem Ringmenü, für alle Aktionen: bauen, ausbauen, abbrechen, umziehen,
      abreißen, erkunden, Wege und Trassen. Eine gezeichnete Strecke bestätigt man an ihrem Ende. Rechts stehen weiter die ausführlichen Werte.
    - Knopf „Produktion“ neben den Rohstoffen: je Rohstoff, was die Gebäude fördern, was Kachel, Weg, Forschung, Umwelt und Schwerpunkt oder
      reiche Lage dazu bringen, was durch Drosselung oder Mangel verloren geht, der Verbrauch und was übrig bleibt, auch bei vollem Lager.
      Ein Tipp auf den Rohstoff zeigt die einzelnen Gebäude. Es gilt immer die gerade gezeigte Siedlung.
    - Kontinent: Ein Tipp auf ein Feld öffnet dort das Menü mit den Möglichkeiten des Feldes, z. B. „Erkunden“ mit Dauer, Kosten und Risiko.
      Ist ein Trupp unterwegs, steht die Restzeit direkt am Feld.
    - Der Reiter „Aufträge“ ist auf allen Ebenen oben links: Siedlung, Kontinent, Planet und Sonnensystem.
    - Am Handy hat das Kärtchen keinen Platz, dort bleiben Kosten und Knopf in der Seitenleiste unter der Karte.
    - ❓ Annahmen von Claude: Zum zweiten Tipp auf das Haus („zur Siedlung“) gibt es jetzt den Eintrag „Besuchen“ im Menü.
51. **Funde aus Höhlen, Schritt 1** (Go von Lutz, mit Jan besprochen, 28.12.2026, `docs/funde.md`). Braucht die Migration `funde_aus_hoehlen`,
    danach werden die echten Texte direkt in Supabase geladen (nicht im Repo, damit niemand sie vorab liest).
    - Jede erfolgreich untersuchte Höhle gibt zusätzlich einen Schnipsel der Geschichte. Er steht gleich im Bericht am Feld, auf einer
      Reise erst nach der Rückkehr des Trupps.
    - Neue Ansicht „Funde“ ab dem ersten Fund, mit Wissen in Prozent und allen gefundenen Texten.
    - ❓ Schon untersuchte Höhlen bekommen ihren Fund nachträglich.
52. **Das Tor in der Höhle, Schritt 2 der Funde** (Go von Lutz, mit Jan besprochen, 28.12.2026, `docs/funde.md`). Nur Browser, keine Migration.
    - Das Tor an der tiefsten Stelle geht mit „Aktion“ auf. Dahinter liegen ein Teil der Rohstoffe und der Fund. Lesen kann man ihn, wenn der
      Trupp heil zurück ist.
    - ❓ Die Gesamtmenge an Rohstoffen bleibt gleich, ein Teil davon liegt jetzt hinter dem Tor.
    - ❓ Wer das Tor nicht findet, bekommt den Fund trotzdem.
53. **Forschung „Alte Sprache“, Schritt 3 der Funde** (Go von Lutz, mit Jan besprochen, 28.12.2026, `docs/funde.md`). Migration `alte_sprache`.
    - Fünf Stufen im Kolonielabor. Mit jeder Stufe werden mehr Wörter in lückenhaften Funden lesbar, auch in schon gefundenen.
    - Sie erscheint erst, wenn man den ersten lückenhaften Fund hat.
    - ❓ Kosten, Dauer und Laborstufe folgen den Regeln der anderen Forschungen mit Stufen (Stufe 5 braucht Kolonielabor Stufe 5).
54. **Technik-Funde helfen der Forschung, Schritt 4 der Funde** (Go von Lutz, mit Jan besprochen, 28.12.2026, `docs/funde.md`). Migration `technik_funde`.
    - Jeder der 12 Funde der Stufe „Technik“ macht eine bestimmte Forschung einmalig 20 % billiger. Der Rabatt steht am Fund und im Forschungsbaum.
    - ❓ Er gilt für Punkte und Rohstoffe der nächsten Stufe, nicht für die Dauer. Wer abbricht, bekommt ihn zurück.
    - ❓ Ist die Forschung schon fertig, gibt es Forschungspunkte: 20 % der Punkte ihrer höchsten Stufe. Das gilt auch für schon gefundene.
55. **Vereinfachte Ansicht am Handy** (Wunsch und Go von Lutz, mit Jan abgestimmt, 28.12.2026). Nur Browser, keine Migration, keine Spielregel geändert.
    Am Laptop, am Tablet und in schmalen Fenstern bleibt alles wie bisher.
    - Die Karte füllt den Bildschirm. Unten stehen nur Karte, Produktion, Aufträge, Forschung und Mehr, quer gehalten links.
    - Ein Finger verschiebt die Karte, zwei Finger zoomen und drehen. Das Ringmenü bleibt, Kosten und Knopf stehen darunter.
    - Wege und Trassen: Karte schieben, bis das Ziel im Kreuz liegt, dann „Bauen“.
    - Oben links wechselt man zu Kontinent, Planet, Sonnensystem und zu anderen Siedlungen.
    - Die alte Ansicht gibt es weiter: „Mehr“ → „Handy-Ansicht: Alt“, zurück über das Menü ⋯. Das merkt sich jedes Handy selbst.
    - ❓ Annahmen von Claude: Als Handy zählt, was mit dem Finger bedient wird und an der kurzen Seite unter 600 Pixel hat. Am Handy
      sind hohe Gebäude niedriger gezeichnet, und Schilder, die sich überdecken würden, fehlen, bis man näher heranzoomt.
