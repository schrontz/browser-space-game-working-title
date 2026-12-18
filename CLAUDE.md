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
- Pull Requests verweisen auf ihr Issue mit „Schließt #NR“ in der Beschreibung – dann schließt GitHub das Issue beim Merge automatisch. (Bei Themen-Issues nur „Gehört zu #NR“, damit das Thema nicht vorzeitig schließt.)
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
3. **Fertig = Pull Request** nach `main`. Der jeweils andere schaut kurz drüber und merged.
4. **Nicht gleichzeitig an denselben Dateien arbeiten.** Wer gerade woran arbeitet, steht in `docs/stand.md` unter „In Arbeit“ und ist am zugewiesenen Issue zu sehen.
5. Bei einem Merge-Konflikt: anhalten, erklären, was kollidiert, und gemeinsam mit dem Menschen lösen – nicht stillschweigend eine Seite überschreiben.

## Technik

- **Plattform:** Browsergame, läuft ohne Installation im Browser
- **Stack:** [z. B. HTML + JavaScript + Canvas, ohne Framework – noch festlegen]
- **Hosting:** [z. B. GitHub Pages – noch festlegen]
- **Starten zum Testen:** [z. B. `index.html` im Browser öffnen – noch festlegen]

### Ordnerstruktur

```
/
├── CLAUDE.md          ← diese Datei
├── .github/           ← Issue-Vorlagen
├── index.html         ← Einstieg ins Spiel
├── src/               ← Spiel-Code
├── assets/            ← Grafiken, Sounds
└── docs/
    ├── konzept.md     ← WAS wir bauen (Details: rohstoffe.md, gebaeude.md, umwelt.md …)
    ├── notizen.md     ← lose Gedanken, noch nicht besprochen
    └── stand.md       ← WO wir gerade stehen
```

## Session-Ritual

**Am Anfang:** `CLAUDE.md` und `docs/stand.md` (vor allem „Gerade aktiv“) lesen, `docs/notizen.md` überfliegen, das aktive Themen-Issue ansehen, kurz zusammenfassen, was offen ist, dann fragen, woran wir heute arbeiten.

**Am Ende:** `docs/stand.md` aktualisieren – vor allem „Gerade aktiv“ (was ist neu, welche Fragen warten auf den anderen) – und mit committen.
