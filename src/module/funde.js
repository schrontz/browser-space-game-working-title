// Modul funde: Schnipsel der Geschichte aus den Höhlen nachlesen (docs/funde.md).
// Der Server schickt nur, was der Spieler gefunden hat, und ersetzt unlesbare Wörter selbst durch Kästchen.
'use strict';

let funde = null;                 // Antwort von spiel_funde, neueste zuerst
let fundeKennung = '';            // letzter Fund und Sprachstufe, zu denen die geladene Liste passt
const fundeOffen = new Set();     // aufgeklappte Funde
const fundeStand = () => stand.funde || { neu: 0, letzter: null };
// Forschung „Alte Sprache“, fehlt bis zum ersten lückenhaften Fund
const alteSprache = () => ((stand.forschung || {}).liste || []).find((x) => x.id === 'K8');
const fundeSoll = () => (fundeStand().letzter || {}).id + '/' + (alteSprache() || {}).stufe;

// Was ein Fund der Stufe „Technik“ für die Forschung bringt
const hilftText = (h) => {
  const name = `„${esc(h.forschung)}“`, prozent = Math.round((regel('technik', 'lore') || {}).rabatt * 100);
  if (h.zustand === 'punkte') return `${name} kennen wir schon. Dafür gab es ${zahl(h.punkte)} Forschungspunkte.`;
  if (h.zustand === 'genutzt') return `Das hat uns bei der Forschung ${name} geholfen: ${prozent} % billiger.`;
  return `Das hilft uns: Die Forschung ${name} ist einmalig ${prozent} % billiger.`;
};
// Text eines Fundes. Zeilen bleiben Absätze, Kästchen dürfen umbrechen.
const fundText = (f) => (f.quelle ? `<p class="leise">${esc(f.quelle)}</p>` : '') +
  f.text.split('\n').map((z) => `<p>${esc(z)}</p>`).join('') +
  (f.text.includes('▒') ? '<p class="leise">Teile davon können wir noch nicht lesen. Die Forschung „Alte Sprache“ im Kolonielabor hilft weiter.</p>' : '') + (f.hilft ? `<p class="plus">${hilftText(f.hilft)}</p>` : '');
// Der Fund, der gerade aus dieser Höhle kam (Bericht am Feld auf dem Kontinent), sonst leer
function fundAusHoehle(ort) {
  const f = fundeStand().letzter;
  return !f || f.gelesen || `${f.nr},${f.x},${f.y}` !== ort ? '' : `<div class="fund-text"><b>Fund: ${esc(f.titel)}</b>${fundText(f)}</div>`;
}

async function ladeFunde() {
  const kennung = fundeSoll();
  const { data, error } = await db.rpc('spiel_funde');
  if (error) { fehler(error.message); return; }
  funde = data; fundeKennung = kennung;
  zeichneFunde();
}
function zeichneFunde() {
  $('btn-funde').textContent = 'Funde' + (fundeStand().neu ? ` (${fundeStand().neu} neu)` : '');
  const el = $('funde');
  if (el.hidden) return;
  if (fundeSoll() !== fundeKennung) { funde = null; fundeKennung = fundeSoll(); ladeFunde(); }
  const oben = el.scrollTop, fokus = el.contains(document.activeElement) && document.activeElement.dataset.fund;
  const eintrag = (f) => {
    const auf = fundeOffen.has(f.id);
    return `<li><button class="p-auf" data-fund="${f.id}" aria-expanded="${auf}">${auf ? '▾' : '▸'} ${esc(f.titel)}${f.gelesen ? '' : ' <span class="fund-neu">neu</span>'}</button>` +
      (auf ? `<div class="fund-text">${fundText(f)}<p class="leise">Gefunden: ${kontinentName(f.nr)}, Feld ${f.x}/${f.y}</p></div>` : '') + '</li>';
  };
  el.innerHTML = '<div class="fenster"><div class="kopfzeile"><h2>Funde</h2><button class="zweit klein" data-funde-zu="1">Schließen</button></div>' +
    (!funde ? '<p class="leise">Wird geladen …</p>' :
      `<p>Wissen über die Stillen: <b>${zahl1(funde.wissen)} %</b>${alteSprache() ? ` · Alte Sprache: <b>Stufe ${alteSprache().stufe} von ${alteSprache().hoechststufe}</b>` : ''}</p><div class="fund-stufen">` +
      (regel('stufen', 'lore') || []).map((s, i) => {
        const liste = funde.liste.filter((f) => f.stufe === i + 1);
        return `<section><h3>${esc(s.name)} <small class="leise">${liste.length} von ${funde.gesamt[i]}</small></h3>` +
          (liste.length ? `<ul class="fund-liste">${liste.map(eintrag).join('')}</ul>` : '<p class="leise">Noch nichts gefunden.</p>') + '</section>';
      }).join('') + '</div>') + '</div>';
  el.scrollTop = oben;
  if (fokus) el.querySelector(`[data-fund="${fokus}"]`)?.focus({ preventScroll: true });
}
function fundeAuf() {
  $('forschung').hidden = $('transporte').hidden = $('produktion').hidden = true;
  $('funde').hidden = false; fundeKennung = '';
  zeichneFunde();
}
async function fundUmklappen(id) {
  if (!fundeOffen.delete(id)) fundeOffen.add(id);
  const f = funde.liste.find((x) => x.id === id);
  if (f && !f.gelesen) {
    f.gelesen = true;
    if (stand.funde) { stand.funde.neu--; if (stand.funde.letzter.id === id) stand.funde.letzter.gelesen = true; }
    db.rpc('spiel_fund_gelesen', { p_id: id }).then(({ error }) => error && fehler(error.message));
  }
  zeichneFunde();
}
$('btn-funde').addEventListener('click', () => { if ($('funde').hidden) fundeAuf(); else $('funde').hidden = true; });
$('funde').addEventListener('click', (e) => { if (e.target.id === 'funde') $('funde').hidden = true; else aktion(e); });

modul({
  name: 'funde',
  knoepfe: {
    fundeZu: () => { $('funde').hidden = true; },
    fund: (b) => fundUmklappen(+b.dataset.fund)
  },
  zeichnen: zeichneFunde
});
