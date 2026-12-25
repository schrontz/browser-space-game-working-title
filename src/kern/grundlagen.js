// Kern des Browsers: Verbindung zur Datenbank, Zustand, Hilfen und die Andockstellen für Module.
// Der Browser zeigt nur an. Alles Rechnen und Prüfen passiert in der Datenbank (supabase/module).
// Zwischen zwei Abrufen werden die Zahlen hier nur hochgezählt.
//
// Alle Dateien in src/kern/ und src/module/ sind einfache Skripte: Was eine Datei auf oberster Ebene
// mit const, let oder function anlegt, sehen alle anderen. Die Reihenfolge in index.html zählt.
// Wie ein Modul andockt, steht in src/LIESMICH.md.
'use strict';

const cfg = window.SPIEL_CONFIG;
const db = window.supabase.createClient(cfg.supabaseUrl, cfg.supabaseKey);
const $ = (id) => document.getElementById(id);

// ---------- Zustand ----------
let stand = null;       // letzter Stand vom Server
let geladenUm = 0;      // Echtzeit (ms), zu der "stand" galt
let gewaehlt = null;    // {q, r} der gewählten Kachel
let beschaeftigt = false;
// Ansicht: Siedlung (Kachelkarte), Kontinent (große Felder mit Nebel) oder Planet (Globus)
let ansicht = 'siedlung';

// ---------- Andockstellen für Module (src/module/*.js) ----------
// Jedes Modul meldet sich mit modul({ name: '…', … }) an. Alle Teile sind freiwillig:
//   knoepfe:     { datenName: (knopf, ereignis) => … }   Klick auf einen <button data-daten-name="…">
//   zeichnen():  nach jedem Laden, z. B. für ein eigenes Fenster
//   kopf():      HTML für ein Kästchen in der Kopfzeile
//   auftraege(): { name, anzahl, html() } für die Auftragsbox, oder null, wenn es nichts zu zeigen gibt
//   faellig():   true, wenn gerade etwas fertig wird und neu geladen werden muss
//   ticken():    jede Sekunde: Restzeiten und Balken nachführen
// Die Module laufen in der Reihenfolge, in der index.html sie lädt (so erscheinen sie auch).
const MODULE = [], KNOEPFE = {};
function modul(m) {
  Object.entries(m.knoepfe || {}).forEach(([k, f]) => {
    if (KNOEPFE[k]) console.warn(`Knopf data-${k} gibt es doppelt (Modul ${m.name}).`);
    KNOEPFE[k] = f;
  });
  MODULE.push(m);
}
const beiModulen = (teil) => MODULE.filter((m) => m[teil]).map((m) => m[teil]());

// ---------- Hilfen ----------
const zahl = (x) => Math.floor(x).toLocaleString('de-DE');
// Für Raten und Werte: höchstens eine Nachkommastelle, gerundet (z. B. 12,3)
const zahl1 = (x) => (Math.round(x * 10) / 10).toLocaleString('de-DE', { maximumFractionDigits: 1 });
const esc = (s) => String(s).replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
function dauer(sek) {
  sek = Math.max(0, Math.ceil(sek));
  if (sek < 60) return sek + ' Sek.';
  if (sek < 3600) return Math.floor(sek / 60) + ' Min. ' + (sek % 60) + ' Sek.';
  if (sek < 86400) return Math.floor(sek / 3600) + ' Std. ' + Math.floor((sek % 3600) / 60) + ' Min.';
  return Math.floor(sek / 86400) + ' Tage ' + Math.floor((sek % 86400) / 3600) + ' Std.';
}
function fehler(text) {
  const el = $('fehler');
  el.textContent = text; el.hidden = false;
  clearTimeout(fehler.t); fehler.t = setTimeout(() => (el.hidden = true), 5000);
}

const hexAbstand = (a, b) => (Math.abs(a.q - b.q) + Math.abs(a.r - b.r) + Math.abs(a.q + a.r - b.q - b.r)) / 2;

// Spielzeit jetzt, aus dem letzten Stand hochgerechnet
const spielzeitJetzt = () => stand.spielzeit + ((Date.now() - geladenUm) / 1000) * stand.zeitfaktor;

// Gas lagert nur im Gastank, alles andere im normalen Lager
const imTank = (r) => (stand.tank_rohstoffe || ['Gas']).includes(r);
const platzFuer = (r) => (imTank(r) ? stand.bilanz.gasplatz : stand.bilanz.lagerplatz) || 0;
function vorratJetzt(r) {
  const dt = spielzeitJetzt() - stand.spielzeit;
  const v = stand.vorrat[r] || 0, rate = stand.bilanz.raten[r] || 0, cap = platzFuer(r);
  let x = v + (rate / 3600) * dt;
  if (rate > 0) x = Math.min(x, Math.max(cap, v));
  return Math.max(0, x);
}

function kostenText(kosten) {
  return Object.entries(kosten).map(([r, m]) => zahl(m) + ' ' + r).join(', ');
}
// Was fehlt zum Bauen? "fehlt" sperrt den Knopf, "warnung" ist nur ein Hinweis (Bauen geht trotzdem).
function pruefe(kosten, mehr) {
  const fehlt = [], warnung = [];
  if (listeVoll()) fehlt.push(`Die Bauliste ist voll (${stand.bauliste_plaetze.gleichzeitig} laufen, ${stand.bauliste_plaetze.warteplaetze} warten).`);
  Object.entries(kosten).forEach(([r, m]) => {
    const da = vorratJetzt(r);
    if (da < m) fehlt.push(`Es fehlen ${zahl(Math.ceil(m - da))} ${r}.`);
  });
  const b = stand.bilanz;
  const freieEnergie = b.energie_erzeugt - b.energie_bedarf;
  if (mehr.energie < 0 && -mehr.energie > freieEnergie + 1e-6) {
    warnung.push(`Energie reicht dann nicht: ${zahl(Math.ceil(-mehr.energie - Math.max(0, freieEnergie)))} fehlen.`);
  }
  const freieArbeiter = b.bewohner - b.arbeiter_bedarf;
  if (mehr.arbeiter > 0 && mehr.arbeiter > freieArbeiter) {
    warnung.push(`Bewohner reichen dann nicht: ${zahl(Math.ceil(mehr.arbeiter - Math.max(0, freieArbeiter)))} Arbeitskräfte fehlen.`);
  }
  return { fehlt, warnung };
}
// Knopf-Eigenschaften: gesperrt + Hinweistext
function knopfAttr(pr) {
  const text = pr.fehlt.concat(pr.warnung).join('\n');
  return (pr.fehlt.length ? ' aria-disabled="true" data-gesperrt="1"' : '') +
    (text ? ` data-hinweis="${esc(text)}" data-hinweis-art="${pr.fehlt.length ? 'fehlt' : 'warnung'}"` : '');
}

// Forschung und Erkundung brauchen Arbeiter und Energie, solange sie laufen. Fehlt etwas: warten bzw. pausieren.
const bedarfText = (b) => (b ? `braucht beim Laufen ${zahl1(b.arbeiter)} Arbeiter und ${zahl1(b.energie)} Energie` : '');
function bedarfWarnung(b) {
  const frei = stand.bilanz.frei, w = [];
  if (!b || !frei) return w;
  if (frei.arbeiter + 1e-6 < b.arbeiter) w.push(`Es sind nur ${zahl1(frei.arbeiter)} Arbeiter frei (${zahl1(b.arbeiter)} nötig). Der Auftrag wartet, bis genug frei sind. Du kannst andere Gebäude drosseln.`);
  if (frei.energie + 1e-6 < b.energie) w.push(`Es ist nur ${zahl1(frei.energie)} Energie frei (${zahl1(b.energie)} nötig). Der Auftrag wartet, bis genug frei ist. Du kannst andere Gebäude drosseln.`);
  return w;
}
const pausiert = (art, id) => (stand.bilanz[art + '_pausiert'] || []).includes(id);

// ---------- Server ----------
async function rufe(funktion, args) {
  // Ein Klick während des automatischen Nachladens geht nicht verloren, sondern wartet kurz
  if (beschaeftigt && funktion !== 'spiel_laden') { for (let i = 0; i < 100 && beschaeftigt; i++) await new Promise((r) => setTimeout(r, 50)); }
  if (beschaeftigt) return;
  beschaeftigt = true;
  try {
    const { data, error } = await db.rpc(funktion, args || {});
    if (error) throw error;
    stand = data; geladenUm = Date.now();
    zeichneAlles();
  } catch (e) {
    fehler(e.message || String(e));
  } finally {
    beschaeftigt = false;
  }
}
const laden = () => rufe('spiel_laden');

// Spielwerte aus der Tabelle regeln, einmal nach dem Einloggen geladen. Sie stehen nur dort,
// damit Browser und Datenbank nicht auseinanderlaufen. Beispiel: regel('rohstoffe'), regel('radius', 'kontinent').
let regeln = {};
async function ladeRegeln() {
  const { data, error } = await db.from('regeln').select('bereich, name, wert');
  if (error) { fehler('Spielwerte konnten nicht geladen werden: ' + error.message); return; }
  regeln = {};
  data.forEach((z) => (regeln[z.bereich + '.' + z.name] = z.wert));
}
const regel = (name, bereich = 'spiel') => regeln[bereich + '.' + name];
const rohstoffe = () => regel('rohstoffe') || [];

// ---------- Hinweis am Mauszeiger ----------
let hinweisZiel = null;
function zeigeHinweis(el, x, y, kurz) {
  const h = $('hinweis');
  if (!el || !el.dataset.hinweis) { h.hidden = true; hinweisZiel = null; return; }
  hinweisZiel = el;
  h.textContent = el.dataset.hinweis;
  h.className = 'hinweis ' + (el.dataset.hinweisArt || '');
  h.hidden = false;
  const r = h.getBoundingClientRect();
  const links = Math.min(x + 16, window.innerWidth - r.width - 8);
  const oben = y + 18 + r.height > window.innerHeight ? y - r.height - 12 : y + 18;
  h.style.left = Math.max(8, links) + 'px'; h.style.top = Math.max(8, oben) + 'px';
  clearTimeout(zeigeHinweis.t);
  if (kurz) zeigeHinweis.t = setTimeout(() => { h.hidden = true; hinweisZiel = null; }, 3500);
}
// Am Handy gibt es kein Drüberfahren: Antippen einer Forschung zeigt ihren Hinweis, Tippen woanders schließt ihn
document.addEventListener('click', (e) => {
  const knoten = e.target.closest && e.target.closest('.f-knoten');
  if (knoten && !e.target.closest('button')) { zeigeHinweis(knoten, e.clientX, e.clientY, false); return; }
  if (hinweisZiel && hinweisZiel.classList.contains('f-knoten') && !e.target.closest('button')) zeigeHinweis(null);
});
document.addEventListener('pointermove', (e) => {
  if (e.pointerType === 'touch') return;
  const el = e.target.closest && e.target.closest('[data-hinweis]');
  if (el || hinweisZiel) zeigeHinweis(el, e.clientX, e.clientY, false);
});
