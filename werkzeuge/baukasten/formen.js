// Baukasten: macht aus einem Teil (daten.js) ein 3D-Objekt. Weltmaß = Maß / 100, wie im Spiel (Kachelradius 1).
(function () {
  'use strict';
  const RAD = Math.PI / 180, KACHEL = 0.4;   // so breit ist ein Musterfeld in der Welt

  function form(T, p) {
    const b = p.b / 100, h = p.h / 100, t = p.t / 100, o = p.oben / 100;
    let g;
    if (p.form === 'zylinder' || p.form === 'sechseck') g = new T.CylinderGeometry(0.5 * o, 0.5, 1, p.form === 'sechseck' ? 6 : 28).scale(b, h, t);
    else if (p.form === 'kugel') g = new T.SphereGeometry(0.5, 28, 16).scale(b, h, t);
    else if (p.form === 'kuppel') {
      const pkt = [new T.Vector2(0, 0), new T.Vector2(0.5, 0)];
      for (let i = 0; i <= 10; i++) pkt.push(new T.Vector2(0.5 * Math.cos(i * 9 * RAD), Math.sin(i * 9 * RAD)));
      g = new T.LatheGeometry(pkt, 28).translate(0, -0.5, 0).scale(b, h, t);
    } else if (p.form === 'ring') {
      const r = Math.min(h, b * 0.9) / 2; g = new T.TorusGeometry(Math.max(b / 2 - r, 0.005), r, 10, 32).rotateX(Math.PI / 2).scale(1, 1, t / b);
    } else if (p.form === 'bogen') {
      const r = Math.min(t, b, h) / 2, rx = b - r, ry = h - r;   // von unten rechts nach oben links
      class Bogen extends T.Curve { getPoint(u, z = new T.Vector3()) { const w = u * Math.PI / 2; return z.set(-b / 2 + rx * Math.cos(w), -h / 2 + ry * Math.sin(w), 0); } }
      g = new T.TubeGeometry(new Bogen(), 14, r, 12, false);
    } else if (p.form === 'dach' || p.form === 'pult') {
      const x = b / 2, y = h / 2, z = t / 2, f = x * Math.min(o, 1), d = p.form === 'dach';
      const u = [[-x, -y, z], [x, -y, z], [x, -y, -z], [-x, -y, -z]], s = d ? [[-f, y, 0], [f, y, 0]] : [[-x, y, -z], [x, y, -z]];
      const e = [], drei = (...k) => k.forEach((v) => e.push(...v));
      drei(u[0], u[1], s[1]); drei(u[0], s[1], s[0]);           // vorn
      drei(u[2], u[3], s[0]); drei(u[2], s[0], s[1]);           // hinten
      drei(u[1], u[2], s[1]); drei(u[3], u[0], s[0]);           // Seiten
      drei(u[0], u[3], u[2]); drei(u[0], u[2], u[1]);           // unten
      g = new T.BufferGeometry(); g.setAttribute('position', new T.Float32BufferAttribute(e, 3)); g.computeVertexNormals();
    } else {
      g = new T.BoxGeometry(b, h, t);
      if (o !== 1) { const a = g.attributes.position; for (let i = 0; i < a.count; i++) if (a.getY(i) > 0) { a.setX(i, a.getX(i) * o); a.setZ(i, a.getZ(i) * o); } }
    }
    if (g.index) { const n = g.toNonIndexed(); g.dispose(); g = n; }
    if (p.form === 'quader' || p.form === 'sechseck') g.computeVertexNormals();
    muster(T, g, ['zylinder', 'sechseck', 'kuppel', 'kugel'].includes(p.form));
    return g;
  }
  // Musterkoordinaten in Weltmaß, damit Nieten und Ziegel an jedem Teil gleich groß sind
  function muster(T, g, rund) {
    const p = g.attributes.position, uv = new Float32Array(p.count * 2), a = new T.Vector3(), b = new T.Vector3(), c = new T.Vector3(), n = new T.Vector3();
    for (let i = 0; i < p.count; i += 3) {
      a.fromBufferAttribute(p, i); b.fromBufferAttribute(p, i + 1); c.fromBufferAttribute(p, i + 2);
      n.copy(b).sub(a).cross(c.clone().sub(a)).normalize();
      const flach = Math.abs(n.y) > 0.8; let w0 = null;
      [a, b, c].forEach((v, k) => {
        let u, w = v.y;
        if (flach) { u = v.x; w = v.z; }
        else if (rund) {
          const r = Math.max(Math.hypot(a.x, a.z), Math.hypot(b.x, b.z), Math.hypot(c.x, c.z)); let d = Math.atan2(v.z, v.x);
          if (w0 === null) w0 = d; else { if (d - w0 > Math.PI) d -= 2 * Math.PI; if (w0 - d > Math.PI) d += 2 * Math.PI; }
          // Ganze Zahl von Feldern rundherum, sonst gibt es eine Naht
          u = -d / (2 * Math.PI) * Math.max(1, Math.round(2 * Math.PI * r / KACHEL)) * KACHEL;
        } else u = Math.abs(n.x) > Math.abs(n.z) ? v.z : v.x;
        uv[(i + k) * 2] = u / KACHEL; uv[(i + k) * 2 + 1] = w / KACHEL;
      });
    }
    g.setAttribute('uv', new T.BufferAttribute(uv, 2));
  }

  // ---------- Muster als kleine Bilder ----------
  const rgb = (h) => [1, 3, 5].map((i) => parseInt(h.slice(i, i + 2), 16));
  const mix = (a, b, t) => { const x = rgb(a), y = rgb(b); return `rgb(${x.map((v, i) => Math.round(v + (y[i] - v) * t)).join()})`; };
  function zufall(s) { return () => { s = (s * 1664525 + 1013904223) >>> 0; return s / 4294967296; }; }
  const N = 256;
  function bild(m) {
    const c = document.createElement('canvas'), l = document.createElement('canvas'); c.width = c.height = l.width = l.height = N;
    const x = c.getContext('2d'), e = l.getContext('2d'), z = zufall(7), { farbe: f, farbe2: d } = m;
    x.fillStyle = f; x.fillRect(0, 0, N, N); e.fillStyle = m.muster === 'fenster' ? '#000' : '#fff'; e.fillRect(0, 0, N, N);
    const strich = (a, b, w, h, farbe) => { x.fillStyle = farbe; x.fillRect(a, b, w, h); };
    // Runde Flecken, die über den Bildrand hinaus weitergehen
    const fleck = (px, py, r, farbe) => { for (const ox of [-N, 0, N]) for (const oy of [-N, 0, N]) { if (px + ox + r < 0 || px + ox - r > N || py + oy + r < 0 || py + oy - r > N) continue; const v = x.createRadialGradient(px + ox, py + oy, 0, px + ox, py + oy, r); v.addColorStop(0, farbe); v.addColorStop(1, farbe.replace(/[\d.]+\)$/, '0)')); x.fillStyle = v; x.beginPath(); x.arc(px + ox, py + oy, r, 0, 7); x.fill(); } };
    const [r2, g2, b2] = rgb(d);
    if (m.muster === 'platten') { for (let j = 0; j < 2; j++) for (let i = 0; i < 2; i++) { const a = i * 128, b = j * 128; strich(a, b, 128, 128, mix(f, d, z() * 0.25)); strich(a, b, 128, 3, mix(d, '#000000', 0.25)); strich(a, b, 3, 128, mix(d, '#000000', 0.25)); strich(a + 3, b + 3, 125, 2, mix(f, '#ffffff', 0.25)); for (const [p, q] of [[14, 14], [114, 14], [14, 114], [114, 114], [64, 14], [64, 114]]) { x.fillStyle = d; x.beginPath(); x.arc(a + p, b + q, 4, 0, 7); x.fill(); } } }
    if (m.muster === 'blech') for (let i = 0; i < 16; i++) { const v = x.createLinearGradient(i * 16, 0, i * 16 + 16, 0); v.addColorStop(0, d); v.addColorStop(0.5, mix(f, '#ffffff', 0.15)); v.addColorStop(1, d); x.fillStyle = v; x.fillRect(i * 16, 0, 16, N); }
    if (m.muster === 'lamellen') for (let i = 0; i < 8; i++) { strich(0, i * 32, N, 13, d); strich(0, i * 32 + 13, N, 3, mix(f, '#ffffff', 0.3)); }
    if (m.muster === 'beton') { for (let i = 0; i < 60; i++) fleck(z() * N, z() * N, 12 + z() * 40, `rgba(${r2},${g2},${b2},${0.1 + z() * 0.18})`); strich(0, 0, N, 2, d); strich(0, 0, 2, N, d); }
    if (m.muster === 'rost') for (let i = 0; i < 46; i++) fleck(z() * N, z() * N, 8 + z() * z() * 70, `rgba(${r2},${g2},${b2},${0.35 + z() * 0.5})`);
    if (m.muster === 'ziegel') { strich(0, 0, N, N, d); for (let j = 0; j < 16; j++) for (let i = -1; i < 8; i++) strich(i * 32 + (j % 2) * 16 + 1, j * 16 + 1, 30, 14, mix(f, d, ((i + 8) * 7 + j * 5) % 8 / 14)); }
    if (m.muster === 'streifen') { x.fillStyle = d; for (let i = -4; i < 8; i++) { x.beginPath(); x.moveTo(i * 64, N); x.lineTo(i * 64 + 32, N); x.lineTo(i * 64 + 32 + N, 0); x.lineTo(i * 64 + N, 0); x.fill(); } }
    if (m.muster === 'fenster') for (let j = 0; j < 2; j++) for (let i = 0; i < 4; i++) { const a = i * 64 + 14, b = j * 128 + 34, an = (i * 3 + j * 5) % 4 !== 1; strich(a - 3, b - 3, 42, 62, mix(f, '#000000', 0.45)); strich(a, b, 36, 56, an ? d : '#27303c'); if (an) { e.fillStyle = '#fff'; e.fillRect(a, b, 36, 56); } }
    if (m.muster === 'gitter') { x.clearRect(0, 0, N, N); x.strokeStyle = f; x.lineWidth = 22; x.strokeRect(0, 0, N, N); x.lineWidth = 15; x.strokeStyle = d; x.beginPath(); for (const a of [0, 128]) for (const b of [0, 128]) { x.moveTo(a, b); x.lineTo(a + 128, b + 128); x.moveTo(a + 128, b); x.lineTo(a, b + 128); } x.stroke(); x.fillStyle = f; x.fillRect(0, 122, N, 12); x.fillRect(122, 0, 12, N); }
    if (m.muster === 'solar') { for (let i = 0; i < 4; i++) { strich(i * 64, 0, 3, N, d); strich(0, i * 64, N, 3, d); } }
    if (m.muster !== 'gitter' && m.muster !== 'streifen') for (let i = 0; i < 2600; i++) strich(z() * N, z() * N, 1 + z() * 2, 1 + z() * 2, z() < 0.5 ? 'rgba(0,0,0,.05)' : 'rgba(255,255,255,.05)');
    return [c, l];
  }

  const vorrat = new Map();
  function stoff(T, m, farbe) {
    const w = farbe ? { ...m, farbe, farbe2: m.muster === 'fenster' || m.muster === 'streifen' ? m.farbe2 : mix16(farbe) } : m;
    const k = JSON.stringify([w.muster, w.farbe, w.farbe2, w.glanz, w.metall, w.leuchten]);
    if (vorrat.has(k)) return vorrat.get(k);
    const [c, l] = bild(w), tex = (cv) => { const t = new T.CanvasTexture(cv); t.wrapS = t.wrapT = T.RepeatWrapping; t.colorSpace = T.SRGBColorSpace; t.anisotropy = 4; return t; };
    const s = new T.MeshStandardMaterial({ map: tex(c), roughness: 1 - w.glanz / 125, metalness: w.metall / 200 });
    if (w.leuchten) { s.emissive.set(w.muster === 'fenster' ? w.farbe2 : '#ffffff'); s.emissiveIntensity = w.leuchten / 110; s.emissiveMap = w.muster === 'fenster' ? tex(l) : s.map; }
    if (w.muster === 'gitter') { s.alphaTest = 0.35; s.side = T.DoubleSide; }
    vorrat.set(k, s);
    return s;
  }
  const mix16 = (h) => '#' + rgb(h).map((v) => Math.round(v * 0.72).toString(16).padStart(2, '0')).join('');

  const sichtbar = (p, stufe) => p.ab <= stufe && (!p.bis || stufe <= p.bis);
  function stelle(o, p) {
    o.position.set(p.x / 100, (p.y + p.h / 2) / 100, p.z / 100);
    o.rotation.set(p.dx * RAD, p.dy * RAD, p.dz * RAD, 'YXZ');
  }
  function mesh(T, p, materialien) {
    const m = new T.Mesh(form(T, p), stoff(T, materialien.get(p.mat) || materialien.get('huelle'), p.farbe));
    stelle(m, p); m.castShadow = m.receiveShadow = true;
    return m;
  }
  function gebaeude(T, teile, stufe, materialien) {
    const g = new T.Group();
    Object.values(teile).forEach((p) => { if (sichtbar(p, stufe)) g.add(mesh(T, p, materialien)); });
    return g;
  }
  function wegraeumen(o) { o.traverse((k) => { if (k.geometry) k.geometry.dispose(); }); o.removeFromParent(); }
  // Vorschaubild eines Materials für die Palette
  const muster64 = new Map();
  function probe(m) { const k = JSON.stringify([m.muster, m.farbe, m.farbe2]); if (!muster64.has(k)) { const c = document.createElement('canvas'); c.width = c.height = 64; const x = c.getContext('2d'); x.fillStyle = '#1a2340'; x.fillRect(0, 0, 64, 64); x.drawImage(bild(m)[0], 0, 0, 64, 64); muster64.set(k, c.toDataURL()); } return muster64.get(k); }

  window.Formen = { form, mesh, stelle, gebaeude, sichtbar, wegraeumen, probe, RAD };
})();
