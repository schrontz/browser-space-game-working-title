# CLAUDE.md – Anleitung für jedes Claude, das an diesem Repo arbeitet

> Lies diese Datei zu Beginn jeder Session vollständig. Lies danach `docs/stand.md`.
> Du erinnerst dich nicht an frühere Sessions oder Calls – alles, was zählt, steht im Repo.

## Worum geht's

**Projekt:** Browser Space Game (Arbeitstitel)
**Kurzbeschreibung:** [1–2 Sätze: Was für ein Spiel ist das, was macht man darin?]
**Details:** siehe `docs/konzept.md`

## Team

- **Jan** (GitHub: schrontz) – Repo-Owner, etwas Erfahrung mit Claude und GitHub
- **Lutz** (GitHub: LutzH17) – Einsteiger bei Claude und GitHub, lernt beides in diesem Projekt

Beide schreiben Code ausschließlich mit Claude, jeder mit seinem eigenen Claude-Konto.
Abstimmung läuft per Videocall oder Chat – Entscheidungen von dort landen in `docs/stand.md`.

## Backlog

> Neues System seit 18.12.2026: **Themen statt Einzel-Ideen, immer nur ein Thema aktiv, Gedanken in `docs/notizen.md`.**

### Die drei Orte

| Was | Wo | Beispiel |
|-----|----|----------|
| Großes Thema (Rohstoffe, Gebäude …) | **Themen-Issue** mit Label `thema` | #34 Thema: Rohstoffe und Wirtschaft |
| Konkrete Aufgabe oder Bug | **Issue** mit Vorlage (Feature, Bug) | #4 Erstes spielbares Grundgerüst |
| Loser Gedanke, noch nicht besprochen | **Eine Zeile in `docs/notizen.md`** | „18.12. Lutz [Gebäude]: Windrad fällt bei Sturm aus“ |

Das Warum (wie Dinge zusammenspielen) steht in den Konzeptdateien unter `docs/` (z. B. `rohstoffe.md`, `gebaeude.md`, `umwelt.md`). Issues beschreiben nur Aufgaben und offene Fragen und verlinken auf das Konzept.

### Regeln

- **Immer nur ein Thema aktiv.** Das aktive Themen-Issue hat das Label `aktiv` und steht auf dem Board in „In Arbeit“. Ein Thema ist fertig, wenn seine Konzeptdatei von beiden abgesegnet und gemerged ist. Dann bekommt das nächste Thema das Label `aktiv`. Reihenfolge: siehe `docs/stand.md`.
- **Gedanken nebenbei → `docs/notizen.md`, kein neues Issue.** Fällt jemandem etwas ein, das nicht zum aktiven Thema gehört (oder noch nicht besprochen ist), kommt es als eine Zeile in die Notizdatei: Datum, Name, `[Thema]`, Gedanke. Änderungen an Dateien lösen keine Benachrichtigung aus – das ist gewollt. Wie jede Änderung geht auch eine neue Notiz über einen Branch und Pull Request; mehrere Notizen dürfen gesammelt in einem PR kommen.
- **Wird ein Thema aktiv:** Notizen zu diesem Thema aus `docs/notizen.md` ins Themen-Issue oder die Konzeptdatei übernehmen und aus der Notizdatei löschen.
- **Entscheidungen landen beim richtigen Thema.** Jede Entscheidung kommt in die Konzeptdatei des Themas, zu dem sie gehört – auch wenn gerade ein anderes Thema aktiv ist. Im aktiven Thema steht nur ein kurzer Verweis. Beispiel: Verschmutzungswert des Kohlekraftwerks → `umwelt.md`; in `rohstoffe.md` nur „siehe umwelt.md“. So gibt es jeden Wert nur an einer Stelle.
- **Neue Issues nur für** konkrete Aufgaben (Feature, Bug, Doku) oder ein neues Thema, auf das sich beide geeinigt haben. Labels: Art (`feature`, `bug`, `doku`, `thema`), Bereich (`gameplay`, `grafik`, `technik`), ggf. Priorität (`prio: hoch`, `prio: später`).
- **Teilaufgaben eines Themas** (z. B. ein einzelnes Gebäude bauen) hängen als **Sub-Issues** unter dem Themen-Issue. So sieht man den Fortschritt pro Thema.
- Vor dem Start einer Aufgabe: das Issue sich selbst zuweisen und auf dem Kanban-Board nach „In Arbeit“ schieben.
- Pull Requests verweisen auf ihr Issue mit „Closes #NR“ in der Beschreibung – dann schließt GitHub das Issue beim Merge automatisch. Das Wort muss Englisch sein (`Closes`, `Fixes` oder `Resolves`); „Schließt #NR“ erkennt GitHub nicht. Mehrere Issues: „Closes #4, closes #7“. (Bei Themen-Issues nur „Gehört zu #NR“, damit das Thema nicht vorzeitig schließt.)
- **Ein einziges Board.** Keine Unter-Boards. Wer nur ein Thema sehen will, filtert nach Label.
- **Keine Dubletten.** Vor einem neuen Issue in offenen und geschlossenen Issues suchen. Echte Dubletten: Wichtiges ins ältere übernehmen, das jüngere mit „Duplikat von #X“ schließen (Grund „duplicate“).
- Die alten Ideen-Issues (#8–#23, #28, #29) wurden am 18.12.2026 in die Themen-Issues #34–#39 zusammengelegt und geschlossen. Ihr Text bleibt lesbar; bei Bedarf einfach wieder öffnen.

## Wie du mit uns arbeitest

- **Erkläre Git-Schritte kurz**, bevor du sie ausführst (Branch, Commit, Push, Pull Request). Wir sind Git-Anfänger und wollen verstehen, was passiert – ein Satz pro Schritt reicht.
- **Frag nach, bevor du Konzeptentscheidungen triffst.** Technische Details darfst du selbst entscheiden, Spielmechanik, Look und Inhalte nicht.
- **Halte Änderungen klein.** Lieber ein Feature fertig als drei halb.
- **Teste, bevor du „fertig“ sagst.** Sag konkret, was du geprüft hast und was nicht.
- Sprache: Doku, Commit-Messages und Kommentare auf **Deutsch**.

## Git-Regeln

1. **Nie direkt auf `main` arbeiten.** Für jede Aufgabe einen eigenen Branch anlegen, z. B. `jan/spielfeld` oder `lutz/menue`.
2. **Vor dem Start:** `main` aktualisieren (pull), dann den Branch davon abzweigen.
3. **Fertig = Pull Request** nach `main`. Jeder merged seine Pull Requests selbst, sobald GitHub grün meldet (Prüfstand und Abgleich), und spielt eine enthaltene Migration direkt danach in Supabase ein. Ein Review durch den anderen ist nicht nötig; Jan und Lutz stimmen sich regelmäßig im Call ab (Absprache vom 23.12.2026).
   - **Reihenfolge:** PR öffnen → GitHub-Prüfung grün → mergen → Migration in Supabase einspielen → im Spiel ausprobieren. Nie vor dem Merge in Supabase einspielen, sonst passen Repo und Datenbank nicht mehr zusammen.
   - **Gefällt etwas nicht:** einfach den nächsten kleinen PR machen.
   - **Rot heißt nicht mergen.** Erst die Ursache finden (siehe `tests/pruefstand/LIESMICH.md`).
4. **Nicht gleichzeitig an denselben Dateien arbeiten.** Wer gerade woran arbeitet, steht in `docs/stand.md` unter „In Arbeit“ und ist am zugewiesenen Issue zu sehen.
5. Bei einem Merge-Konflikt: anhalten, erklären, was kollidiert, und gemeinsam mit dem Menschen lösen – nicht stillschweigend eine Seite überschreiben.

## Technik

- **Plattform:** Browsergame, läuft ohne Installation im Browser
- **Stack:** HTML + JavaScript ohne Framework und ohne Build-Schritt, 3D-Karte mit three.js. Die Spiellogik läuft in der Datenbank (Supabase, PostgreSQL-Funktionen).
- **Hosting:** GitHub Pages (https://schrontz.github.io/browser-space-game-working-title/), Datenbank: Supabase-Projekt „usbg“
- **Starten zum Testen:** [z. B. `index.html` im Browser öffnen – noch festlegen]
- **Cache:** Bei jeder Änderung an Dateien in `src/` die Versionsnummer `?v=…` in `index.html` hochzählen (alle Stellen gleich). Sonst sehen Spieler bis zu 10 Minuten lang eine Mischung aus alten und neuen Dateien.

- **Prüfstand:** `tests/pruefstand/` spielt bei jedem Pull Request einen festen Spielablauf durch und vergleicht alle Zahlen mit `soll.json` (Anleitung: `tests/pruefstand/LIESMICH.md`). Ändert ein PR absichtlich Zahlen, Sollwerte mit `--soll-neu` neu schreiben und im PR begründen. Bei einem reinen Umbau muss er unverändert grün bleiben.

### Architektur: Kern und Module

Lies vor jeder Arbeit an Spiellogik oder Browser-Code `docs/architektur.md`. Das Wichtigste:

- **Ein Ordner pro Thema:** `supabase/module/<thema>/` in der Datenbank, `src/module/<thema>.js` im Browser.
- **Features melden ihre Wirkung über Andockstellen** (`_mod_`, `_abzug_`, `_auftrag_`, `_ereignis_`, `_kontext_`, `_info_`, `_stand_` in der Datenbank; `modul({ … })` im Browser), plus je eine Zeile in der Sammel-Funktion des Kerns.
- **Den Kern nicht direkt ändern** (`_bilanz`, `_fortschreiben`, `_stand`, die Sammel-Funktionen, `src/kern/`). Fehlt eine Andockstelle: eigener kleiner PR, vorher kurz mit dem anderen absprechen.
- **Neue Spielwerte** als Zeilen in der Tabelle `regeln`, nicht als Zahl in Funktionen oder im Browser.
- **Migrationen werden erzeugt**, nicht von Hand aus älteren Migrationen kopiert (siehe unten).

### Weltgestaltung per Seed

Alles, was zur Welt gehört (Vorkommen, Gehalt, später Gelände, Kontinente, Planeten, Sonnensysteme), wird aus einem **Seed** berechnet: gleicher Seed = immer dieselbe Welt (Wunsch von Jan, 22.12.2026, Hintergrund in Issue #49). Die Bausteine liegen in `supabase/migrations/20261222100000_welt_seed.sql`:

- **Ort:** Tabelle `orte`, ein Eintrag pro Spielstand mit `seed` und `generator_version`.
- **Statt `random()`:** `_zufall(seed, zweck, q, r)` gibt eine Zahl von 0 bis knapp unter 1. Als `zweck` für jedes Thema einen eigenen Namen nehmen, z. B. `'gelaende'`, damit die Themen nicht voneinander abhängen.
- **Ebenen:** `_seed_ableiten(seed, ebene, x, y)` macht aus dem Seed einer Ebene den Seed der nächsten, z. B. System → Planet 3.

Dabei beachten:

- **Speichern nur, was Spieler verändern.** Was sich aus dem Seed ausrechnen lässt, möglichst nicht zusätzlich speichern (die Tabelle `vorkommen` ist die bestehende Ausnahme).
- **Bestehende Welten nicht verschieben.** Ändert sich eine Berechnung, bekommt sie eine neue `generator_version`, und alte Orte rechnen mit ihrer alten weiter.
- **Der Seed bleibt auf dem Server.** Nicht an den Browser schicken, sonst lassen sich unerkundete Kacheln ausrechnen.
- **Spielwerte stehen in der Tabelle `regeln`** (Spalten `bereich`, `name`, `modul`, `wert`, `beschreibung`), nicht mehr in `_regel`, `_kontinent_regel` und `_netz_regel`; die drei Funktionen lesen nur noch aus der Tabelle. Einen Wert ändern oder neu anlegen: die Zeile in `supabase/module/<modul>/daten.sql` anpassen, die Migration erzeugt `werkzeuge/migration_erzeugen.py` (von Hand: `update public.regeln set wert = '…' where bereich = '…' and name = '…';`).
- **Aktueller Stand jeder Datenbank-Funktion steht in `supabase/module/<thema>/`** (Anleitung: `supabase/module/LIESMICH.md`). Bei einer Änderung zuerst die Modul-Datei anpassen und dann die Migration mit `python3 werkzeuge/migration_erzeugen.py kurzer_name` erzeugen lassen (ohne lokalen Postgres: die geänderte Funktion von dort in die neue Migration kopieren, nie aus einer älteren Migration). `tests/module_pruefen.sh` (läuft bei jedem PR) meldet, wenn beides nicht zusammenpasst.
- **Noch offen, bitte erst mit Jan und Lutz klären:** wie Planeten und Kontinente aussehen, ein gemeinsames Universum oder mehrere Runden, mehrere Siedlungen pro Spieler.

### Ordnerstruktur

```
/
├── CLAUDE.md          ← diese Datei
├── .github/           ← Issue-Vorlagen
├── index.html         ← Einstieg ins Spiel
├── src/               ← Spiel-Code im Browser: kern/ und ein Modul pro Thema in module/ (Anleitung: src/LIESMICH.md)
├── supabase/
│   ├── module/        ← aktueller Stand der Datenbank, ein Ordner pro Thema (Anleitung: supabase/module/LIESMICH.md)
│   └── migrations/    ← Protokoll der Änderungen, wird mit werkzeuge/migration_erzeugen.py erzeugt
├── tests/             ← Prüfstand und Abgleich Module/Migrationen (laufen bei jedem PR)
├── werkzeuge/         ← Skripte, z. B. migration_erzeugen.py
├── assets/            ← Grafiken, Sounds
└── docs/
    ├── konzept.md     ← WAS wir bauen (Details: rohstoffe.md, gebaeude.md, umwelt.md …)
    ├── notizen.md     ← lose Gedanken, noch nicht besprochen
    ├── architektur.md ← WIE der Code aufgebaut ist
    └── stand.md       ← WO wir gerade stehen
```

## Session-Ritual

**Am Anfang:** `CLAUDE.md` und `docs/stand.md` (vor allem „Gerade aktiv“) lesen, `docs/notizen.md` überfliegen, das aktive Themen-Issue ansehen (vor Arbeit am Code auch `docs/architektur.md` lesen), kurz zusammenfassen, was offen ist, dann fragen, woran wir heute arbeiten.

**Am Ende:** `docs/stand.md` aktualisieren – vor allem „Gerade aktiv“ (was ist neu, welche Fragen warten auf den anderen) – und mit committen.
