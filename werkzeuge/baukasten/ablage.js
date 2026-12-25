// Baukasten: gemeinsame Ablage. Im Artefakt die Datenbank des Artefakts (alle mit Zugriff sehen Änderungen sofort),
// sonst ersatzweise der Speicher dieses Browsers.
(function () {
  'use strict';
  const gleich = (a, b) => JSON.stringify(a) === JSON.stringify(b);

  // ---------- Unterschiede zwischen zwei Ständen eines Entwurfs ----------
  // { felder…, teile: { id: { feld: wert } | null } }, null = Teil gelöscht. So überschreiben sich zwei Leute nur,
  // wenn sie dieselbe Eigenschaft desselben Teils gleichzeitig ändern.
  function unterschied(alt, neu) {
    const d = {};
    for (const k of Object.keys(neu)) if (k !== 'teile' && !gleich(alt[k], neu[k])) d[k] = neu[k];
    const t = {};
    for (const id of Object.keys(neu.teile)) {
      const a = alt.teile[id], n = neu.teile[id];
      if (a === n) continue;
      if (!a) { t[id] = n; continue; }
      const f = {}; for (const k of Object.keys(n)) if (a[k] !== n[k]) f[k] = n[k];
      if (Object.keys(f).length) t[id] = f;
    }
    for (const id of Object.keys(alt.teile)) if (!neu.teile[id]) t[id] = null;
    if (Object.keys(t).length) d.teile = t;
    return Object.keys(d).length ? d : null;
  }
  function anwenden(stand, d) {
    if (!d) return stand;
    const n = { ...stand, ...d, teile: { ...stand.teile } };
    for (const [id, f] of Object.entries(d.teile || {})) {
      if (f === null) delete n.teile[id];
      // Hat die andere Person das Teil gelöscht, bleibt es gelöscht; nur vollständige Teile entstehen neu
      else if (n.teile[id] || f.form) n.teile[id] = Daten.teil({ ...n.teile[id], ...f });
    }
    return n;
  }

  // ---------- Ersatz-Datenbank im Browser (gleiche Aufrufe wie die echte, nur das Nötigste) ----------
  function lokal() {
    let d = {}; const horcher = new Set(), SCHLUESSEL = 'baukasten';
    try { d = JSON.parse(localStorage.getItem(SCHLUESSEL) || '{}'); } catch (e) { /* leer anfangen */ }
    const sichern = () => { try { localStorage.setItem(SCHLUESSEL, JSON.stringify(d)); } catch (e) { /* nur für diese Sitzung */ } horcher.forEach((f) => f()); };
    const tief = (a, b) => { const o = a && typeof a === 'object' && !Array.isArray(a) ? { ...a } : {}; for (const k in b) o[k] = b[k] && typeof b[k] === 'object' && !Array.isArray(b[k]) ? tief(o[k], b[k]) : b[k]; return o; };
    const snap = (id, v) => ({ id, exists: !!v, data: () => v && structuredClone(v), metadata: { fromCache: false, hasPendingWrites: false } });
    const melden = (lies, f) => { let alt; const g = () => { const s = lies(), k = JSON.stringify(s.docs ? s.docs.map((x) => [x.id, x.data()]) : s.data()); if (k !== alt) { alt = k; f(s); } }; horcher.add(g); setTimeout(g); return () => horcher.delete(g); };
    const doc = (pfad) => { const id = pfad.split('/').pop(), lies = () => snap(id, d[pfad]); return { id, get: async () => lies(), set: async (v) => { d[pfad] = structuredClone(v); sichern(); }, update: async (v) => { if (!d[pfad]) throw { code: 'invalid_argument' }; d[pfad] = tief(d[pfad], structuredClone(v)); sichern(); }, delete: async () => { delete d[pfad]; sichern(); }, onSnapshot: (f) => melden(lies, f) }; };
    const sammlung = (name, filter = () => true) => ({ doc: (id) => doc(name + '/' + id), where: (feld, op, wert) => sammlung(name, (v) => v[feld] === wert), onSnapshot: (f) => melden(() => ({ docs: Object.keys(d).filter((p) => p.startsWith(name + '/') && filter(d[p])).map((p) => snap(p.split('/').pop(), d[p])) }), f) });
    return { doc, collection: sammlung };
  }

  async function verbinde() {
    const nimm = async (n) => { try { return window.claude && window.claude.use ? await window.claude.use(n) : null; } catch (e) { return null; } };
    const [db, user, sample] = await Promise.all([nimm('db'), nimm('user'), nimm('sample')]);
    let ich = '', darf = true;
    if (user) { try { ich = (await user.id()) || ''; const w = await user.can('data.write'); if (w === false) darf = false; } catch (e) { /* ohne Namen weiter */ } }
    return { db: db || lokal(), gemeinsam: !!db, user, sample, ich, darf };
  }

  // ---------- Ein geöffneter Entwurf ----------
  // Änderungen sammeln sich kurz und werden dann als Unterschied gespeichert, immer nur ein Schreibvorgang zur Zeit.
  function entwurf(db, id, ich, { neuerStand, zustand, weg }) {
    const ref = db.doc('entwuerfe/' + id);
    let basis = null, stand = null, uhr = null, schreibt = false, wartend = null, zu = false, sicher = 0, gesperrt = false;
    const lesen = (roh) => ({ name: Daten.text(roh.name, 80) || 'Ohne Namen', gebaeude: Daten.text(roh.gebaeude, 40), text: Daten.text(roh.text, 4000), autor: Daten.text(roh.autor, 200), claude: roh.claude === true, varianteVon: Daten.text(roh.varianteVon, 60), fertig: roh.fertig === true, teile: Daten.teile(roh.teile) });
    const ab = ref.onSnapshot((s) => {
      if (zu) return;
      if (!s.exists) { if (!s.metadata.fromCache && !schreibt) { zu = true; weg(); } return; }
      if (s.metadata.hasPendingWrites) return;
      if (schreibt) { wartend = s.data(); return; }
      uebernehmen(s.data());
    }, () => { zustand('fehler'); gesperrt = true; });
    function uebernehmen(roh) {
      const fern = lesen(roh), offen = basis && unterschied(basis, stand);
      basis = fern; const neu = anwenden(fern, offen);
      const erstes = !stand, anders = erstes || !gleich(neu, stand);
      stand = neu;
      if (anders) neuerStand(stand, { erstes, von: roh.zuletzt || '', claude: roh.zuletztClaude === true });
    }
    function setze(neu) { if (zu || !stand) return; stand = neu; planen(); }
    function planen(warte = 500) { clearTimeout(uhr); if (gesperrt) return; if (unterschied(basis, stand)) { zustand('offen'); uhr = setTimeout(schreiben, warte); } else if (!schreibt) zustand('gespeichert'); }
    async function schreiben() {
      if (schreibt || !stand) return;
      const d = unterschied(basis, stand);
      if (!d) { zustand('gespeichert'); return; }
      schreibt = true; zustand('speichert');
      try {
        await ref.update({ ...d, zuletzt: ich, zuletztClaude: false, geaendert: Date.now() });
        basis = anwenden(basis, d); sicher = 0; schreibt = false;
        if (wartend) { const w = wartend; wartend = null; uebernehmen(w); }
        if (!zu) planen(0);
      } catch (e) {
        schreibt = false; sicher++;
        const endgueltig = ['invalid_argument', 'quota_exceeded', 'revoked', 'not_granted'].includes(e && e.code);
        if (endgueltig) gesperrt = true;
        zustand(endgueltig ? 'gesperrt' : 'fehler');
        if (!endgueltig && !zu) uhr = setTimeout(schreiben, Math.min(30000, 2000 * 2 ** sicher));
      }
    }
    return { id, setze, stand: () => stand, async schliessen() { clearTimeout(uhr); for (let i = 0; schreibt && i < 100; i++) await new Promise((r) => setTimeout(r, 50)); await schreiben(); clearTimeout(uhr); zu = true; ab(); } };
  }

  window.Ablage = { verbinde, entwurf, unterschied, anwenden };
})();
