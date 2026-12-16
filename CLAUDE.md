# CLAUDE.md – Anleitung für jedes Claude, das an diesem Repo arbeitet

> Lies diese Datei zu Beginn jeder Session vollständig. Lies danach `docs/stand.md`.
> Du erinnerst dich nicht an frühere Sessions oder Calls – alles, was zählt, steht im Repo.

## Worum geht's

**Projekt:** Browser Space Game (Arbeitstitel)
**Kurzbeschreibung:** [1–2 Sätze: Was für ein Spiel ist das, was macht man darin?]
**Details:** siehe `docs/konzept.md`

## Team

- **Jan** (GitHub: schrontz) – Repo-Owner, etwas Erfahrung mit Claude und GitHub
- **[NAME BRUDER]** (GitHub: [USERNAME]) – Einsteiger bei Claude und GitHub, lernt beides in diesem Projekt

Beide schreiben Code ausschließlich mit Claude, jeder mit seinem eigenen Claude-Konto.
Abstimmung läuft per Videocall oder Chat – Entscheidungen von dort landen in `docs/stand.md`.

## Wie du mit uns arbeitest

- **Erkläre Git-Schritte kurz**, bevor du sie ausführst (Branch, Commit, Push, Pull Request). Wir sind Git-Anfänger und wollen verstehen, was passiert – ein Satz pro Schritt reicht.
- **Frag nach, bevor du Konzeptentscheidungen triffst.** Technische Details darfst du selbst entscheiden, Spielmechanik, Look und Inhalte nicht.
- **Halte Änderungen klein.** Lieber ein Feature fertig als drei halb.
- **Teste, bevor du „fertig“ sagst.** Sag konkret, was du geprüft hast und was nicht.
- Sprache: Doku, Commit-Messages und Kommentare auf **Deutsch**.

## Git-Regeln

1. **Nie direkt auf `main` arbeiten.** Für jede Aufgabe einen eigenen Branch anlegen, z. B. `jan/spielfeld` oder `[name]/menue`.
2. **Vor dem Start:** `main` aktualisieren (pull), dann den Branch davon abzweigen.
3. **Fertig = Pull Request** nach `main`. Der jeweils andere schaut kurz drüber und merged.
4. **Nicht gleichzeitig an denselben Dateien arbeiten.** Wer gerade woran arbeitet, steht in `docs/stand.md` unter „In Arbeit“.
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
├── index.html         ← Einstieg ins Spiel
├── src/               ← Spiel-Code
├── assets/            ← Grafiken, Sounds
└── docs/
    ├── konzept.md     ← WAS wir bauen
    └── stand.md       ← WO wir gerade stehen
```

## Session-Ritual

**Am Anfang:** `CLAUDE.md` und `docs/stand.md` lesen, kurz zusammenfassen, was offen ist, dann fragen, woran wir heute arbeiten.

**Am Ende:** `docs/stand.md` aktualisieren (was erledigt wurde, was neu offen ist, was entschieden wurde) und mit committen.
