// Modul siedlungen: mehrere Siedlungen, Wechsel zwischen ihnen, Schwerpunkt und reiche Lage.
'use strict';

// Name der Siedlung, die gerade angezeigt wird
const siedlungsName = () => ((stand.siedlungen || []).find((x) => x.id === stand.siedlung) || {}).name || 'Siedlung';
// Zu einer Siedlung wechseln (vom Kontinent aus)
async function zurSiedlung(ort) {
  if (ort && ort !== stand.siedlung) { gewaehlt = null; netzModus = null; umzug = null; await rufe('spiel_siedlung_waehlen', { p_ort: ort }); }
  if (ansicht === 'planet') schliessePlanet(); else if (ansicht === 'sonnensystem') schliesseSystem(); else schliesseKontinent();
}

// Kontinent einer Siedlung (0 = Startkontinent)
const ortNr = (id) => ((stand.siedlungen || []).find((x) => x.id === id) || {}).nr || 0;
// Siedlungsliste in der Kopfzeile: ab der zweiten Siedlung, nach Kontinenten geordnet
function zeichneSiedlungswahl() {
  const el = $('siedlungswahl'), liste = stand.siedlungen || [];
  el.hidden = liste.length < 2;
  if (el.hidden || document.activeElement === el) return;
  const nrn = [...new Set(liste.map((x) => x.nr || 0))].sort((a, b) => a - b);
  el.innerHTML = nrn.map((nr) => `<optgroup label="${esc(kontinentName(nr))}">` + liste.filter((x) => (x.nr || 0) === nr)
    .map((x) => `<option value="${x.id}" ${x.id === stand.siedlung ? 'selected' : ''}>${esc(x.name)}</option>`).join('') + '</optgroup>').join('');
}
$('siedlungswahl').addEventListener('change', (e) => { const ort = e.target.value; e.target.blur(); zurSiedlung(ort); });

// ---------- Transporte zwischen Siedlungen (eigener Menüpunkt) ----------

// Schwerpunkt der Siedlung und reiche Lage
function schwerpunktHtml() {
  const sp = stand.schwerpunkt;
  if (!sp) return '';
  const jetzt = spielzeitJetzt(), proz = (x) => zahl(Math.round(x * 100));
  let html = '<h3>Schwerpunkt</h3>';
  if (sp.reich) html += `<p class="leise">Reiche Lage: ${esc(sp.reich)} · Förderung hier +${proz(sp.reich_bonus)} %.</p>`;
  const zuGross = (stand.ringe || 0) > sp.ringe_max;
  if (sp.wahl) {
    const um = sp.ab > jetzt;
    html += `<p>${esc(sp.wahl)}: ${um ? `<span data-sprest="1">Umstellung · noch ${dauer((sp.ab - jetzt) / stand.zeitfaktor)}</span>`
      : zuGross ? `Bonus ruht, die Siedlung hat mehr als ${sp.ringe_max} Ringe.` : `+${proz(sp.bonus)} % Produktion`}</p>`;
  } else html += `<p class="leise">Siedlungen mit höchstens ${sp.ringe_max} Ringen können sich spezialisieren: +${proz(sp.bonus)} % Produktion in einem Bereich. Die erste Wahl ist kostenlos.</p>`;
  if (zuGross) return html + `<p class="leise">Schwerpunkte gibt es nur bis ${sp.ringe_max} Ringe.</p>`;
  const namen = { Bergbau: 'Minen, Bohrer und Förderanlagen', Industrie: 'Stahl, Beton, Glas, Kunststoff, Silizium', Landwirtschaft: 'Treibhaus und Wasserpumpe' };
  html += `<p class="leise">${Object.keys(sp.arten).map((a) => `${esc(a)}: ${esc(namen[a] || '')}`).join(' · ')}</p>`;
  Object.keys(sp.arten).filter((a) => a !== sp.wahl).forEach((a) => {
    html += `<button data-schwerpunkt="${esc(a)}">${esc(a)}${sp.wahl ? '' : ' wählen'}</button> `;
  });
  if (sp.wahl) html += `<p class="leise">Wechseln kostet ${kostenText(sp.wechsel_kosten)} und ${dauer(sp.wechsel_zeit / stand.zeitfaktor)} Umstellung ohne Bonus.</p>`;
  return html;
}

// Isometrische Kontinentkarte (src/karte.js), wird beim ersten Öffnen angelegt

modul({
  name: 'siedlungen',
  knoepfe: {
    zurSiedlung: (b) => zurSiedlung(b.dataset.zurSiedlung),
    schwerpunkt: (b) => rufe('spiel_schwerpunkt', { p_art: b.dataset.schwerpunkt })
  },
  zeichnen: zeichneSiedlungswahl,
  faellig: () => (stand.schwerpunkt || {}).ab > stand.spielzeit && stand.schwerpunkt.ab <= spielzeitJetzt(),
  ticken: () => {
    if (stand.schwerpunkt) document.querySelectorAll('[data-sprest]').forEach((el) => (el.textContent = 'Umstellung · noch ' + dauer((stand.schwerpunkt.ab - spielzeitJetzt()) / stand.zeitfaktor)));
  }
});
