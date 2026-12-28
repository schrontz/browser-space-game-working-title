# Funde aus Höhlen

> Wie der Spieler die Geschichte in Schnipseln findet (Go von Lutz, 28.12.2026, mit Jan besprochen).
> ❓ = Vorschlag von Claude. **Die Geschichte selbst steht absichtlich nicht im Repo:** Es ist öffentlich, und jeder Spieler
> könnte sie vorab lesen. Bitte auch in Issues, Pull Requests und Kommentaren nichts verraten.

## Regeln

- Jede erfolgreich untersuchte Höhle gibt neben den Rohstoffen einen Schnipsel, selbst erkundet oder gewürfelt.
- Vier Stufen mit eigener Chance: Spuren 50 %, Alltag 28 %, Technik 15 %, Stimmen 7 %. Die Stufe steht für jede Höhle durch den
  Seed fest. Es gibt 40, 24, 12 und 6 Schnipsel, zusammen 82.
- Jeder Spieler hat seine eigene Reihenfolge, nichts kommt doppelt. Ist eine Stufe leer, kommt die nächstniedrigere, sonst die
  nächsthöhere.
- Auf einer Reise kommt der Fund mit der Rückkehr des Trupps. Nach einem Einsturz gibt es keinen, die Höhle bleibt offen.
- Jeder Fund bringt Wissen: 0,5, 1, 1,5 oder 3 % je nach Stufe. Alle zusammen ergeben 80 %, der Rest kommt später.
- Texte der Stufe „Stimmen“ sind lückenhaft. Der Server ersetzt unlesbare Wörter durch Kästchen, der volle Text verlässt ihn nicht.

## Schritte

1. Finden und Nachlesen: Ansicht „Funde“, Nachtrag für schon untersuchte Höhlen. **Gebaut.**
2. Das Tor in der 2D-Höhle lässt sich öffnen, dahinter liegen der Fund und ein Teil der Rohstoffe ❓. **Gebaut.** Wer am Tor vorbeiläuft,
   bekommt den Fund trotzdem, wenn die Höhle erfolgreich untersucht ist. Was gefunden wurde, steht erst im Bericht.
3. Forschung „Alte Sprache“ (K8, Kolonielabor, 5 Stufen) füllt die Lücken Stufe für Stufe, auch in alten Funden. Sie erscheint erst mit
   dem ersten Fund der Stufe „Stimmen“. Kosten und Laborstufen wie bei den anderen Forschungen mit Stufen ❓. **Gebaut.**
4. Jeder Fund der Stufe „Technik“ passt zu einer Forschung und macht ihre nächste Stufe einmalig 20 % billiger (Punkte und Rohstoffe, die
   Dauer bleibt). Beim Abbrechen kommt der Rabatt zurück. Ist dort nichts mehr zu erforschen, gibt es Forschungspunkte: 20 % von dem,
   was ihre höchste Stufe kostet ❓. **Gebaut.** Werte in `regeln`, Bereich `lore`, Name `technik`.

## Texte laden und ändern

Im Repo stehen nur Platzhalter (`supabase/module/lore/daten.sql`). Die echten Texte lädt man einmal nach der Migration direkt in
Supabase in die Tabelle `lore_schnipsel` (`titel`, `quelle`, `text`). Das Original pflegt Lutz im Lore-Dokument.

- `wort{3}` heißt: Dieses Wort ist erst ab Stufe 3 der Alten Sprache lesbar. Wörter ohne Zahl sind immer lesbar.
- Eine spätere Migration darf die Zeilen in `lore_schnipsel` nicht überschreiben, sonst sind die echten Texte weg.
