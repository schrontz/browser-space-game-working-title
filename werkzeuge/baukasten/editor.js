// Baukasten: die 3D-Ansicht. Zwei Szenen: „bauen“ (Kachel mit Raster, Anfasser) und „spiel“ (echter Spielboden, Kamera wie im Spiel).
(function () {
  'use strict';
  const THREE_URL = 'https://cdn.jsdelivr.net/npm/three@0.188.0/build/three.module.js';
  const W3 = Math.sqrt(3), BODEN = 0.125;     // Oberkante der Kachel im Spiel
  const NEIGUNG = Math.atan(1 / Math.SQRT2);  // Blickwinkel des Spiels
  const SPIEL_HALB = W3 * 6.6 * 1.15;         // halbe Bildhöhe der Siedlungskarte bei 5 Ringen, siehe groesseAnpassen() in src/karte.js
  const klemme = (v, a, b) => Math.min(b, Math.max(a, v)), halb = (v) => Math.round(v * 2) / 2;

  // rufe: { auswahl(ids), aenderung(teile, art), platziert(teile), blick() }
  async function erstelle(feld, rufe) {
    const T = await import(THREE_URL);
    const r = new T.WebGLRenderer({ antialias: true });
    r.setPixelRatio(Math.min(window.devicePixelRatio || 1, 2)); r.shadowMap.enabled = true; r.shadowMap.type = T.PCFShadowMap; r.autoClear = false;
    r.domElement.tabIndex = 0; r.domElement.setAttribute('aria-label', '3D-Ansicht des Gebäudes'); feld.prepend(r.domElement);

    const z = { teile: {}, stufe: 20, materialien: new Map(), modus: 'bauen', auswahl: new Set(), geister: true, darf: true, lupe: true };
    const blick = { bauen: { winkel: Math.PI / 5, neigung: 0.5, zoom: 1, x: 0, y: 0.45, z: 0, halb: 1.5 }, spiel: { winkel: Math.PI / 4, neigung: NEIGUNG, zoom: 1, x: 0, y: 0, z: 0, halb: SPIEL_HALB } };
    const kamera = new T.OrthographicCamera(-1, 1, 1, -1, 0.1, 200), strahl = new T.Raycaster();
    let neu = true;

    function licht(szene, weite) {
      szene.add(new T.HemisphereLight(0xc8d4ff, 0x1a1f33, 1.6));   // gleiches Licht wie im Spiel
      const s = new T.DirectionalLight(0xffffff, 2.2); s.position.set(6, 12, 4); s.castShadow = true; s.shadow.mapSize.set(2048, 2048);
      Object.assign(s.shadow.camera, { left: -weite, right: weite, top: weite, bottom: -weite, near: 1, far: 30 }); s.shadow.normalBias = 0.012; s.shadow.bias = -0.0004;
      szene.add(s);
    }

    // ---------- Szene „bauen“ ----------
    const bau = new T.Scene(); licht(bau, 3);
    const hilfe = new T.Group(), bauTeile = new T.Group(), geister = new T.Group(), rahmen = new T.Group(), griffe = new T.Group(), schwebend = new T.Group();
    bau.add(hilfe, bauTeile, geister, rahmen, griffe, schwebend);
    const kachel = new T.Mesh(new T.CylinderGeometry(1, 1, 0.25, 6), [new T.MeshLambertMaterial({ color: 0x39452f }), new T.MeshLambertMaterial({ color: 0x64774a }), new T.MeshLambertMaterial({ color: 0x333333 })]);
    kachel.position.y = -BODEN; kachel.receiveShadow = true; bau.add(kachel);
    {
      const p = [], hell = [];
      const innen = (x, y) => Math.abs(x) <= W3 / 2 + 1e-6 && Math.abs(y) <= 1 - Math.abs(x) / W3 + 1e-6;
      for (let i = -9; i <= 9; i++) { const v = i / 10, ziel = i ? p : hell; if (Math.abs(v) <= W3 / 2) { const e = 1 - Math.abs(v) / W3; ziel.push(v, 0.002, -e, v, 0.002, e); } const e = Math.min(W3 / 2, (1 - Math.abs(v)) * W3); if (innen(0, v)) ziel.push(-e, 0.002, v, e, 0.002, v); }
      const linie = (a, f, o) => { const g = new T.BufferGeometry(); g.setAttribute('position', new T.Float32BufferAttribute(a, 3)); hilfe.add(new T.LineSegments(g, new T.LineBasicMaterial({ color: f, transparent: true, opacity: o }))); };
      linie(p, 0xffffff, 0.14); linie(hell, 0xffffff, 0.4);
      const nachbarn = []; for (let k = 0; k < 6; k++) { const w = k * Math.PI / 3, mx = W3 * Math.cos(w), mz = W3 * Math.sin(w); for (let i = 0; i < 6; i++) for (const j of [i, i + 1]) { const a = Math.PI / 6 + j * Math.PI / 3; nachbarn.push(mx + Math.cos(a), -0.002, mz + Math.sin(a)); } }
      linie(nachbarn, 0x6f7fb8, 0.35);
    }
    const geistStoff = new T.MeshBasicMaterial({ color: 0x9fb0ea, transparent: true, opacity: 0.13, depthWrite: false });
    const meshes = new Map();   // id → { m, teil, stand }

    function abgleichen() {     // nur neu bauen, was sich geändert hat
      for (const [id, e] of meshes) { const p = z.teile[id]; if (p !== e.teil || e.stand !== z.stand) { Formen.wegraeumen(e.m); meshes.delete(id); } }
      for (const [id, p] of Object.entries(z.teile)) {
        let e = meshes.get(id);
        if (!e) { e = { m: Formen.mesh(T, p, z.materialien), teil: p, stand: z.stand }; e.stoff = e.m.material; e.m.userData.id = id; meshes.set(id, e); }
        const da = Formen.sichtbar(p, z.stufe), geist = !da && z.geister && z.modus === 'bauen';
        e.m.visible = da || geist; e.m.material = geist ? geistStoff : e.stoff; e.m.castShadow = da;
        (geist ? geister : bauTeile).add(e.m);
      }
      z.auswahl.forEach((id) => { if (!z.teile[id]) z.auswahl.delete(id); });
      auswahlZeigen(); neu = true;
    }
    const kantenStoff = new T.LineBasicMaterial({ color: 0x5ff0f5, depthTest: false }), griffStoff = new T.MeshBasicMaterial({ color: 0x5ff0f5, depthTest: false }), hubStoff = new T.MeshBasicMaterial({ color: 0xffc64d, depthTest: false });
    const kugel = new T.SphereGeometry(1, 14, 10), kegel = new T.ConeGeometry(1, 2.2, 14);
    const SEITEN = [['b', 1, 0, 0], ['b', -1, 0, 0], ['t', 0, 0, 1], ['t', 0, 0, -1], ['h', 0, 1, 0]];
    function auswahlZeigen() {
      while (rahmen.children.length) Formen.wegraeumen(rahmen.children[0]);
      griffe.clear();
      const ids = [...z.auswahl].filter((id) => meshes.has(id) && meshes.get(id).m.visible);
      if (!ids.length || schwebend.children.length) return;
      const box = new T.Box3();
      ids.forEach((id) => {
        const { m } = meshes.get(id); m.updateMatrixWorld(true); box.expandByObject(m);
        const l = new T.LineSegments(new T.EdgesGeometry(m.geometry, 25), kantenStoff); l.position.copy(m.position); l.quaternion.copy(m.quaternion); l.renderOrder = 5; rahmen.add(l);
      });
      if (!z.darf) return;
      if (ids.length === 1) {
        const p = z.teile[ids[0]], { m } = meshes.get(ids[0]), lang = { b: p.b, h: p.h, t: p.t };
        SEITEN.forEach(([mass, x, y, q]) => {
          const g = new T.Mesh(kugel, griffStoff), a = new T.Vector3(x, y, q).applyQuaternion(m.quaternion);
          g.position.copy(m.position).addScaledVector(a, lang[mass] / 200 + 0.03); g.renderOrder = 6; g.userData = { griff: mass, achse: a }; griffe.add(g);
        });
      }
      const h = new T.Mesh(kegel, hubStoff); h.position.set((box.min.x + box.max.x) / 2, box.max.y + 0.17, (box.min.z + box.max.z) / 2); h.renderOrder = 6; h.userData = { griff: 'hub', achse: new T.Vector3(0, 1, 0) }; griffe.add(h);
    }

    // ---------- Szene „spiel“ ----------
    const spiel = new T.Scene(); licht(spiel, 11);
    const spielTeile = new T.Group(); spiel.add(spielTeile);
    let spielBoden = null, spielGrund = null, sp = { planet: 0, umgebung: 'stufen', andere: [], stufen: 20 };
    const punkt = (q, k) => [W3 * (q + k / 2), 1.5 * k];
    function spielBauen() {
      while (spielTeile.children.length) Formen.wegraeumen(spielTeile.children[0]);
      if (!spielBoden) {
        spielBoden = Kachelboden.erstelle(T, r);
        const s = new T.Mesh(new T.PlaneGeometry(24, 24), new T.ShadowMaterial({ opacity: 0.38 })); s.rotation.x = -Math.PI / 2; s.position.y = BODEN + 0.003; s.receiveShadow = true; spiel.add(s);
      }
      const { steckbrief, zone } = Daten.PLANETEN[sp.planet], liste = [], vk = { '3,-1': 'Ferrit', '-3,1': 'Wasser', '-1,3': 'Quarzit', '1,-3': 'Kohle', '4,-3': 'Gestein', '-4,3': 'Ferrit' };
      for (let q = -6; q <= 6; q++) for (let k = -6; k <= 6; k++) { const d = (Math.abs(q) + Math.abs(k) + Math.abs(q + k)) / 2; if (d > 6) continue; const [x, y] = punkt(q, k), zu = d > 5; liste.push({ q, r: k, x, z: y, schatten: zu, oben: BODEN - (zu ? 0.12 : 0), hoehe: 0.25, rand: null, vorkommen: zu ? null : vk[q + ',' + k] }); }
      if (spielGrund) { spielGrund.children.forEach((o) => o.geometry && o.geometry.dispose()); spielGrund.removeFromParent(); }
      spielBoden.male(liste.map((l) => ({ q: l.q, r: l.r, schatten: l.schatten, vorkommen: l.vorkommen })), { steckbrief, zone, saat: 4711 }, false);
      spielGrund = new T.Group(); spielGrund.add(spielBoden.kacheln(liste), spielBoden.umgebung(-0.3), ...Kachelboden.brocken(T, liste.filter((l) => l.vorkommen), 4711)); spiel.add(spielGrund);
      const setze = (g, q, k) => { const [x, y] = punkt(q, k); g.position.set(x, BODEN, y); spielTeile.add(g); };
      const zeige = (teile, stufe, q, k) => setze(Formen.gebaeude(T, teile, stufe, z.materialien), q, k);
      zeige(z.teile, z.stufe, 0, 0);
      if (sp.umgebung === 'stufen') { const n = sp.stufen, plan = n > 6 ? [1, 4, 8, 12, 16, n] : [1, 2, 3, 4, 5, 6].filter((s) => s <= n); plan.forEach((s, i) => zeige(z.teile, s, ...[[-2, 0], [-2, 2], [0, 2], [2, 0], [2, -2], [0, -2]][i])); }
      if (sp.umgebung === 'nachbarn') sp.andere.slice(0, 12).forEach((e, i) => zeige(e.teile, e.stufe, ...[[1, 0], [-1, 1], [0, -1], [1, -1], [-1, 0], [0, 1], [2, -1], [-2, 1], [1, 1], [-1, -1], [2, 0], [-2, 0]][i]));
      neu = true;
    }

    // ---------- Kamera ----------
    function setzeKamera(b, breite, hoehe, versatz) {
      const v = breite / hoehe, d = 50, hh = b.halb;
      kamera.left = -hh * v; kamera.right = hh * v; kamera.top = hh; kamera.bottom = -hh; kamera.zoom = b.zoom;
      const y = b.y + (versatz || 0);
      kamera.position.set(b.x + d * Math.cos(b.neigung) * Math.sin(b.winkel), y + d * Math.sin(b.neigung), b.z + d * Math.cos(b.neigung) * Math.cos(b.winkel));
      kamera.up.set(b.neigung > 1.5 ? -Math.sin(b.winkel) : 0, b.neigung > 1.5 ? 0 : 1, b.neigung > 1.5 ? -Math.cos(b.winkel) : 0);
      kamera.lookAt(b.x, y, b.z); kamera.updateProjectionMatrix(); kamera.updateMatrixWorld();
    }
    const aktiv = () => blick[z.modus], breit = () => feld.clientWidth || 1, hoch = () => feld.clientHeight || 1;
    const proEinheit = () => hoch() * aktiv().zoom / (2 * aktiv().halb);   // Pixel je Welteinheit

    function malen() {
      const b = breit(), h = hoch();
      r.setViewport(0, 0, b, h); r.setScissorTest(false); setzeKamera(aktiv(), b, h);
      if (z.modus === 'bauen') { const g = 6 / proEinheit(); griffe.children.forEach((m) => m.scale.setScalar(g)); }
      r.setClearColor(z.modus === 'bauen' ? 0x131a33 : 0x0b1020); r.clear(); r.render(z.modus === 'bauen' ? bau : spiel, kamera);
      if (z.modus === 'bauen' && z.lupe && b > 470) {   // kleines Bild in Spielgröße, gleiche Pixel je Kachel wie im Spiel
        const lb = 150, lh = 150, an = [hilfe, geister, rahmen, griffe], x = 12, y = 12;
        an.forEach((g) => { g.visible = false; });
        r.setScissorTest(true); r.setScissor(x, y, lb, lh); r.setViewport(x, y, lb, lh);
        setzeKamera({ ...blick.spiel, winkel: blick.bauen.winkel, x: 0, y: 0.3, z: 0, zoom: 1, halb: SPIEL_HALB * lh / Math.max(h, 500) }, lb, lh);
        r.setClearColor(0x0b1020); r.clear(); r.render(bau, kamera); r.setScissorTest(false); r.setViewport(0, 0, b, h);
        an.forEach((g) => { g.visible = true; }); setzeKamera(aktiv(), b, h);
      }
    }
    function schleife() {
      requestAnimationFrame(schleife);
      if (z.modus === 'spiel' && spielBoden && spielBoden.schritt()) neu = true;
      if (neu && feld.clientWidth) { neu = false; malen(); }
    }
    new ResizeObserver(() => { r.setSize(breit(), hoch(), false); neu = true; if (!z.ruhig) malen(); }).observe(feld);

    // ---------- Maus ----------
    const el = r.domElement; el.style.touchAction = 'none';
    const zeiger = new Map(); let zug = null, legen = null;
    function richte(e) { const k = el.getBoundingClientRect(); setzeKamera(aktiv(), breit(), hoch()); strahl.setFromCamera(new T.Vector2((e.clientX - k.left) / k.width * 2 - 1, 1 - (e.clientY - k.top) / k.height * 2), kamera); }
    const ueber = (e) => { const k = el.getBoundingClientRect(); return e.clientX >= k.left && e.clientX <= k.right && e.clientY >= k.top && e.clientY <= k.bottom && document.elementFromPoint(e.clientX, e.clientY) === el; };
    const treffer = () => strahl.intersectObjects([...bauTeile.children].filter((m) => m.visible), false)[0];
    const raster = (e) => (e.ctrlKey || e.metaKey ? 1 : 5), auf = (v, s) => Math.round(v / s) * s;
    const gruppeVon = (id) => { const g = z.teile[id] && z.teile[id].gruppe; return g ? Object.keys(z.teile).filter((k) => z.teile[k].gruppe === g && Formen.sichtbar(z.teile[k], z.stufe)) : [id]; };

    el.addEventListener('contextmenu', (e) => e.preventDefault());
    el.addEventListener('pointerdown', (e) => {
      el.focus({ preventScroll: true }); zeiger.set(e.pointerId, [e.clientX, e.clientY]);
      if (legen) return;
      el.setPointerCapture(e.pointerId);
      zug = { art: e.button === 0 ? 'drehen' : 'schieben', x: e.clientX, y: e.clientY, bewegt: false };
      if (z.modus !== 'bauen' || e.button !== 0) return;
      richte(e);
      const g = strahl.intersectObjects(griffe.children, false)[0], t = !g && treffer();
      const vorher = {}; const merke = () => z.auswahl.forEach((id) => { vorher[id] = z.teile[id]; });
      if (g) { merke(); Object.assign(zug, { art: 'griff', griff: g.object.userData.griff, achse: g.object.userData.achse.clone(), vorher }); return; }
      if (!t) return;
      const id = t.object.userData.id; zug.klick = id;
      if (!e.shiftKey && !z.auswahl.has(id)) waehle(gruppeVon(id));
      if (z.darf && z.auswahl.has(id)) {
        merke(); const n = kamera.getWorldDirection(new T.Vector3());
        // Von oben gesehen auf dem Boden schieben, von der Seite an der Wand entlang (dann auch in der Höhe)
        const seitlich = blick.bauen.neigung < 0.2; if (seitlich) { n.y = 0; if (Math.abs(n.x) > Math.abs(n.z)) n.z = 0; else n.x = 0; n.normalize(); } else n.set(0, 1, 0);
        Object.assign(zug, { art: 'teil', ebene: new T.Plane().setFromNormalAndCoplanarPoint(n, t.point), start: t.point.clone(), vorher, seitlich });
      }
    });
    el.addEventListener('pointermove', (e) => {
      const alt = zeiger.get(e.pointerId);
      if (!alt || !zug) { if (!legen && z.modus === 'bauen') { richte(e); const g = strahl.intersectObjects(griffe.children, false)[0]; el.style.cursor = g ? 'grab' : treffer() ? 'move' : 'default'; } return; }
      const dx = e.clientX - alt[0], dy = e.clientY - alt[1], b = aktiv(); zeiger.set(e.pointerId, [e.clientX, e.clientY]);
      if (zeiger.size === 2) { const o = [...zeiger].find(([i]) => i !== e.pointerId)[1]; const d1 = Math.hypot(alt[0] - o[0], alt[1] - o[1]), d2 = Math.hypot(e.clientX - o[0], e.clientY - o[1]); if (d1 > 0) zoomen(d2 / d1); zug.bewegt = true; return; }
      if (!zug.bewegt && Math.hypot(e.clientX - zug.x, e.clientY - zug.y) < 4) return;
      zug.bewegt = true;
      if (zug.art === 'drehen') { b.winkel -= dx * 0.008; b.neigung = klemme(b.neigung + dy * 0.006, z.modus === 'bauen' ? 0 : 0.35, z.modus === 'bauen' ? 1.45 : 1.35); neu = true; rufe.blick(); return; }
      if (zug.art === 'schieben') { schwenken(dx, dy); return; }
      const s = raster(e), geaendert = {};
      if (zug.art === 'griff') {
        const p0 = zug.achse.clone().multiplyScalar(0.5).project(kamera), p1 = zug.achse.clone().multiplyScalar(-0.5).project(kamera), ax = (p0.x - p1.x) * breit() / 2, ay = -(p0.y - p1.y) * hoch() / 2, l2 = ax * ax + ay * ay;
        if (l2 < 4) return;   // Achse zeigt genau zur Kamera
        const weg = ((e.clientX - zug.x) * ax + (e.clientY - zug.y) * ay) / l2 * 100;
        for (const [id, p] of Object.entries(zug.vorher)) {
          if (zug.griff === 'hub') { geaendert[id] = { ...p, y: p.y + auf(weg, s) }; continue; }
          const lang = Math.max(1, auf(p[zug.griff] + weg, s) || s), d = (lang - p[zug.griff]) / 2, a = zug.achse, n = { ...p, [zug.griff]: lang };
          n.x = halb(p.x + a.x * d); n.z = halb(p.z + a.z * d); n.y = halb(p.y + p.h / 2 + a.y * d - n.h / 2); geaendert[id] = n;
        }
      } else if (zug.art === 'teil') {
        richte(e); const o = new T.Vector3();
        let wx = 0, wy = 0, wz = 0;
        if (e.shiftKey) wy = (zug.y - e.clientY) / proEinheit() / Math.max(0.3, Math.cos(b.neigung)) * 100;
        else { if (!strahl.ray.intersectPlane(zug.ebene, o)) return; o.sub(zug.start).multiplyScalar(100); wx = o.x; wy = zug.seitlich ? o.y : 0; wz = o.z; }
        for (const [id, p] of Object.entries(zug.vorher)) geaendert[id] = { ...p, x: p.x + auf(wx, s), y: p.y + auf(wy, s), z: p.z + auf(wz, s) };
      }
      for (const id in geaendert) { if (z.teile[id]) geaendert[id] = Daten.teil(geaendert[id]); else delete geaendert[id]; }
      rufe.aenderung(geaendert, 'zug');
    });
    const ende = (e) => {
      const war = zeiger.delete(e.pointerId); if (!war || legen) return;
      const g = zug; if (zeiger.size) return; zug = null; if (!g) return;
      if (!g.bewegt && e.type === 'pointerup' && e.button === 0 && z.modus === 'bauen' && g.art !== 'griff') {
        if (!g.klick) waehle([]);
        else if (e.shiftKey) { const ids = gruppeVon(g.klick), da = ids.every((i) => z.auswahl.has(i)); waehle(da ? [...z.auswahl].filter((i) => !ids.includes(i)) : [...z.auswahl, ...ids]); }
        else waehle(gruppeVon(g.klick));
      }
      if (g.bewegt && (g.art === 'teil' || g.art === 'griff')) rufe.aenderung(null, 'fertig');
    };
    el.addEventListener('pointerup', ende); el.addEventListener('pointercancel', ende);
    el.addEventListener('dblclick', (e) => { if (z.modus !== 'bauen') return; richte(e); const t = treffer(); if (t) waehle([t.object.userData.id]); });
    el.addEventListener('wheel', (e) => { e.preventDefault(); zoomen(Math.exp(-e.deltaY * 0.0015)); }, { passive: false });
    function zoomen(f) { const b = aktiv(); b.zoom = klemme(b.zoom * f, 0.4, 14); neu = true; }
    function schwenken(dx, dy) {
      const b = aktiv(), e = 1 / proEinheit(), s = Math.sin(b.winkel), c = Math.cos(b.winkel), si = Math.sin(b.neigung), co = Math.cos(b.neigung);
      b.x -= (dx * c + dy * s * si) * e; b.z -= (-dx * s + dy * c * si) * e; b.y += dy * co * e;
      const g = z.modus === 'bauen' ? 2 : 9; b.x = klemme(b.x, -g, g); b.z = klemme(b.z, -g, g); b.y = klemme(b.y, -g, g); neu = true;
    }

    // ---------- Neue Teile platzieren: hängen an der Maus, bis man klickt oder loslässt ----------
    function platziere(vorlage, wand) {
      abbrechen(); if (!z.darf || z.modus !== 'bauen') return;
      legen = { vorlage, wand, da: null }; vorlage.forEach((p) => schwebend.add(Formen.mesh(T, p, z.materialien))); schwebend.visible = false; auswahlZeigen(); neu = true;
    }
    function abbrechen() { if (!legen) return false; legen = null; while (schwebend.children.length) Formen.wegraeumen(schwebend.children[0]); auswahlZeigen(); neu = true; return true; }
    function gelegt(o) {   // Vorlage an Ort o { x, y, z, dy } setzen
      const w = o.dy * Formen.RAD, c = Math.cos(w), s = Math.sin(w);
      return legen.vorlage.map((p) => Daten.teil({ ...p, x: halb(o.x + p.x * c + p.z * s), y: halb(o.y + p.y), z: halb(o.z - p.x * s + p.z * c), dy: p.dy + o.dy }));
    }
    function schweben(e) {
      const da = ueber(e); schwebend.visible = da; legen.da = null; neu = true; if (!da) return;
      richte(e); const t = treffer(), s = raster(e), o = new T.Vector3(); let ort;
      const n = t && t.face.normal.clone().transformDirection(t.object.matrixWorld);
      if (t && legen.wand && Math.abs(n.y) < 0.6) {
        const dy = Math.round(Math.atan2(n.x, n.z) / Formen.RAD), l = Math.hypot(n.x, n.z), qx = n.z / l, qz = -n.x / l;   // entlang der Wand einrasten
        const p = t.point.clone().multiplyScalar(100), u = p.x * qx + p.z * qz, d = auf(u, s) - u; ort = { x: p.x + qx * d, y: Math.max(0, auf(p.y - 8, s)), z: p.z + qz * d, dy };
      } else {
        const p = t ? t.point : strahl.ray.intersectPlane(new T.Plane(new T.Vector3(0, 1, 0), 0), o); if (!p) return;
        const x = auf(p.x * 100, s), y = auf(p.z * 100, s);
        const ab = new T.Raycaster(new T.Vector3(x / 100, 20, y / 100), new T.Vector3(0, -1, 0)), u = ab.intersectObjects(bauTeile.children, false)[0];
        ort = { x: klemme(x, -100, 100), y: u ? halb(u.point.y * 100) : 0, z: klemme(y, -100, 100), dy: 0 };
      }
      legen.da = gelegt(ort); schwebend.children.forEach((m, i) => Formen.stelle(m, legen.da[i]));
    }
    window.addEventListener('pointermove', (e) => { if (legen) schweben(e); });
    window.addEventListener('pointerup', (e) => { if (!legen || e.button !== 0) return; if (!ueber(e)) return; schweben(e); const t = legen.da; if (!t) return; const mehr = e.shiftKey && legen; abbrechen(); rufe.platziert(t); if (mehr) platziere(mehr.vorlage, mehr.wand); });
    function mittig(vorlage) { legen = { vorlage }; const t = gelegt({ x: 0, y: 0, z: 0, dy: 0 }); legen = null; rufe.platziert(t); }

    function waehle(ids, still) { z.auswahl = new Set(ids.filter((id) => z.teile[id])); auswahlZeigen(); neu = true; if (!still) rufe.auswahl([...z.auswahl]); }

    // ---------- Kleine Bilder für die Übersicht ----------
    let foto = null;
    function bildVon(teile, stufe, ziel) {
      if (!foto) { foto = { r: new T.WebGLRenderer({ antialias: true, alpha: true, preserveDrawingBuffer: true }), s: new T.Scene(), k: new T.OrthographicCamera(-1, 1, 1, -1, 0.1, 100) }; licht(foto.s, 2); foto.r.shadowMap.enabled = true; foto.r.setSize(480, 320, false); const b = kachel.clone(); foto.s.add(b); }
      const g = Formen.gebaeude(T, teile, stufe, z.materialien); foto.s.add(g);
      const kiste = new T.Box3().setFromObject(g), h = Math.max(0.5, Number.isFinite(kiste.max.y) ? kiste.max.y : 0), k = foto.k, m = 0.62 + h * 0.42;
      k.left = -m * 1.5; k.right = m * 1.5; k.top = m; k.bottom = -m; k.position.set(20, 16.4 + h / 2, 20); k.lookAt(0, h / 2 - 0.05, 0); k.updateProjectionMatrix();
      foto.r.render(foto.s, k); ziel.width = 480; ziel.height = 320; ziel.getContext('2d').drawImage(foto.r.domElement, 0, 0); Formen.wegraeumen(g);
    }

    // Symbol für den Werkzeugkasten: nur das Bauteil, formatfüllend
    let sym = null;
    function symbol(teile, ziel) {
      if (!sym) { sym = { r: new T.WebGLRenderer({ antialias: true, alpha: true, preserveDrawingBuffer: true }), s: new T.Scene(), k: new T.OrthographicCamera(-1, 1, 1, -1, 0.1, 100), m: new Map(Daten.MATERIALIEN.map((m) => [m.id, m])) }; licht(sym.s, 2); sym.r.setSize(104, 88, false); }
      const g = new T.Group(); teile.forEach((p) => g.add(Formen.mesh(T, p, z.materialien.size ? z.materialien : sym.m))); sym.s.add(g);
      const u = new T.Box3().setFromObject(g).getBoundingSphere(new T.Sphere()), k = sym.k, m = u.radius * 1.02, c = u.center;
      k.left = -m * 1.18; k.right = m * 1.18; k.top = m; k.bottom = -m; k.position.set(c.x + 12, c.y + 9, c.z + 18); k.lookAt(c); k.updateProjectionMatrix();
      sym.r.render(sym.s, k); ziel.width = 104; ziel.height = 88; ziel.getContext('2d').drawImage(sym.r.domElement, 0, 0); Formen.wegraeumen(g);
    }

    requestAnimationFrame(schleife);
    return {
      symbol,
      zeige(teile, stufe) { z.teile = teile; z.stufe = stufe; abgleichen(); if (z.modus === 'spiel') spielBauen(); },
      materialien(m) { z.materialien = m; z.stand = (z.stand || 0) + 1; abgleichen(); if (z.modus === 'spiel') spielBauen(); },
      modus(m) { abbrechen(); z.modus = m; abgleichen(); if (m === 'spiel') spielBauen(); neu = true; },
      vorschau(neuSp) { Object.assign(sp, neuSp); if (z.modus === 'spiel') spielBauen(); },
      geister(an) { z.geister = an; abgleichen(); }, darf(an) { z.darf = an; auswahlZeigen(); },
      blick(winkel, neigung) { Object.assign(aktiv(), { winkel, neigung }); neu = true; },
      nah(an) { Object.assign(blick.spiel, { zoom: an ? 6 : 1, x: 0, y: an ? 0.5 : 0, z: 0 }); neu = true; },
      mitte() { Object.assign(blick.bauen, { zoom: 1, x: 0, y: 0.45, z: 0 }); neu = true; },
      waehle, platziere, mittig, abbrechen, bildVon, auswahl: () => [...z.auswahl], blickwinkel: () => blick.bauen.winkel,
      // Bildschirmorte der Anfasser, für Tests
      griffe() { setzeKamera(aktiv(), breit(), hoch()); const k = el.getBoundingClientRect(); return griffe.children.map((m) => { const v = m.position.clone().project(kamera); return [k.left + (v.x + 1) / 2 * k.width, k.top + (1 - v.y) / 2 * k.height, m.userData.griff]; }); }
    };
  }
  window.Editor = { erstelle };
})();
