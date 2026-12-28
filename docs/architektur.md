# Architektur: Kern und Module

> Wie der Code aufgebaut ist und wie ein neues Feature dazukommt. Ergebnis des Umbaus in Issue #48
> (Dezember 2026). Jedes Claude, das an der Spiellogik oder am Browser-Code arbeitet, liest diese Datei.

## Die Idee in einem Satz

Ein **stabiler Kern** rechnet, und **jedes Thema hat einen eigenen Ordner**, der seine Wirkung über feste
**Andockstellen** meldet. Ein neues Feature bekommt eigene Dateien, statt zentrale Funktionen zu kopieren.

Vor dem Umbau schrieb fast jedes Feature die großen Funktionen `_bilanz`, `_fortschreiben`, `_stand` und
`_regel` komplett neu (je 9- bis 13-mal kopiert). Git hat dabei nicht bemerkt, wenn eine Kopie eine ältere
Fassung zurückbrachte, und zwei Features gleichzeitig haben sich still überschrieben. Das ist jetzt vorbei.

## Überblick

```
supabase/
  module/<thema>/      aktueller Stand jeder Tabelle und Funktion, genau einmal (Anleitung: supabase/module/LIESMICH.md)
    tabellen.sql       Tabellen, Schlüssel, Zugriffsregeln
    daten.sql          Grunddaten und Spielwerte (Zeilen der Tabelle regeln)
    funktionen.sql     Funktionen, auch die Andockstellen _<art>_<thema>
  migrations/          Protokoll, mit dem Änderungen in die echte Datenbank kommen (wird erzeugt)
src/
  kern/                Zustand, Hilfen, Server, Karte, Kopfzeile, Takt (Anleitung: src/LIESMICH.md)
  module/<thema>.js    ein Modul pro Thema, meldet sich mit modul({ … }) an
tests/
  pruefstand/          spielt einen festen Ablauf durch und vergleicht alle Zahlen
  module_pruefen.sh    prüft, dass Modul-Dateien und Migrationen dieselbe Datenbank ergeben
werkzeuge/
  migration_erzeugen.py   schreibt die Migration aus den geänderten Modul-Dateien
```

Die Themen heißen in der Datenbank und im Browser gleich: `kern`, `gebaeude`, `welt`, `forschung`, `umwelt`,
`erkundung`, `kontinent`, `siedlungen`, `logistik`, `netz`, `planeten`, `sonnensystem`, `lore` (im Browser `funde.js`).

## Datenbank: Kern und Andockstellen

Der Kern sind vor allem `_bilanz` (Produktion, Verbrauch, Arbeiter, Energie einer Siedlung), `_fortschreiben`
(Zeit vorspulen, fällige Ereignisse abschließen) und `_stand` (alles, was der Browser anzeigt). Diese Funktionen
kennen die Themen nicht. Jedes Modul meldet seine Beiträge über Funktionen mit festem Namen, und im Kern gibt es
je Art eine kurze Sammel-Funktion mit einer Zeile pro Modul:

| Andockstelle | Funktion im Modul | Wofür |
| --- | --- | --- |
| Modifikatoren | `_mod_<thema>` | Faktoren auf Werte einzelner Gebäude: Produktion, Verbrauch, Energie, Arbeiter, Bewohner, Lager, Forschung. Faktor 0 heißt: steht still. |
| Abzüge | `_abzug_<thema>` | Fest gebundene Arbeiter und Energie, z. B. Trupps oder Transporter unterwegs |
| Aufträge und Pause | `_auftrag_<thema>`, `_pause_<thema>` | Laufende Aufträge, die Arbeiter und Energie brauchen und sonst pausieren |
| Ereignisse und Abschluss | `_ereignis_<thema>` und eine Abschluss-Funktion | Wann das nächste Ereignis fällig ist und was dann passiert |
| Kontext | `_kontext_<thema>` | Zwischenergebnis, das andere Module brauchen (z. B. das Stromnetz), wird zwischengespeichert |
| Info | `_info_<thema>` | Zusätzliche Felder in der Bilanz, damit der Browser sieht, warum ein Faktor gilt |
| Anzeige | `_stand_<thema>` | Der eigene Abschnitt im Stand für den Browser |

Die genauen Ein- und Ausgaben stehen in `supabase/module/LIESMICH.md`.

**So läuft die Zeit** (seit 27.12.2026): Jeder Spielzug ruft zuerst `_aktualisieren` oder `_alle_aktualisieren` auf.
Beide rufen `_nachholen`, und das arbeitet in dieser Reihenfolge:

1. **Spieler sperren** (`_spieler_sperren`). Gleichzeitige Anfragen desselben Spielers warten aufeinander. Schreibt ein
   Spielzug schon vor `_aktualisieren` etwas, muss er selbst zuerst sperren.
2. **Siedlungen gemeinsam vorspulen.** Dran ist immer die Siedlung, deren Uhr am weitesten zurückliegt, `_fortschreiben`
   rechnet für sie genau einen Abschnitt. Wirkt ein Modul von einer Siedlung auf eine andere, muss sein `_ereignis_<thema>`
   auch diesen Zeitpunkt melden (Beispiele: `_ereignis_logistik`, `_ereignis_forschung`).
3. **Aufhören, wenn es zu lange dauert** (Spielwert `rechenzeit_max`, 3 Sekunden). Der Zwischenstand bleibt gespeichert,
   `spiel_laden` meldet die fehlende Zeit als `aufholen`, und der Browser lädt gleich weiter. Andere Spielzüge warten so lange.

**Zwischenspeicher der Bilanz** (seit 27.12.2026): Stromnetz, Umwelt, Boni, Gebäudewerte und Forschungslimit hängen nicht vom
Vorrat ab und ändern sich selten. `_basis_rechnen` rechnet sie aus (ruft `_kontext` und `_modifikatoren` auf), `_basis_merken`
legt sie je Siedlung in die Tabelle `bilanz_basis`, `_bilanz` und die Anzeige lesen sie mit `_basis`.

- Gültig ist ein Eintrag nur, solange sein **Fingerabdruck** (`_basis_abdruck`) passt. Der umfasst Gebäude, Netz, Forschung,
  Lage, Spielwerte und die Funktionen selbst. Niemand muss den Speicher von Hand leeren, auch nicht nach einer Migration.
- **Liest ein Modul in `_kontext_`, `_mod_` oder beim Forschungslimit eine neue Tabelle, gehört sie in `_basis_abdruck`.**
  Der Prüfstand wird rot und nennt die Tabelle, wenn sie fehlt.
- `_kontext_` und `_mod_` dürfen nicht vom Vorrat oder direkt von der Spielzeit abhängen. Wirkt etwas erst ab einem Zeitpunkt,
  kommt „wirkt schon oder nicht“ in den Fingerabdruck (Beispiel: `_schwerpunkt_aktiv`).

**Spielwerte** stehen in der Tabelle `regeln` (Spalten `bereich`, `name`, `modul`, `wert`, `beschreibung`).
Funktionen lesen sie mit `_regel('name')`, `_kontinent_regel('name')`, `_netz_regel('name')`,
`_planet_regel('name')` oder `_system_regel('name')`.
Der Browser liest dieselbe Tabelle.

## Browser: Kern und Module

Der Browser zeigt nur an. Er lädt nach dem Einloggen die Spielwerte aus `regeln` und danach den Stand.
Jedes Modul in `src/module/` meldet sich mit `modul({ … })` an und nutzt die Andockstellen, die es braucht:
`knoepfe` (Klicks), `zeichnen`, `kopf` (Kästchen in der Kopfzeile), `auftraege` (Abschnitt in der
Auftragsbox), `faellig` (wann neu geladen wird) und `ticken` (Restzeiten jede Sekunde).
Die Einzelheiten stehen in `src/LIESMICH.md`.

## So kommt ein neues Feature dazu

Beispiel: Flotten.

1. **Konzept klären.** Wie das Feature mit anderen zusammenspielt, steht in `docs/konzept.md`.
   Spielmechanik entscheiden Jan und Lutz, nicht Claude.
2. **Ordner `supabase/module/flotten/`** mit eigenen Tabellen, Spielwerten (als Zeilen in `regeln`) und
   Funktionen, z. B. `spiel_flotte_bauen`.
3. **Andockstellen** schreiben, soweit nötig, z. B. `_abzug_flotten` (Besatzung unterwegs),
   `_ereignis_flotten` (Flotte kommt an), `_stand_flotten` (Anzeige).
4. **Je eine Zeile** in den passenden Sammel-Funktionen des Kerns ergänzen (z. B. `_abzuege`,
   `_naechstes_ereignis`, `_stand_module`) und den Modulnamen in `werkzeuge/schnappschuss.py` eintragen,
   falls die Funktionen nicht dem Schema `_<art>_<thema>` folgen.
5. **Migration erzeugen:** `python3 werkzeuge/migration_erzeugen.py flotten`, oben in der Migration kurz
   beschreiben, was sich ändert.
6. **Browser:** Datei `src/module/flotten.js` mit `modul({ name: 'flotten', … })`, in `index.html` vor
   `kern/start.js` einbinden, Versionsnummer `?v=…` hochzählen.
7. **Prüfstand erweitern:** einen Schritt für das Feature in `tests/pruefstand/ablauf.sql`, dann
   `tests/pruefstand/pruefen.sh --soll-neu` und im Pull Request sagen, welche Zahlen neu sind.
8. **Pull Request.** GitHub prüft Modul-Dateien gegen Migrationen und den Prüfstand automatisch. Ist alles grün, selbst mergen.
9. **Direkt nach dem Merge** die Migration in Supabase einspielen und im Spiel ausprobieren.

Arbeiten zwei Leute gleichzeitig an verschiedenen Features, ändern beide nur ihren eigenen Ordner und je eine
Zeile in den Sammel-Funktionen. Kollidieren diese Zeilen, meldet Git das sichtbar. Die Lösung ist dann meistens:
beide Zeilen behalten.

## Regeln

- **Den Kern nicht direkt ändern.** Gemeint sind `_bilanz`, `_fortschreiben`, `_stand` und die Sammel-Funktionen
  in `supabase/module/kern/` sowie `src/kern/`. Ausnahme: die eine Zeile pro Modul in einer Sammel-Funktion.
- **Fehlt eine Andockstelle,** als eigenen kleinen Pull Request bauen und vorher kurz mit dem anderen absprechen.
- **Neue Spielwerte** als Zeilen in `regeln`, nicht als Zahl in einer Funktion oder im Browser.
- **Erst die Modul-Datei ändern, dann die Migration erzeugen.** Nie eine Funktion aus einer älteren Migration kopieren.
- **Der Prüfstand muss grün sein.** Rot heißt: Zahlen haben sich verändert. Bei einem Umbau ist das ein Fehler;
  bei einer gewollten Änderung Sollwerte neu schreiben und im PR begründen.
- **Selbst mergen, dann einspielen.** Wer einen Pull Request gebaut hat, merged ihn selbst, sobald GitHub grün meldet,
  und spielt die Migration direkt danach in Supabase („usbg“) ein. Nie vorher, sonst passen Repo und Datenbank nicht mehr zusammen.

## Noch offen

- Einige Formeln stehen noch als feste Zahl in Datenbank-Funktionen statt in `regeln`: Labor-Werte
  (Punkte, Vorrat, Tempo 0,9 je Stufe), Laborstufen 1, 3, 6 und 10, Ladung je Logistik-Stufe. Der Browser rechnet
  einige davon nach. Wer eins davon anfasst, zieht es am besten gleich in `regeln` um.
- Die Seitenleiste einer Kachel (`zeichnePanel` in `src/module/gebaeude.js`) ruft Abschnitte anderer Module
  direkt auf. Wird sie zu voll, wäre eine Andockstelle „Abschnitt in der Seitenleiste“ der nächste Schritt.
