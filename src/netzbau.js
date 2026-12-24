// Aussehen der Wege und Stromtrassen in 3D. Nur Optik: Was wo liegt und ob es angeschlossen ist, kommt vom Server.
//   bauweise(umgebung)   Bedingungen vor Ort → Farben und Bauteile
//   baue(THREE, …)       zeichnet alle Wege, Masten und Leitungen einer Siedlung in eine Gruppe
//                        (bauweise.deutlich = true: Trassen leuchten voll, z. B. beim Verlegen)
//
// Die Bauweise folgt aus den Werten des Planeten-Steckbriefs (docs/planeten-steckbrief.md) und der Klimazone,
// nicht aus dem Namen des Planetentyps. So entstehen Mischformen von selbst, z. B. eine Wüste mit Heizung.
// Alles ist aus jeder Richtung ansehbar (die Karte bleibt drehbar) und wirft keine Schatten.
// Gleiche Bauteile werden gemeinsam gezeichnet (InstancedMesh), das schont Handys.
(function () {
  'use strict';

  const BODEN = 0.125;          // Oberkante einer Kachel in src/karte.js
  const KANTE = Math.sqrt(3) / 2; // Kachelmitte bis Kachelrand
  // Nachbarn einer Kachel und ihre Richtung in der Welt (x nach rechts, z nach vorn)
  const RICHTUNGEN = [[1, 0], [0, 1], [-1, 1], [-1, 0], [0, -1], [1, -1]].map(([dq, dr], i) => ({ dq, dr, winkel: i * Math.PI / 3 }));

  // Wie sich eine Klimazone vom Mittelwert des Planeten unterscheidet (nur fürs Aussehen)
  const ZONEN = { tropisch: { grad: 13, nass: true }, trocken: { grad: 17, trocken: true }, arktisch: { grad: -35 } };

  // sockel = dunkler Unterbau (hebt sich von jedem Boden ab), deck = Fahrbahn, mast = Tragwerk,
  // licht = Leuchtstreifen der Wege, strom = Leitungen
  const FARBEN = {
    mild:      { sockel: '#2b3140', deck: '#a3aebd', mast: '#d5dce6', licht: '#5fe3e8', strom: '#ffb13d' },
    tropisch:  { sockel: '#1f332d', deck: '#8ba898', mast: '#cbdcd1', licht: '#7dffb0', strom: '#ffc04a' },
    wueste:    { sockel: '#5a4230', deck: '#d9bf95', mast: '#efe0c2', licht: '#38d6ff', strom: '#ff6a3c' },
    eis:       { sockel: '#2f4352', deck: '#6b8194', mast: '#8da3b5', licht: '#ff7a3d', strom: '#ffc23d' },
    fels:      { sockel: '#2c2c33', deck: '#c3c6cf', mast: '#e0b455', licht: '#bfe4ff', strom: '#ffb13d' },
    lava:      { sockel: '#15151a', deck: '#d8d2c8', mast: '#e8e2d8', licht: '#4fe0ff', strom: '#b6f0ff' },
    treibhaus: { sockel: '#2e1f16', deck: '#6b7880', mast: '#7f8d95', licht: '#7df0ff', strom: '#d8ff5a' },
    gas:       { sockel: '#22304a', deck: '#dde5ef', mast: '#f0f5fa', licht: '#6fd0ff', strom: '#ffdf6b' }
  };
  const AUS = '#565a66';        // nicht angeschlossen: Lichter und Leitungen bleiben dunkel

  // umgebung: { steckbrief, zone }. Fehlt etwas, gilt die milde Heimat.
  function bauweise(umgebung) {
    const u = umgebung || {}, z = ZONEN[u.zone] || {};
    const s = Object.assign({ material: 'Gestein', einstrahlung: 1, treibhaus: 33, druck: 1, luft: 'atembar', wasser: 70 }, u.steckbrief);
    const mittel = s.temperatur !== undefined ? +s.temperatur : 255 * Math.pow(s.einstrahlung, 0.25) - 273 + +s.treibhaus;
    const t = mittel + (z.grad || 0), druck = +s.druck, wasser = +s.wasser;
    const gas = s.material === 'Gas', lava = !gas && t > 700, dicht = !gas && druck > 3, duenn = !gas && druck < 0.1;
    const kalt = !gas && t < -10, trocken = !gas && !lava && (z.trocken || wasser < 20), nass = !gas && !kalt && (z.nass || wasser > 90);
    const farben = gas ? 'gas' : lava ? 'lava' : dicht && t > 60 ? 'treibhaus' : kalt && (s.material === 'Eis' || wasser >= 20) ? 'eis'
      : trocken ? (druck >= 0.003 ? 'wueste' : 'fels') : nass ? 'tropisch' : kalt ? 'eis' : 'mild';
    return Object.assign({ name: farben }, FARBEN[farben], {
      stelzen: lava ? 0.13 : gas ? 0.12 : kalt || nass ? 0.08 : trocken && !duenn ? 0.06 : 0, // Abstand zum Boden
      heizung: kalt,                                   // breiter Lichtsaum: die Fahrbahn taut sich frei
      schwimmer: wasser > 90 && !kalt && !gas,         // Auftriebskörper statt Füße
      schweben: gas,                                   // Triebwerke statt Füße
      tunnel: s.luft !== 'atembar',                    // durchsichtige Röhre über den Wegen
      gedrungen: dicht,                                // niedrige, dicke Masten gegen den Druck
      streben: dicht || duenn,                         // Dreibein
      kragen: kalt || lava,                            // Isolierscheiben am Mast
      segel: trocken && !duenn && !dicht,              // Sonnensegel am Mast
      leitung: gas ? 'strahl' : lava || dicht ? 'rohr' : 'seil',
      durchhang: gas || lava || dicht ? 0 : duenn ? 0.05 : 0.13
    });
  }

  // felder: [{ q, r, x, z, weg, trasse, wegAn, trasseAn, gebaeude }] · knoten: [{ q, r, x, y, z, an }] (Arche, Umspannwerk)
  // besetzt: Set mit "q,r" aller Gebäude. Gibt für jeden Mast { q, r, x, z, hoehe } zurück (für die Klickflächen).
  function baue(THREE, ziel, felder, knoten, besetzt, b) {
    const teile = {};           // "form|stoff" → [{ matrix, farbe }]
    const hilf = new THREE.Object3D(), hoch = new THREE.Vector3(0, 1, 0);
    const lege = (form, stoff, farbe) => {
      hilf.updateMatrix();
      const k = form + '|' + stoff;
      (teile[k] = teile[k] || []).push({ matrix: hilf.matrix.clone(), farbe });
    };
    // Bauteil an (x, y, z) mit Größe (sx, sy, sz), um die Hochachse gedreht
    function teil(form, stoff, farbe, x, y, z, sx, sy, sz, drehung) {
      hilf.position.set(x, y, z); hilf.scale.set(sx, sy, sz); hilf.rotation.set(0, drehung || 0, 0);
      lege(form, stoff, farbe);
    }
    // Rundes Bauteil von Punkt a nach Punkt e
    function stab(form, stoff, farbe, a, e, dicke) {
      const v = e.clone().sub(a), l = v.length();
      if (l < 1e-6) return;
      hilf.position.copy(a).addScaledVector(v, 0.5); hilf.scale.set(dicke, l, dicke);
      hilf.quaternion.setFromUnitVectors(hoch, v.divideScalar(l));
      lege(form, stoff, farbe);
    }

    // Gedämpfte Farben der Trassen: zum dunklen Sockel hin gemischt
    const gemischt = (f, anteil) => '#' + new THREE.Color(f).lerp(new THREE.Color(b.sockel), anteil).getHexString();
    const mastFarbe = gemischt(b.mast, 0.45), leitungFarbe = b.deutlich ? b.strom : gemischt(b.strom, 0.55);

    const wege = new Map(felder.filter((f) => f.weg).map((f) => [f.q + ',' + f.r, f]));
    wege.forEach((f) => wegBauen(f));
    const masten = new Map(), klick = [];
    felder.filter((f) => f.trasse).forEach((f) => { const m = mastBauen(f); masten.set(f.q + ',' + f.r, m); klick.push(m); });
    knoten.forEach((k) => { const s = k.q + ',' + k.r; if (!masten.has(s)) masten.set(s, { spitzen: [new THREE.Vector3(k.x, k.y, k.z)], an: k.an, knoten: true }); });
    leitungenBauen(masten);
    zeichneTeile();
    return klick;

    // ---------- Wege ----------
    function wegBauen(f) {
      const breite = [0, 0.32, 0.46, 0.4][f.weg], unten = BODEN + b.stelzen, oben = unten + 0.07;
      const licht = f.wegAn ? b.licht : AUS;
      teil('sechseck', 'matt', b.sockel, f.x, unten + 0.02, f.z, breite + 0.1, 0.04, breite + 0.1);
      teil('sechseck', 'matt', b.deck, f.x, unten + 0.05, f.z, breite, 0.04, breite);
      if (b.tunnel) teil('kuppel', 'glas', b.licht, f.x, oben - 0.01, f.z, breite * 0.98, breite * 0.98, breite * 0.98);
      if (f.weg === 3) {
        teil('sechseck', 'matt', b.sockel, f.x, oben + 0.02, f.z, 0.17, 0.05, 0.17);
        teil('sechseck', 'leucht', licht, f.x, oben + 0.05, f.z, 0.09, 0.02, 0.09);
      }
      if (b.stelzen) fuss(f.x, f.z, unten);

      RICHTUNGEN.forEach((ri) => {
        const k = (f.q + ri.dq) + ',' + (f.r + ri.dr);
        // Zum nächsten Weg geht der Arm bis an den Kachelrand, zu einem Gebäude als schmale Zufahrt bis vor die Tür
        if (wege.has(k)) arm(f, ri.winkel, breite, KANTE, licht, unten, oben, true);
        else if (besetzt.has(k)) arm(f, ri.winkel, breite * 0.6, 1.2, licht, unten, oben, false);
        else if (f.weg > 1) quer(f, ri.winkel, breite * KANTE, breite * 0.92, licht, oben); // offene Seite: Lichtkante schließt ab
      });
    }
    function quer(f, w, weit, lang, licht, oben) {
      teil('kasten', 'leucht', licht, f.x + Math.cos(w) * weit, oben + 0.005, f.z + Math.sin(w) * weit, 0.03, 0.02, lang, -w);
    }
    function arm(f, w, breite, bis, licht, unten, oben, haupt) {
      const c = Math.cos(w), s = Math.sin(w), nabe = [0, 0.32, 0.46, 0.4][f.weg] * KANTE, lang = bis - nabe;
      // laengs = Abstand von der Kachelmitte, seite = Abstand von der Mittellinie
      const an = (form, stoff, farbe, laengs, seite, y, sx, sy, sz) =>
        teil(form, stoff, farbe, f.x + c * laengs - s * seite, y, f.z + s * laengs + c * seite, sx, sy, sz, -w);
      const mitte = nabe + lang / 2;
      an('kasten', 'matt', b.sockel, mitte, 0, unten + 0.02, lang, 0.04, breite + 0.09);
      if (f.weg === 1) {        // Weg: einzelne Platten mit Bodenlichtern
        for (let i = 0; i < 3; i++) an('kasten', 'matt', b.deck, nabe + lang * (i + 0.5) / 3, 0, unten + 0.05, lang / 3 - 0.035, 0.04, breite);
        [-1, 1].forEach((v) => an('kasten', 'leucht', licht, mitte, v * (breite / 2 + 0.02), unten + 0.045, 0.07, 0.03, 0.035));
      } else {                  // Straße und Magnetbahn: durchgehende Fahrbahn mit Lichtkanten
        an('kasten', 'matt', b.deck, mitte, 0, unten + 0.05, lang, 0.04, breite);
        [-1, 1].forEach((v) => an('kasten', 'leucht', licht, mitte, v * breite / 2, oben + 0.005, lang, 0.02, 0.03));
      }
      if (f.weg === 2 && haupt) [0.28, 0.78].forEach((p) => an('kasten', 'matt', b.sockel, nabe + lang * p, 0, oben, lang * 0.28, 0.012, 0.035));
      if (f.weg === 3 && haupt) { // Magnetbahn: Schiene in der Mitte, Spulenbögen darüber
        an('kasten', 'matt', b.sockel, mitte, 0, oben + 0.02, lang, 0.05, 0.15);
        an('kasten', 'leucht', licht, mitte, 0, oben + 0.05, lang, 0.02, 0.07);
        an('bogen', 'matt', b.mast, nabe + lang * 0.55, 0, oben - 0.01, 0.2, 0.2, 0.2);
        an('bogen', 'leucht', licht, nabe + lang * 0.55, 0, oben - 0.01, 0.17, 0.17, 0.17);
      }
      if (f.wegAn) an('kasten', 'schein', licht, mitte, 0, unten + 0.012, lang, 0.012, breite + (b.heizung ? 0.42 : 0.24));
      if (b.tunnel && haupt) {
        an('roehre', 'glas', b.licht, mitte, 0, oben - 0.01, lang, breite * 0.52, breite * 0.52);
        if (f.weg < 3) an('bogen', 'matt', b.mast, bis - 0.02, 0, oben - 0.01, breite * 0.52, breite * 0.52, breite * 0.52);
      }
      if (b.stelzen) fuss(f.x + c * (bis - 0.2), f.z + s * (bis - 0.2), unten);
    }
    function fuss(x, z, unten) {
      if (b.schweben) {
        teil('kegel', 'matt', b.mast, x, unten - 0.03, z, 0.08, 0.06, 0.08);
        teil('sechseck', 'schein', b.licht, x, BODEN + 0.012, z, 0.2, 0.01, 0.2);
      } else if (b.schwimmer) teil('kugel', 'matt', b.mast, x, BODEN + 0.03, z, 0.17, 0.07, 0.17);
      else teil('zylinder', 'matt', b.mast, x, BODEN + b.stelzen / 2, z, 0.07, b.stelzen, 0.07);
    }

    // ---------- Masten ----------
    // Bewusst klein und gedämpft, damit Boden und Gebäude im Vordergrund stehen. Beim Verlegen (b.deutlich) leuchten sie voll.
    // Mitten auf der freien Kachel; neben Gebäude und Weg an einer Ecke, wo kein Weg hinführt.
    function mastBauen(f) {
      const rand = f.gebaeude || f.weg, gross = f.trasse >= 2;
      const x = rand ? f.x + 0.68 : f.x, z = rand ? f.z - 0.39 : f.z;
      const h = (gross ? 0.72 : 0.5) * (b.gedrungen ? 0.8 : 1), dick = (gross ? 0.036 : 0.028) * (b.gedrungen ? 1.5 : b.streben ? 0.75 : 1);
      const licht = f.trasseAn ? b.strom : AUS, spitze = BODEN + h;
      teil('sechseck', 'matt', b.sockel, x, BODEN + 0.015, z, 0.085, 0.03, 0.085);
      teil('kegel', 'matt', mastFarbe, x, BODEN + h / 2, z, dick, h, dick);
      if (b.streben) for (let i = 0; i < 3; i++) {
        const w = i * 2.0944 + 0.52;
        stab('zylinder', 'matt', mastFarbe, new THREE.Vector3(x + Math.cos(w) * 0.12, BODEN, z + Math.sin(w) * 0.12), new THREE.Vector3(x, BODEN + h * 0.6, z), 0.02);
      }
      if (b.kragen) [0.4, 0.6].forEach((p) => teil('zylinder', 'matt', b.sockel, x, BODEN + h * p, z, dick * 3.6, 0.02, dick * 3.6));
      if (b.segel) {
        hilf.position.set(x, BODEN + h * 0.62, z); hilf.scale.set(0.15, 0.01, 0.1); hilf.rotation.set(0.6, 0.7, 0);
        lege('kasten', 'matt', '#2d4a73');
      }
      // Kopf: kleiner Leuchtpunkt. Hochspannung hat zwei übereinander.
      const spitzen = (gross ? [spitze, spitze - 0.16] : [spitze]).map((y) => {
        teil('kugel', 'leucht', licht, x, y, z, 0.036, 0.036, 0.036);
        if (f.trasseAn && b.deutlich) teil('kugel', 'schein', licht, x, y, z, 0.12, 0.12, 0.12);
        return new THREE.Vector3(x, y, z);
      });
      return { q: f.q, r: f.r, x, z, hoehe: h, spitzen, an: f.trasseAn };
    }

    // ---------- Leitungen zwischen benachbarten Masten (und zu Arche und Umspannwerk) ----------
    // Liegen Trassen flächig nebeneinander, ergäbe jedes Nachbarpaar ein dichtes Netz. Deshalb: von den Stromquellen
    // aus jeden Mast einmal anschließen, dazu alle Verbindungen, die kein Dreieck bilden (echte Ringe bleiben sichtbar).
    function leitungenBauen(alle) {
      const nachbarn = (k) => {
        const [q, r] = k.split(',').map(Number);
        return RICHTUNGEN.map(({ dq, dr }) => (q + dq) + ',' + (r + dr)).filter((n) => alle.has(n));
      };
      const paar = (a, e) => (a < e ? a + '|' + e : e + '|' + a);
      const gezogen = new Set(), besucht = new Set();
      const ziehe = (k, n) => {
        const m = alle.get(k), o = alle.get(n);
        if (gezogen.has(paar(k, n)) || (m.knoten && o.knoten)) return;
        gezogen.add(paar(k, n));
        const doppelt = m.spitzen.length > 1 && o.spitzen.length > 1;
        for (let i = 0; i < (doppelt ? 2 : 1); i++) leitung(m.spitzen[i], o.spitzen[i], m.an && o.an);
      };
      const ausbreiten = (offen, gilt) => {
        offen.forEach((k) => besucht.add(k));
        for (let i = 0; i < offen.length; i++) nachbarn(offen[i]).forEach((n) => {
          if (besucht.has(n) || !gilt(alle.get(n)) || (alle.get(offen[i]).knoten && alle.get(n).knoten)) return;
          besucht.add(n); offen.push(n); ziehe(offen[i], n);
        });
      };
      ausbreiten([...alle.keys()].filter((k) => alle.get(k).knoten && alle.get(k).an), (m) => m.an);
      alle.forEach((m, k) => { if (!besucht.has(k)) ausbreiten([k], (n) => !!n.an === !!m.an); });
      alle.forEach((m, k) => {
        const nb = nachbarn(k);
        nb.forEach((n) => { if (k < n && !nachbarn(n).some((x) => nb.includes(x))) ziehe(k, n); });
      });
    }
    function leitung(a, e, an) {
      const farbe = an ? leitungFarbe : AUS, n = b.durchhang ? 5 : 1;
      let alt = a;
      for (let i = 1; i <= n; i++) {
        const p = i / n, neu = a.clone().lerp(e, p);
        neu.y -= b.durchhang * 2 * p * (1 - p);
        if (b.leitung === 'seil') stab('zylinder', 'leucht', farbe, alt, neu, 0.018);
        alt = neu;
      }
      if (b.leitung === 'strahl') {
        stab('zylinder', 'leucht', farbe, a, e, 0.014);
        if (an) stab('zylinder', 'schein', farbe, a, e, 0.045);
      } else if (b.leitung === 'rohr') { // geschütztes Rohr, der Strom leuchtet an der Muffe
        stab('zylinder', 'matt', mastFarbe, a, e, 0.028);
        stab('zylinder', 'leucht', farbe, a.clone().lerp(e, 0.45), a.clone().lerp(e, 0.55), 0.038);
      }
    }

    // ---------- Alles auf einmal zeichnen ----------
    function zeichneTeile() {
      const FORMEN = {
        kasten: () => new THREE.BoxGeometry(1, 1, 1),
        sechseck: () => new THREE.CylinderGeometry(1, 1, 1, 6),
        zylinder: () => new THREE.CylinderGeometry(0.5, 0.5, 1, 8),
        kegel: () => new THREE.CylinderGeometry(0.6, 1, 1, 8),
        kugel: () => new THREE.SphereGeometry(1, 10, 8),
        bogen: () => new THREE.TorusGeometry(1, 0.13, 5, 12, Math.PI).rotateY(Math.PI / 2),
        roehre: () => new THREE.CylinderGeometry(1, 1, 1, 12, 1, true, 0, Math.PI).rotateZ(Math.PI / 2),
        kuppel: () => new THREE.SphereGeometry(1, 12, 6, 0, Math.PI * 2, 0, Math.PI / 2)
      };
      const STOFFE = {
        matt: () => new THREE.MeshLambertMaterial(),
        leucht: () => new THREE.MeshBasicMaterial(),
        schein: () => new THREE.MeshBasicMaterial({ transparent: true, opacity: 0.3, depthWrite: false }),
        glas: () => new THREE.MeshLambertMaterial({ transparent: true, opacity: 0.22, depthWrite: false, side: THREE.DoubleSide })
      };
      const farben = {};
      Object.entries(teile).forEach(([k, liste]) => {
        const [form, stoff] = k.split('|');
        const m = new THREE.InstancedMesh(FORMEN[form](), STOFFE[stoff](), liste.length);
        liste.forEach((t, i) => {
          m.setMatrixAt(i, t.matrix);
          m.setColorAt(i, farben[t.farbe] = farben[t.farbe] || new THREE.Color(t.farbe));
        });
        ziel.add(m);
      });
    }
  }

  // umgebung() setzt das Modul netz (src/module/netz.js): liefert die Bedingungen der gezeigten Siedlung
  window.NetzBau = { bauweise, baue, umgebung: () => null };
})();
