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

- **Alle Aufgaben, Ideen und Bugs sind GitHub Issues** – nicht in `docs/stand.md` doppelt führen. Dort stehen nur Issue-Nummern (z. B. „#4 Grundgerüst“).
- Neue Aufgabe? Issue mit passender Vorlage anlegen (Feature, Bug, Idee) und Labels setzen: Art (`feature`, `bug`, `idee`, `doku`), Bereich (`gameplay`, `grafik`, `technik`), ggf. Priorität (`prio: hoch`, `prio: später`).
- Vor dem Start einer Aufgabe: das Issue sich selbst zuweisen und auf dem Kanban-Board nach „In Arbeit“ schieben.
- Pull Requests verweisen auf ihr Issue mit „Schließt #NR“ in der Beschreibung – dann schließt GitHub das Issue beim Merge automatisch.
- Ideen (Label `idee`) sind noch nicht entschieden. Nicht umsetzen, bevor sie im Call besprochen und zu einem Feature gemacht wurden.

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
    ├── konzept.md     ← WAS wir bauen
    └── stand.md       ← WO wir gerade stehen
```

## Session-Ritual

**Am Anfang:** `CLAUDE.md` und `docs/stand.md` lesen, offene Issues ansehen, kurz zusammenfassen, was offen ist, dann fragen, woran wir heute arbeiten.

**Am Ende:** `docs/stand.md` aktualisieren (was erledigt wurde, was neu offen ist, was entschieden wurde) und mit committen.
