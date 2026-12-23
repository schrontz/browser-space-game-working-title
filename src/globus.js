// Globus: der ganze Planet als drehbare Kugel (three.js). Die Daten liefert src/module/planeten.js.
// Bedienung:
//   ziehen (Maus oder ein Finger) = drehen, links/rechts und hoch/runter
//   Mausrad oder zwei Finger = zoomen, Klick auf einen Kontinent = auswählen
//   Tastatur: Pfeiltasten drehen, + und − zoomen
// Oberfläche und Wolken werden im Browser gemalt. Unter den Wolken liegt nichts versteckt:
// Der Server schickt nur entdeckte Kontinente.
(function () {
  'use strict';

  const THREE_URL = 'https://cdn.jsdelivr.net/npm/three@0.188.0/build/three.module.js';
  const RAD = Math.PI / 180, WURZEL3 = Math.sqrt(3);
  const BLICKWINKEL = 32, ABSTAND = 4.1;      // Kamera
  const ZOOM_MIN = 0.8, ZOOM_MAX = 4;
  const NEIGUNG_MAX = 85;                     // nicht über die Pole kippen, sonst steht alles kopf
  const KLICK_TOLERANZ = 5;                   // Pixel: weniger Bewegung gilt als Klick
  const RAND_KLAR = 3, RAND_WOLKEN = 11;      // Grad um einen Kontinent: wolkenfrei bis …, dicht ab …

  // Punkt auf der Kugel. Passt zur Textur von SphereGeometry (Länge 0 in der Bildmitte).
  const punkt = (breite, laenge) => {
    const b = breite * RAD, l = laenge * RAD;
    return [Math.cos(b) * Math.cos(l), Math.sin(b), -Math.cos(b) * Math.sin(l)];
  };
  const rgb = (hex) => { const n = parseInt(hex.slice(1), 16); return [n >> 16, (n >> 8) & 255, n & 255]; };
  const weich = (a, b, x) => { const t = Math.min(1, Math.max(0, (x - a) / (b - a))); return t * t * (3 - 2 * t); };

  // Geglätteter Zufall im Raum, damit auf der Kugel keine Naht entsteht. Ergebnis etwa 0 bis 1.
  function rauschen(saat) {
    const h = (x, y, z) => {
      let n = Math.imul(x, 374761393) ^ Math.imul(y, 668265263) ^ Math.imul(z, 1274126177) ^ saat;
      n = Math.imul(n ^ (n >>> 13), 1103515245);
      return ((n ^ (n >>> 16)) >>> 0) / 4294967296;
    };
    const eins = (x, y, z) => {
      const xi = Math.floor(x), yi = Math.floor(y), zi = Math.floor(z);
      let u = x - xi, v = y - yi, w = z - zi;
      u = u * u * (3 - 2 * u); v = v * v * (3 - 2 * v); w = w * w * (3 - 2 * w);
      const zeile = (dy, dz) => { const a = h(xi, yi + dy, zi + dz); return a + (h(xi + 1, yi + dy, zi + dz) - a) * u; };
      const a = zeile(0, 0), b = zeile(1, 0), c = zeile(0, 1), d = zeile(1, 1);
      const e = a + (b - a) * v;
      return e + (c + (d - c) * v - e) * w;
    };
    return (x, y, z, stufen) => {
      let summe = 0, staerke = 0.5, gesamt = 0;
      for (let i = 0; i < stufen; i++) { summe += staerke * eins(x, y, z); gesamt += staerke; staerke /= 2; x *= 2.03; y *= 2.03; z *= 2.03; }
      return summe / gesamt;
    };
  }

  // Kontinent vorbereiten: Felder um ihren Schwerpunkt, so skaliert, dass sie in den Radius passen
  function vorbereiten(k) {
    const orte = k.felder.map((f) => [WURZEL3 * (f.x + f.y / 2), 1.5 * f.y]);
    const mx = orte.reduce((s, p) => s + p[0], 0) / orte.length, my = orte.reduce((s, p) => s + p[1], 0) / orte.length;
    const weit = Math.max(...orte.map((p) => Math.hypot(p[0] - mx, p[1] - my))) + 1;
    const b = k.breite * RAD, l = k.laenge * RAD;
    return {
      ...k, mx, my, proGrad: weit / k.radius, mitte: punkt(k.breite, k.laenge),
      ost: [-Math.sin(l), 0, -Math.cos(l)],
      nord: [-Math.sin(b) * Math.cos(l), Math.cos(b), Math.sin(b) * Math.sin(l)],
      karte: new Map(k.felder.map((f) => [f.x + ',' + f.y, f]))
    };
  }
  const winkelZu = (k, p) => Math.acos(Math.min(1, Math.max(-1, p[0] * k.mitte[0] + p[1] * k.mitte[1] + p[2] * k.mitte[2]))) / RAD;
  // Kugelpunkt → Feld des Kontinents (oder undefined). dx, dy verschieben etwas, das macht die Küste natürlich.
  function feldBei(k, p, winkel, dx, dy) {
    const o = p[0] * k.ost[0] + p[2] * k.ost[2], n = p[0] * k.nord[0] + p[1] * k.nord[1] + p[2] * k.nord[2];
    const lang = Math.hypot(o, n) || 1, s = winkel * k.proGrad / lang;
    const x = k.mx + o * s + dx, y = k.my - n * s + dy;
    // nächstes Sechseck
    const r = y / 1.5, q = x / WURZEL3 - r / 2, t = -q - r;
    let rq = Math.round(q), rr = Math.round(r); const rt = Math.round(t);
    const aq = Math.abs(rq - q), ar = Math.abs(rr - r), at = Math.abs(rt - t);
    if (aq > ar && aq > at) rq = -rr - rt; else if (ar > at) rr = -rq - rt;
    return k.karte.get(rq + ',' + rr);
  }
  // Mittelpunkt eines Feldes auf der Kugel (für Symbole)
  function feldPunkt(k, x, y) {
    const o = WURZEL3 * (x + y / 2) - k.mx, n = k.my - 1.5 * y, lang = Math.hypot(o, n);
    if (!lang) return k.mitte;
    const w = (lang / k.proGrad) * RAD, c = Math.cos(w), s = Math.sin(w) / lang;
    return [0, 1, 2].map((i) => k.mitte[i] * c + (k.ost[i] * o + k.nord[i] * n) * s);
  }

  // Bild für die Kugel: jeder Bildpunkt entspricht einer Länge und Breite
  function malen(breitePx, jePunkt) {
    const hoehePx = breitePx / 2, c = document.createElement('canvas');
    c.width = breitePx; c.height = hoehePx;
    const ctx = c.getContext('2d'), bild = ctx.createImageData(breitePx, hoehePx), d = bild.data;
    for (let j = 0; j < hoehePx; j++) {
      const breite = 90 - ((j + 0.5) / hoehePx) * 180, cb = Math.cos(breite * RAD), y = Math.sin(breite * RAD);
      for (let i = 0; i < breitePx; i++) {
        const l = (((i + 0.5) / breitePx) * 360 - 180) * RAD;
        jePunkt([cb * Math.cos(l), y, -cb * Math.sin(l)], breite, d, (j * breitePx + i) * 4);
      }
    }
    ctx.putImageData(bild, 0, 0);
    return c;
  }
  function maleOberflaeche(daten, kontinente, z) {
    const meer = rgb(daten.farben.meer), flach = rgb(daten.farben.kueste), eis = rgb(daten.farben.eis);
    const land = kontinente.map((k) => rgb(k.farbe));
    const gelaende = Object.fromEntries(Object.entries(daten.farben.gelaende).map(([n, f]) => [n, rgb(f)]));
    return malen(2048, (p, breite, d, o) => {
      const fein = z(p[0] * 9, p[1] * 9, p[2] * 9, 3);
      let farbe = meer, hell = 0.86 + 0.28 * fein;
      if (Math.abs(breite) + (fein - 0.5) * 16 > 80) { farbe = eis; hell = 0.94 + 0.1 * fein; }
      for (let n = 0; n < kontinente.length; n++) {
        const k = kontinente[n], w = winkelZu(k, p);
        if (w > k.radius + 4) continue;
        const dx = (z(p[0] * 14 + 7, p[1] * 14, p[2] * 14, 3) - 0.5) * 2.2, dy = (z(p[0] * 14, p[1] * 14 + 31, p[2] * 14, 3) - 0.5) * 2.2;
        const f = feldBei(k, p, w, dx, dy);
        if (f) { farbe = (f.gelaende && gelaende[f.gelaende]) || land[n]; hell = (f.gelaende ? 0.88 : 0.62) + 0.3 * fein; }
        else if (farbe === meer && (feldBei(k, p, w, dx + 0.7, dy) || feldBei(k, p, w, dx - 0.7, dy) || feldBei(k, p, w, dx, dy + 0.7) || feldBei(k, p, w, dx, dy - 0.7))) farbe = flach;
      }
      d[o] = farbe[0] * hell; d[o + 1] = farbe[1] * hell; d[o + 2] = farbe[2] * hell; d[o + 3] = 255;
    });
  }
  function maleWolken(kontinente, z, wolkenfreiBis) {
    return malen(1024, (p, breite, d, o) => {
      const n = z(p[0] * 3 + 50, p[1] * 5, p[2] * 3, 5);
      let zu = 1;
      kontinente.forEach((k) => { zu = Math.min(zu, weich(k.radius + RAND_KLAR, k.radius + RAND_WOLKEN, winkelZu(k, p) + (n - 0.5) * 14)); });
      // Vom Satelliten abgetastet: von Süden her frei bis zu dieser Breite
      if (wolkenfreiBis >= 90) zu = 0;
      else if (wolkenfreiBis > -90) zu = Math.min(zu, weich(wolkenfreiBis - 6, wolkenfreiBis, breite + (n - 0.5) * 6));
      const hell = 150 + 100 * weich(0.25, 0.75, n);
      d[o] = hell * 0.93; d[o + 1] = hell * 0.96; d[o + 2] = hell; d[o + 3] = 255 * zu * (0.93 + 0.07 * n);
    });
  }

  function erstelle(container, beiWahl) {
    let THREE = null, daten = null, kontinente = [], gemalt = null, ausgerichtet = null;
    let szene, kamera, renderer, kugel, wolken, licht, strahl, schildEbene, schilder = [];
    let neuZeichnen = true;
    const ansicht = { laenge: 0, breite: 15, zoom: 1 };

    import(THREE_URL).then((m) => { THREE = m; aufbauen(); if (daten) zeichne(daten); }).catch((e) => {
      container.textContent = 'Der Globus konnte nicht geladen werden: ' + (e.message || e);
    });

    function aufbauen() {
      renderer = new THREE.WebGLRenderer({ antialias: true });
      renderer.setPixelRatio(Math.min(window.devicePixelRatio || 1, 2));
      renderer.setClearColor(0x0b1020);
      container.appendChild(renderer.domElement);
      schildEbene = document.createElement('div');
      schildEbene.className = 'karte-schilder';
      container.appendChild(schildEbene);
      szene = new THREE.Scene();
      szene.add(new THREE.AmbientLight(0xc8d4ff, 1.5));
      licht = new THREE.DirectionalLight(0xffffff, 2.4);
      szene.add(licht);
      kamera = new THREE.PerspectiveCamera(BLICKWINKEL, 1, 0.1, 100);
      strahl = new THREE.Raycaster();
      kugel = new THREE.Mesh(new THREE.SphereGeometry(1, 96, 64), new THREE.MeshLambertMaterial({ color: 0x24508a }));
      wolken = new THREE.Mesh(new THREE.SphereGeometry(1.012, 96, 64), new THREE.MeshLambertMaterial({ transparent: true, visible: false }));
      szene.add(kugel, wolken);
      sterne();
      new ResizeObserver(groesseAnpassen).observe(container);
      steuerungEinrichten();
      groesseAnpassen();
      requestAnimationFrame(schleife);
    }
    function sterne() {
      const orte = [];
      for (let i = 0; i < 700; i++) {
        const y = Math.random() * 2 - 1, w = Math.random() * 2 * Math.PI, r = Math.sqrt(1 - y * y);
        orte.push(new THREE.Vector3(Math.cos(w) * r, y, Math.sin(w) * r).multiplyScalar(50));
      }
      szene.add(new THREE.Points(new THREE.BufferGeometry().setFromPoints(orte),
        new THREE.PointsMaterial({ color: 0x9aa6d6, size: 1.6, sizeAttenuation: false })));
    }

    // ---------- Kamera ----------
    function groesseAnpassen() {
      const b = container.clientWidth, h = container.clientHeight;
      if (!b || !h) return;
      renderer.setSize(b, h, false);
      kamera.aspect = b / h;
      kameraSetzen();
    }
    function kameraSetzen() {
      // Im Hochformat weiter weg, damit die ganze Kugel in die Breite passt
      const d = ABSTAND / Math.min(1, kamera.aspect);
      kamera.position.set(...punkt(ansicht.breite, ansicht.laenge)).multiplyScalar(d);
      kamera.zoom = ansicht.zoom;
      kamera.lookAt(0, 0, 0);
      kamera.updateProjectionMatrix();
      kamera.updateMatrixWorld();
      // Das Licht wandert mit, etwas nach links oben versetzt: So liegt nie ein Kontinent ganz im Dunkeln
      licht.position.set(-2, 2, 4).applyQuaternion(kamera.quaternion);
      neuZeichnen = true;
    }
    function drehen(grad, neigen) {
      ansicht.laenge = ((ansicht.laenge + grad + 540) % 360) - 180;
      ansicht.breite = Math.min(NEIGUNG_MAX, Math.max(-NEIGUNG_MAX, ansicht.breite + neigen));
      kameraSetzen();
    }
    function zoomen(f) { ansicht.zoom = Math.min(ZOOM_MAX, Math.max(ZOOM_MIN, ansicht.zoom * f)); kameraSetzen(); }

    // ---------- Daten ----------
    // daten: { bild, farben, wolkenfreiBis, satellit, kontinente: [{ nr, name, farbe, breite, laenge, radius, felder, siedlungen }] }
    function zeichne(neu) {
      daten = neu;
      if (!THREE) return;
      const erstes = ausgerichtet !== neu.bild;   // neuer Planet: einmal den Startkontinent nach vorn drehen
      const kennung = JSON.stringify(neu);
      if (kennung === gemalt) return;
      gemalt = kennung;
      kontinente = neu.kontinente.map(vorbereiten);
      const z = rauschen(neu.bild | 0);
      [[kugel, maleOberflaeche(neu, kontinente, z)], [wolken, maleWolken(kontinente, z, neu.wolkenfreiBis)]].forEach(([m, bild]) => {
        if (m.material.map) m.material.map.dispose();
        m.material.map = new THREE.CanvasTexture(bild);
        m.material.map.colorSpace = THREE.SRGBColorSpace;
        m.material.map.anisotropy = 4;
        m.material.color.set(0xffffff);
        m.material.visible = true;
        m.material.needsUpdate = true;
      });
      schildEbene.innerHTML = ''; schilder = [];
      kontinente.forEach((k) => {
        schild(k.name, 'schild', punkt(Math.max(-88, k.breite - k.radius - 3), k.laenge));
        (k.siedlungen || []).forEach(([x, y]) => schild('🏠', 'k-symbol', feldPunkt(k, x, y)));
      });
      // Der Satellit steht dort, wo er gerade abtastet, über der Länge des Startkontinents
      if (neu.satellit != null) schild('🛰️', 'k-symbol', punkt(neu.satellit, (kontinente.find((k) => k.start) || { laenge: 0 }).laenge + 30));
      // Beim ersten Mal den Startkontinent nach vorn drehen
      const start = kontinente.find((k) => k.start);
      if (erstes && start) { ansicht.laenge = start.laenge; ansicht.breite = start.breite * 0.6; ansicht.zoom = 1; ausgerichtet = neu.bild; }
      kameraSetzen();
    }
    function schild(text, klasse, ort) {
      const el = document.createElement('div');
      el.className = klasse; el.textContent = text;
      schildEbene.appendChild(el);
      schilder.push({ el, pos: new THREE.Vector3(...ort).multiplyScalar(1.015) });
    }

    // ---------- Zeichnen ----------
    function schleife() {
      if (neuZeichnen && container.clientWidth) {
        neuZeichnen = false;
        renderer.render(szene, kamera);
        schilderSetzen();
      }
      requestAnimationFrame(schleife);
    }
    function schilderSetzen() {
      const b = container.clientWidth, h = container.clientHeight, v = new THREE.Vector3();
      schilder.forEach((s) => {
        // Nur Schilder auf der sichtbaren Seite der Kugel
        const vorn = s.pos.dot(kamera.position) > 1.06;
        s.el.style.display = vorn ? '' : 'none';
        if (!vorn) return;
        v.copy(s.pos).project(kamera);
        s.el.style.transform = `translate(${((v.x + 1) / 2) * b}px, ${((1 - v.y) / 2) * h}px) translate(-50%, -50%)`;
      });
    }

    // ---------- Maus, Touch und Tastatur ----------
    function kontinentUnter(x, y) {
      const r = renderer.domElement.getBoundingClientRect();
      strahl.setFromCamera(new THREE.Vector2(((x - r.left) / r.width) * 2 - 1, 1 - ((y - r.top) / r.height) * 2), kamera);
      const t = strahl.intersectObject(kugel, false)[0];
      if (!t) return null;
      const p = t.point.normalize().toArray();
      return kontinente.find((k) => { const w = winkelZu(k, p); return w <= k.radius + 2 && feldBei(k, p, w, 0, 0); }) || null;
    }
    function steuerungEinrichten() {
      const el = renderer.domElement, zeiger = new Map();
      let start = null, gezogen = false, pinch = 0;
      const pinchMass = () => { const [a, b] = [...zeiger.values()]; return Math.hypot(a.x - b.x, a.y - b.y); };
      el.style.touchAction = 'none';
      el.tabIndex = 0;
      el.setAttribute('role', 'img');
      el.setAttribute('aria-label', 'Globus. Pfeiltasten drehen, Plus und Minus zoomen.');
      el.addEventListener('pointerdown', (e) => {
        el.setPointerCapture(e.pointerId);
        zeiger.set(e.pointerId, { x: e.clientX, y: e.clientY });
        if (zeiger.size === 1) { start = { x: e.clientX, y: e.clientY }; gezogen = false; }
        if (zeiger.size === 2) { pinch = pinchMass(); gezogen = true; }
      });
      el.addEventListener('pointermove', (e) => {
        const alt = zeiger.get(e.pointerId);
        if (!alt) { el.style.cursor = kontinentUnter(e.clientX, e.clientY) ? 'pointer' : 'grab'; return; }
        const dx = e.clientX - alt.x, dy = e.clientY - alt.y;
        if (start && Math.hypot(e.clientX - start.x, e.clientY - start.y) > KLICK_TOLERANZ) gezogen = true;
        zeiger.set(e.pointerId, { x: e.clientX, y: e.clientY });
        if (!gezogen) return;
        if (zeiger.size === 2) {
          const neu = pinchMass();
          if (pinch > 0) zoomen(neu / pinch);
          pinch = neu;
        } else {
          // So viel Grad, dass die Oberfläche ungefähr am Finger bleibt
          const proPixel = 125 / Math.min(container.clientWidth, container.clientHeight) / ansicht.zoom;
          el.style.cursor = 'grabbing';
          drehen(-dx * proPixel, dy * proPixel);
        }
      });
      const ende = (e) => {
        const klick = zeiger.size === 1 && !gezogen && e.type === 'pointerup' && e.button === 0;
        zeiger.delete(e.pointerId);
        if (zeiger.size < 2) pinch = 0;
        el.style.cursor = 'grab';
        if (klick) { const k = kontinentUnter(e.clientX, e.clientY); if (k) beiWahl(k.nr); }
      };
      el.addEventListener('pointerup', ende);
      el.addEventListener('pointercancel', ende);
      el.addEventListener('wheel', (e) => { e.preventDefault(); zoomen(Math.exp(-e.deltaY * 0.0015)); }, { passive: false });
      el.addEventListener('keydown', (e) => {
        const t = { ArrowLeft: [-8, 0], ArrowRight: [8, 0], ArrowUp: [0, 8], ArrowDown: [0, -8] }[e.key];
        if (t) drehen(...t); else if (e.key === '+') zoomen(1.2); else if (e.key === '-') zoomen(1 / 1.2); else return;
        e.preventDefault();
      });
    }

    return { zeichne };
  }

  window.Globus = { erstelle };
})();
