// Einfache Grafik: schlichte Farben ohne Bodentexturen, wie im Grundgerüst vor den Texturen.
// Einfach.an sagt karte.js und globus.js, welche Stufe gilt (gesetzt von src/module/grafik.js). Gezeichnet wird
// immer nur die gewählte Stufe. Beide Stufen zeigen dieselben Spieldaten, nur anders.
//   boden(…)   Kacheln für Siedlung und Kontinent, dazu Bäume und Berge
//   netz(…)    Masten und Leitungen; Wege sind eingefärbte Kacheln
//   KUGEL      Farben für den Globus (gemalt wird in globus.js, flach())
(function () {
  'use strict';

  const RADIUS = 0.96;       // etwas kleiner als die Kachel, damit Fugen bleiben
  const FARBE = {
    frei: 0x1a2240, unbekannt: 0x141a32, gesperrt: 0x0f1428, gewaehlt: 0x23425a, strom: 0x3b3820, pfad: 0x2c6b5a,
    rand: 0x2a355c, randGewaehlt: 0x4fc1c6, randErreichbar: 0x7f8cc0, mast: 0xd97706, leitung: 0xf59e0b, mastLeise: 0x8a5a26, leitungLeise: 0x6e5026, aus: 0x565a66
  };
  const WEG = [null, 0x7a6545, 0x5c6068, 0x4a5a8a];   // Weg, Straße, Magnetbahn
  const GELAENDE = { Ebene: '#5f8a4a', Wald: '#2f6b3d', 'Hügel': '#8a7a4a', Gebirge: '#7d7f8c', See: '#2f5f9a' };
  const NEBEL = 0x1a2140;
  const KUGEL = { meer: '#24508a', gelaende: GELAENDE, unerkundet: { tropisch: '#27562b', trocken: '#7d6539', 'gemäßigt': '#4e603d', arktisch: '#8a8f94' } };

  function kachelFarbe(k, kontinent, c) {
    if (kontinent) {
      c.set(k.schatten ? NEBEL : GELAENDE[k.gelaende] || '#555555');
      return k.zustand === 'gewaehlt' ? c.offsetHSL(0, 0, 0.12) : c;
    }
    if (k.gesperrt) return c.set(FARBE.gesperrt);
    if (k.zustand === 'pfad') return c.set(FARBE.pfad);
    if (k.weg) { c.set(WEG[k.weg]); if (!k.wegAn) c.multiplyScalar(0.5); return k.zustand === 'gewaehlt' ? c.offsetHSL(0, 0, 0.12) : c; }
    return c.set(k.zustand ? FARBE[k.zustand] : k.schatten ? FARBE.unbekannt : FARBE.frei);
  }

  // liste wie in karte.js: [{ q, r, x, z, oben, hoehe, gesperrt, schatten, gelaende, zustand, weg, wegAn }]
  // Gibt { objekte, hover("q,r" oder null) } zurück. Alle Kacheln sind ein einziges 3D-Objekt.
  function boden(THREE, liste, kontinent) {
    const kacheln = new THREE.InstancedMesh(new THREE.CylinderGeometry(RADIUS, RADIUS, 1, 6), new THREE.MeshLambertMaterial(), liste.length);
    const o = new THREE.Object3D(), c = new THREE.Color(), nummer = {};
    const orte = [], farben = [];
    liste.forEach((k, i) => {
      nummer[k.q + ',' + k.r] = i;
      o.position.set(k.x, k.oben - k.hoehe / 2, k.z); o.scale.set(1, k.hoehe, 1); o.updateMatrix();
      kacheln.setMatrixAt(i, o.matrix);
      kacheln.setColorAt(i, kachelFarbe(k, kontinent, c));
      // Kanten: oberer Rand und die sechs senkrechten
      c.set(k.zustand === 'gewaehlt' ? FARBE.randGewaehlt : k.zustand === 'erreichbar' ? FARBE.randErreichbar : FARBE.rand);
      const ecke = (n) => [k.x + RADIUS * Math.sin(n * Math.PI / 3), k.z + RADIUS * Math.cos(n * Math.PI / 3)];
      for (let n = 0; n < 6; n++) {
        const [x1, z1] = ecke(n), [x2, z2] = ecke(n + 1);
        orte.push(x1, k.oben, z1, x2, k.oben, z2, x1, k.oben, z1, x1, k.oben - k.hoehe, z1);
        for (let p = 0; p < 4; p++) farben.push(c.r, c.g, c.b);
      }
    });
    kacheln.userData = { kacheln: liste };
    const form = new THREE.BufferGeometry();
    form.setAttribute('position', new THREE.Float32BufferAttribute(orte, 3));
    form.setAttribute('color', new THREE.Float32BufferAttribute(farben, 3));
    const objekte = [kacheln, new THREE.LineSegments(form, new THREE.LineBasicMaterial({ vertexColors: true }))];

    if (kontinent) {
      const von = (gelaende) => liste.filter((k) => !k.schatten && k.gelaende === gelaende);
      const baeume = von('Wald').flatMap((k) => [[-0.35, -0.2], [0.3, -0.25], [0, 0.35]].map(([dx, dz]) => [k.x + dx, k.oben + 0.22, k.z + dz]));
      const berge = von('Gebirge').map((k) => [k.x, k.oben + 0.4, k.z]);
      [[baeume, [0.18, 0.45, 6], 0x1f4d2b], [berge, [0.55, 0.8, 5], 0x9a9caa]].forEach(([stellen, mass, farbe]) => {
        if (!stellen.length) return;
        const m = new THREE.InstancedMesh(new THREE.ConeGeometry(...mass), new THREE.MeshLambertMaterial({ color: farbe }), stellen.length);
        stellen.forEach((s, i) => m.setMatrixAt(i, new THREE.Matrix4().makeTranslation(...s)));
        m.userData = { deko: true };
        objekte.push(m);
      });
    }

    let hell = null;
    function hover(schluessel) {
      const setze = (s, mehr) => {
        const i = s ? nummer[s] : undefined;
        if (i === undefined) return;
        kachelFarbe(liste[i], kontinent, c);
        kacheln.setColorAt(i, mehr ? c.offsetHSL(0, 0, 0.08) : c);
        kacheln.instanceColor.needsUpdate = true;
      };
      setze(hell, false); setze(schluessel, true); hell = schluessel;
    }
    return { objekte, hover };
  }

  // Gleiche Ein- und Ausgabe wie NetzBau.baue: gibt für jeden Mast { q, r, x, z, hoehe } zurück (für die Klickflächen)
  // deutlich = true beim Verlegen: Trassen in voller Farbe, sonst zurückhaltend
  function netz(THREE, ziel, felder, knoten, unten, deutlich) {
    const farbeMast = deutlich ? FARBE.mast : FARBE.mastLeise, farbeLeitung = deutlich ? FARBE.leitung : FARBE.leitungLeise;
    const spitzen = new Map(), masten = [];
    knoten.forEach((k) => spitzen.set(k.q + ',' + k.r, { ort: [k.x, k.y, k.z], an: k.an, knoten: true }));
    felder.filter((f) => f.trasse).forEach((f) => {
      // Neben einem Gebäude rückt der Mast an den Rand der Kachel
      const hoehe = f.trasse >= 2 ? 0.8 : 0.55, x = f.gebaeude ? f.x + 0.62 : f.x, z = f.gebaeude ? f.z - 0.36 : f.z, s = f.q + ',' + f.r;
      masten.push({ q: f.q, r: f.r, x, z, hoehe, an: f.trasseAn });
      if (!spitzen.has(s)) spitzen.set(s, { ort: [x, unten + hoehe - 0.06, z], an: f.trasseAn });
    });
    if (masten.length) {
      const o = new THREE.Object3D(), c = new THREE.Color();
      const pfosten = new THREE.InstancedMesh(new THREE.CylinderGeometry(0.035, 0.045, 1, 6), new THREE.MeshLambertMaterial(), masten.length);
      const quer = new THREE.InstancedMesh(new THREE.BoxGeometry(0.24, 0.04, 0.04), new THREE.MeshLambertMaterial(), masten.length);
      masten.forEach((m, i) => {
        c.set(m.an ? farbeMast : FARBE.aus);
        o.position.set(m.x, unten + m.hoehe / 2, m.z); o.scale.set(1, m.hoehe, 1); o.updateMatrix(); pfosten.setMatrixAt(i, o.matrix); pfosten.setColorAt(i, c);
        o.position.y = unten + m.hoehe - 0.06; o.scale.set(1, 1, 1); o.updateMatrix(); quer.setMatrixAt(i, o.matrix); quer.setColorAt(i, c);
      });
      ziel.add(pfosten, quer);
    }
    // Leitungen zwischen Nachbarn, jedes Paar nur einmal
    const an = [], aus = [];
    spitzen.forEach((m, k) => {
      const [q, r] = k.split(',').map(Number);
      [[1, 0], [0, 1], [-1, 1]].forEach(([dq, dr]) => {
        const n = spitzen.get((q + dq) + ',' + (r + dr));
        if (n && !(m.knoten && n.knoten)) (m.an && n.an ? an : aus).push(...m.ort, ...n.ort);
      });
    });
    [[an, farbeLeitung], [aus, FARBE.aus]].forEach(([p, farbe]) => {
      if (p.length) ziel.add(new THREE.LineSegments(new THREE.BufferGeometry().setAttribute('position', new THREE.Float32BufferAttribute(p, 3)), new THREE.LineBasicMaterial({ color: farbe })));
    });
    return masten;
  }

  window.Einfach = { an: false, boden, netz, KUGEL };
})();
