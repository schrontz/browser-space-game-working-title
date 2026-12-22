// Isometrische Kartenansicht (Prototyp mit Platzhalter-Klötzchen).
// Zwei Arten: die Siedlung (Kachelfeld mit Gebäuden) und der Kontinent (Felder mit Gelände, siehe zeichneFelder).
// Zeichnet das Kachelfeld in 3D mit three.js. Bedienung:
//   linke Maustaste ziehen = drehen (links/rechts) und neigen (hoch/runter)
//   rechte Maustaste ziehen = verschieben, Mausrad = zoomen, Klick = Kachel wählen
//   Touch: ein Finger drehen, zwei Finger zoomen und verschieben
// Die Datei ist ein normales Skript (kein Modul), damit index.html auch per Doppelklick läuft.
// three.js wird erst beim Start aus dem Netz nachgeladen.
(function () {
  'use strict';

  const THREE_URL = 'https://cdn.jsdelivr.net/npm/three@0.188.0/build/three.module.js';

  const WURZEL3 = Math.sqrt(3);
  const GROESSE = 1;          // Kachel-Radius in Welt-Einheiten
  const KACHEL_HOEHE = 0.25;
  const NEIGUNG_START = Math.atan(1 / Math.SQRT2); // ≈ 35,3° = klassische Isometrie
  const NEIGUNG_MIN = 0.35, NEIGUNG_MAX = 1.35;
  const ZOOM_MIN = 0.5, ZOOM_MAX = 4;
  const KLICK_TOLERANZ = 5;   // Pixel: weniger Bewegung gilt als Klick, nicht als Ziehen

  const FARBE = {
    frei: 0x1a2240, freiHover: 0x2b3866, gesperrt: 0x0f1428, gewaehlt: 0x4fc1c6, rand: 0x2a355c,
    strom: 0x3b3820, pfad: 0x2c6b5a, mast: 0xd97706, mastAus: 0x6b6b75, leitung: 0xf59e0b
  };
  // Wege: Weg, Straße, Magnetbahn
  const WEG_FARBE = [null, 0x7a6545, 0x5c6068, 0x4a5a8a];

  // Kachel (q, r) → Mittelpunkt in der Welt. Gleiche Anordnung wie die bisherige Draufsicht.
  const weltPunkt = (q, r) => [GROESSE * WURZEL3 * (q + r / 2), GROESSE * 1.5 * r];
  const abstand = (q, r) => (Math.abs(q) + Math.abs(r) + Math.abs(q + r)) / 2;

  function erstelle(container, beiWahl) {
    let THREE = null;
    let daten = null;            // { ringe, gebaeude, gewaehlt, aussehen }
    const ansicht = { winkel: Math.PI / 4, neigung: NEIGUNG_START, zoom: 1, mitteX: 0, mitteZ: 0 };
    let szene, kamera, renderer, gruppe, raycaster, schildEbene;
    let hover = null;            // "q,r" der Kachel unter der Maus
    let kartenRadius = 5;
    let schilder = [];           // [{ el, pos: Vector3 }]
    let kacheln = {};            // "q,r" → Mesh der Kachel (für die Hover-Farbe)
    let neuZeichnen = true;

    import(THREE_URL).then((modul) => {
      THREE = modul;
      aufbauen();
      if (daten) zeichne(daten);
    }).catch((e) => {
      container.textContent = 'Die 3D-Karte konnte nicht geladen werden: ' + (e.message || e);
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
      szene.add(new THREE.HemisphereLight(0xc8d4ff, 0x1a1f33, 1.6));
      const sonne = new THREE.DirectionalLight(0xffffff, 2.2);
      sonne.position.set(6, 12, 4);
      szene.add(sonne);

      kamera = new THREE.OrthographicCamera(-1, 1, 1, -1, 0.1, 200);
      raycaster = new THREE.Raycaster();
      gruppe = new THREE.Group();
      szene.add(gruppe);

      new ResizeObserver(() => { groesseAnpassen(); }).observe(container);
      steuerungEinrichten();
      groesseAnpassen();
      requestAnimationFrame(schleife);
    }

    // ---------- Kamera ----------
    function groesseAnpassen() {
      const b = container.clientWidth || 1, h = container.clientHeight || 1;
      renderer.setSize(b, h, false);
      const halb = kartenRadius * 1.15;
      const seitenverh = b / h;
      // Die ganze Karte passt hinein, egal ob das Fenster breit oder hoch ist.
      const halbH = seitenverh >= 1 ? halb : halb / seitenverh;
      kamera.left = -halbH * seitenverh; kamera.right = halbH * seitenverh;
      kamera.top = halbH; kamera.bottom = -halbH;
      kameraSetzen();
    }
    function kameraSetzen() {
      const d = 50, a = ansicht;
      kamera.position.set(
        a.mitteX + d * Math.cos(a.neigung) * Math.sin(a.winkel),
        d * Math.sin(a.neigung),
        a.mitteZ + d * Math.cos(a.neigung) * Math.cos(a.winkel));
      kamera.zoom = a.zoom;
      kamera.lookAt(a.mitteX, 0, a.mitteZ);
      kamera.updateProjectionMatrix();
      neuZeichnen = true;
    }

    // ---------- Szene aus den Spieldaten bauen ----------
    function leeren() {
      gruppe.traverse((o) => {
        if (o.geometry) o.geometry.dispose();
        if (o.material) o.material.dispose();
      });
      gruppe.clear();
      schildEbene.innerHTML = '';
      schilder = [];
      kacheln = {};
    }

    function zeichne(neu) {
      daten = neu;
      if (!THREE) return;
      leeren();
      if (daten.felder) { zeichneFelder(); return; }
      const sichtbar = daten.ringe + 1; // ein Ring mehr, ausgegraut, als Ausblick
      const radiusNeu = GROESSE * WURZEL3 * (sichtbar + 0.6);
      if (radiusNeu !== kartenRadius) { kartenRadius = radiusNeu; groesseAnpassen(); }

      const proKachel = {}, vorkommen = {}, imAuftrag = {};
      daten.gebaeude.forEach((g) => (proKachel[g.q + ',' + g.r] = g));
      // Stromtrassen und Wege
      const nz = daten.netz || {};
      const netzFeld = {};
      (nz.felder || []).forEach((f) => (netzFeld[f.q + ',' + f.r] = f));
      const strom = new Set(nz.strom || []), verbunden = new Set(nz.trassen_verbunden || []);
      const pfad = new Set((daten.pfad || []).map((k) => k.q + ',' + k.r));
      const ohneStrom = new Set(daten.ohneStrom || []);
      const masten = {};
      (daten.vorkommen || []).forEach((v) => (vorkommen[v.q + ',' + v.r] = v.rohstoff));
      (daten.auftraege || []).forEach((a) => (imAuftrag[a.gebaeude_id] = imAuftrag[a.gebaeude_id] || a));
      // Sechseck-Prisma: Spitze zeigt nach +z, passt zur Anordnung in weltPunkt().
      const kachelForm = new THREE.CylinderGeometry(GROESSE * 0.96, GROESSE * 0.96, KACHEL_HOEHE, 6);
      const kachelRand = new THREE.EdgesGeometry(kachelForm);

      for (let q = -sichtbar; q <= sichtbar; q++) {
        for (let r = -sichtbar; r <= sichtbar; r++) {
          const d = abstand(q, r);
          if (d > sichtbar) continue;
          const [x, z] = weltPunkt(q, r);
          const gesperrt = d > daten.ringe;
          const schluessel = q + ',' + r;
          const istGewaehlt = daten.gewaehlt && daten.gewaehlt.q === q && daten.gewaehlt.r === r;

          // Eigene Farbe: Weg, geplante Strecke oder (in der Netz-Ansicht) Strom
          const nf = netzFeld[schluessel];
          let basis;
          if (!gesperrt && nf && nf.weg) basis = WEG_FARBE[nf.weg];
          else if (!gesperrt && daten.netzAnsicht && strom.has(schluessel)) basis = FARBE.strom;
          if (!gesperrt && pfad.has(schluessel)) basis = FARBE.pfad;
          const ud = { q, r, gesperrt, schluessel, istGewaehlt, kachel: true };
          if (basis !== undefined) ud.farbe = basis;
          const kachel = new THREE.Mesh(kachelForm, new THREE.MeshLambertMaterial({
            color: basis !== undefined ? feldFarbe(ud, schluessel) : kachelFarbe(gesperrt, istGewaehlt, schluessel) }));
          const hoehe = gesperrt ? -0.12 : 0;
          kachel.position.set(x, hoehe, z);
          kachel.userData = ud;
          gruppe.add(kachel);
          kacheln[schluessel] = kachel;

          const linie = new THREE.LineSegments(kachelRand, new THREE.LineBasicMaterial({ color: istGewaehlt ? FARBE.gewaehlt : FARBE.rand }));
          linie.position.copy(kachel.position);
          gruppe.add(linie);

          const g = proKachel[schluessel];
          if (g) gebaeudeKlotz(g, imAuftrag[g.id], x, z, ohneStrom.has(g.id));
          if (nf && nf.trasse && !gesperrt) masten[schluessel] = mast(nf, q, r, x, z, !!g, verbunden.has(schluessel));
          if (g && g.typ === 'arche') masten[schluessel] = { spitze: new THREE.Vector3(x, 1.2, z), an: true, arche: true };
          const vk = vorkommen[schluessel];
          if (vk && !gesperrt) vorkommenMarke(vk, x, z);
          const bs = daten.beschriftung && daten.beschriftung[schluessel];
          if (bs && !gesperrt && !g) gehaltMarke(bs, x, z);
        }
      }
      leitungen(masten);
      gruppe.updateMatrixWorld(true); // sofort klickbar, nicht erst nach dem nächsten Bild
      neuZeichnen = true;
    }

    // Strommast einer Trasse. Steht ein Gebäude auf der Kachel, rückt der Mast an den Rand.
    function mast(nf, q, r, x, z, mitGebaeude, an) {
      const h = nf.trasse >= 2 ? 1.3 : 0.9;
      const mx = mitGebaeude ? x + 0.62 : x, mz = mitGebaeude ? z - 0.36 : z;
      const boden = KACHEL_HOEHE / 2;
      const m = new THREE.Mesh(new THREE.CylinderGeometry(0.045, 0.06, h, 6),
        new THREE.MeshLambertMaterial({ color: an ? FARBE.mast : FARBE.mastAus }));
      m.position.set(mx, boden + h / 2, mz);
      m.userData = { q, r, gesperrt: false };
      gruppe.add(m);
      const quer = new THREE.Mesh(new THREE.BoxGeometry(0.34, 0.04, 0.04), m.material);
      quer.position.set(mx, boden + h - 0.06, mz);
      quer.userData = m.userData;
      gruppe.add(quer);
      return { spitze: new THREE.Vector3(mx, boden + h - 0.06, mz), an };
    }
    // Leitungen zwischen benachbarten Masten (und zur Arche)
    function leitungen(masten) {
      const punkte = [], aus = [];
      Object.entries(masten).forEach(([k, m]) => {
        const [q, r] = k.split(',').map(Number);
        [[1, 0], [0, 1], [-1, 1], [-1, 0], [0, -1], [1, -1]].forEach(([dq, dr]) => {
          const k2 = (q + dq) + ',' + (r + dr), m2 = masten[k2];
          if (!m2 || k2 < k) return; // jedes Paar nur einmal
          (m.an && m2.an ? punkte : aus).push(m.spitze, m2.spitze);
        });
      });
      [[punkte, FARBE.leitung], [aus, FARBE.mastAus]].forEach(([p, farbe]) => {
        if (!p.length) return;
        gruppe.add(new THREE.LineSegments(new THREE.BufferGeometry().setFromPoints(p), new THREE.LineBasicMaterial({ color: farbe })));
      });
    }

    // ---------- Kontinent ----------
    // daten.felder: [{ x, y, farbe, hoehe, symbol, nebel, erreichbar }], daten.gewaehlt: { q, r }
    function zeichneFelder() {
      // Der Kontinent liegt nicht mittig um die Hauptsiedlung: Ansicht beim ersten Mal auf seine Mitte setzen
      const punkte = daten.felder.map((f) => weltPunkt(f.x, f.y));
      const xs = punkte.map((p) => p[0]), zs = punkte.map((p) => p[1]);
      const mx = (Math.min(...xs) + Math.max(...xs)) / 2, mz = (Math.min(...zs) + Math.max(...zs)) / 2;
      const radiusNeu = Math.max(...punkte.map((p) => Math.hypot(p[0] - mx, p[1] - mz))) + GROESSE * 1.5;
      if (!zeichneFelder.mitteGesetzt) { zeichneFelder.mitteGesetzt = true; ansicht.mitteX = mx; ansicht.mitteZ = mz; ansicht.zoom = 1.3; }
      if (Math.abs(radiusNeu - kartenRadius) > 0.01) { kartenRadius = radiusNeu; groesseAnpassen(); }
      const formen = {};
      const form = (h) => (formen[h] = formen[h] || new THREE.CylinderGeometry(GROESSE * 0.96, GROESSE * 0.96, h, 6));
      daten.felder.forEach((f) => {
        const [x, z] = weltPunkt(f.x, f.y);
        const schluessel = f.x + ',' + f.y;
        const istGewaehlt = daten.gewaehlt && daten.gewaehlt.q === f.x && daten.gewaehlt.r === f.y;
        const h = f.hoehe || KACHEL_HOEHE;
        const ud = { q: f.x, r: f.y, gesperrt: false, schluessel, istGewaehlt, farbe: new THREE.Color(f.farbe).getHex() };
        const kachel = new THREE.Mesh(form(h), new THREE.MeshLambertMaterial({ color: feldFarbe(ud, schluessel) }));
        kachel.position.set(x, h / 2 - KACHEL_HOEHE / 2, z);
        kachel.userData = ud;
        gruppe.add(kachel);
        kacheln[schluessel] = kachel;
        const linie = new THREE.LineSegments(new THREE.EdgesGeometry(form(h)), new THREE.LineBasicMaterial({
          color: istGewaehlt ? FARBE.gewaehlt : f.erreichbar ? 0x7f8cc0 : FARBE.rand }));
        linie.position.copy(kachel.position);
        gruppe.add(linie);
        const oben = h - KACHEL_HOEHE / 2;
        if (!f.nebel && f.gelaende === 'Wald') {
          [[-0.35, -0.2], [0.3, -0.25], [0, 0.35]].forEach(([dx, dz]) => deko(new THREE.ConeGeometry(0.18, 0.45, 6), 0x1f4d2b, x + dx, oben + 0.22, z + dz, ud));
        }
        if (!f.nebel && f.gelaende === 'Gebirge') {
          deko(new THREE.ConeGeometry(0.55, 0.8, 5), 0x9a9caa, x, oben + 0.4, z, ud);
        }
        if (f.symbol) {
          const el = document.createElement('div');
          el.className = f.nebel && f.symbol === '?' ? 'k-frage' : 'k-symbol';
          el.textContent = f.symbol;
          schildEbene.appendChild(el);
          schilder.push({ el, pos: new THREE.Vector3(x, oben + 0.05, z), mitte: true });
        }
      });
      gruppe.updateMatrixWorld(true);
      neuZeichnen = true;
    }
    function deko(geometrie, farbe, x, y, z, ud) {
      const m = new THREE.Mesh(geometrie, new THREE.MeshLambertMaterial({ color: farbe }));
      m.position.set(x, y, z);
      m.userData = ud;
      gruppe.add(m);
    }
    function feldFarbe(ud, schluessel) {
      const c = new THREE.Color(ud.farbe);
      if (schluessel === hover) c.offsetHSL(0, 0, 0.08);
      return c.getHex();
    }

    function kachelFarbe(gesperrt, istGewaehlt, schluessel) {
      if (gesperrt) return FARBE.gesperrt;
      if (istGewaehlt) return 0x23425a;
      return schluessel === hover ? FARBE.freiHover : FARBE.frei;
    }

    // Platzhalter: ein Klotz pro Gebäude. Höhe wächst mit der Stufe, Farbe wie in der Draufsicht.
    function gebaeudeKlotz(g, auftrag, x, z, ohneStrom) {
      const [kurz, farbe] = (daten.aussehen && daten.aussehen[g.typ]) || [g.name, '#888888'];
      const istArche = g.typ === 'arche';
      const stufe = Math.max(g.stufe, 0);
      const geplant = g.stufe === 0;        // noch nicht fertig gebaut → halb durchsichtig
      const hoehe = istArche ? 1.6 : 0.5 + stufe * 0.25;
      const breite = istArche ? 1.1 : 0.9;
      const imBau = !!auftrag;             // Neubau oder Ausbau in der Bauliste → gelbes Gerüst
      const form = istArche
        ? new THREE.CylinderGeometry(breite * 0.75, breite * 0.9, hoehe, 6)
        : new THREE.BoxGeometry(breite, hoehe, breite);
      const material = new THREE.MeshLambertMaterial({
        color: new THREE.Color(farbe), transparent: geplant, opacity: geplant ? 0.45 : 1
      });
      const klotz = new THREE.Mesh(form, material);
      const boden = KACHEL_HOEHE / 2;
      klotz.position.set(x, boden + hoehe / 2, z);
      klotz.userData = { q: g.q, r: g.r, gesperrt: false };
      gruppe.add(klotz);
      if (imBau) {
        const geruest = new THREE.LineSegments(new THREE.EdgesGeometry(form), new THREE.LineBasicMaterial({ color: 0xf2b84b }));
        geruest.position.copy(klotz.position);
        gruppe.add(geruest);
      }

      const el = document.createElement('div');
      el.className = 'schild' + (ohneStrom && !geplant ? ' ohne-strom' : '');
      el.innerHTML = '<b></b><small></small>';
      el.firstChild.textContent = kurz;
      el.lastChild.textContent = geplant
        ? (auftrag && auftrag.bau_ende ? 'im Bau' : 'geplant')
        : 'Stufe ' + g.stufe + (auftrag ? ' ↑' : '') + (ohneStrom ? ' · kein Strom' : '');
      schildEbene.appendChild(el);
      schilder.push({ el, pos: new THREE.Vector3(x, boden + hoehe + 0.15, z) });
    }

    // Rohstoffreiches Feld: farbiger Punkt mit Anfangsbuchstabe am Rand der Kachel
    function vorkommenMarke(rohstoff, x, z) {
      const el = document.createElement('div');
      el.className = 'vk-marke';
      // Kürzel: "Ga" (Gas) und "SE" (Seltene Erden), damit sie nicht wie Gestein aussehen
      el.textContent = { Gas: 'Ga', 'Seltene Erden': 'SE' }[rohstoff] || rohstoff[0];
      el.title = rohstoff + '-Vorkommen';
      el.style.background = (daten.rohFarbe && daten.rohFarbe[rohstoff]) || '#888';
      schildEbene.appendChild(el);
      schilder.push({ el, pos: new THREE.Vector3(x, KACHEL_HOEHE / 2, z - GROESSE * 0.55), mitte: true });
    }

    // Rohstoffgehalt einer freien Kachel (z. B. "25 %"), mittig auf der Kachel
    function gehaltMarke(bs, x, z) {
      const el = document.createElement('div');
      el.className = 'gehalt-marke';
      el.textContent = bs.text;
      el.style.background = bs.farbe || '#555';
      schildEbene.appendChild(el);
      schilder.push({ el, pos: new THREE.Vector3(x, KACHEL_HOEHE / 2, z), mitte: true });
    }

    // ---------- Zeichnen ----------
    function schleife() {
      if (neuZeichnen) {
        neuZeichnen = false;
        renderer.render(szene, kamera);
        schilderSetzen();
      }
      requestAnimationFrame(schleife);
    }
    function schilderSetzen() {
      const b = container.clientWidth, h = container.clientHeight;
      const v = new THREE.Vector3();
      const zeigen = ansicht.zoom >= 0.8; // weit herausgezoomt wird es zu eng
      schilder.forEach((s) => {
        v.copy(s.pos).project(kamera);
        s.el.style.display = zeigen ? '' : 'none';
        s.el.style.transform = `translate(${((v.x + 1) / 2) * b}px, ${((1 - v.y) / 2) * h}px) translate(-50%, ${s.mitte ? '-50%' : '-100%'})`;
        // Weiter hinten liegende Schilder unter die vorderen legen
        s.el.style.zIndex = String(Math.round((1 - v.z) * 1000));
      });
    }

    // ---------- Maus und Touch ----------
    function kachelUnter(clientX, clientY) {
      const rect = renderer.domElement.getBoundingClientRect();
      const maus = new THREE.Vector2(((clientX - rect.left) / rect.width) * 2 - 1, -((clientY - rect.top) / rect.height) * 2 + 1);
      raycaster.setFromCamera(maus, kamera);
      const treffer = raycaster.intersectObjects(gruppe.children.filter((o) => o.isMesh), false)[0];
      return treffer ? treffer.object.userData : null;
    }

    function steuerungEinrichten() {
      const el = renderer.domElement;
      el.style.touchAction = 'none';
      const zeiger = new Map(); // pointerId → {x, y}
      let start = null;          // für die Klick-Erkennung
      let gezogen = false;
      let pinchAbstand = 0;

      el.addEventListener('contextmenu', (e) => e.preventDefault());

      el.addEventListener('pointerdown', (e) => {
        el.setPointerCapture(e.pointerId);
        zeiger.set(e.pointerId, { x: e.clientX, y: e.clientY });
        if (zeiger.size === 1) { start = { x: e.clientX, y: e.clientY }; gezogen = false; }
        if (zeiger.size === 2) { pinchAbstand = pinchMass(); gezogen = true; }
      });

      el.addEventListener('pointermove', (e) => {
        const alt = zeiger.get(e.pointerId);
        if (!alt) { hoverSetzen(e); return; }
        const dx = e.clientX - alt.x, dy = e.clientY - alt.y;
        zeiger.set(e.pointerId, { x: e.clientX, y: e.clientY });
        if (start && Math.hypot(e.clientX - start.x, e.clientY - start.y) > KLICK_TOLERANZ) gezogen = true;
        if (!gezogen) return;

        if (zeiger.size === 2) {
          const neu = pinchMass();
          if (pinchAbstand > 0) zoomen(neu / pinchAbstand);
          pinchAbstand = neu;
          verschieben(dx / 2, dy / 2);
        } else if (e.buttons & 2 || e.shiftKey) {
          verschieben(dx, dy);
        } else {
          ansicht.winkel -= dx * 0.008;
          ansicht.neigung = Math.min(NEIGUNG_MAX, Math.max(NEIGUNG_MIN, ansicht.neigung + dy * 0.006));
          kameraSetzen();
        }
      });

      const ende = (e) => {
        const warKlick = zeiger.size === 1 && !gezogen && e.type === 'pointerup' && e.button === 0;
        zeiger.delete(e.pointerId);
        if (zeiger.size < 2) pinchAbstand = 0;
        if (zeiger.size === 0) start = null;
        if (warKlick) {
          const k = kachelUnter(e.clientX, e.clientY);
          if (k && !k.gesperrt) beiWahl({ q: k.q, r: k.r });
        }
      };
      el.addEventListener('pointerup', ende);
      el.addEventListener('pointercancel', ende);
      el.addEventListener('pointerleave', () => hoverWechseln(null));

      el.addEventListener('wheel', (e) => {
        e.preventDefault();
        zoomen(Math.exp(-e.deltaY * 0.0015));
      }, { passive: false });

      function pinchMass() {
        const [a, b] = [...zeiger.values()];
        return Math.hypot(a.x - b.x, a.y - b.y);
      }
    }

    function zoomen(faktor) {
      ansicht.zoom = Math.min(ZOOM_MAX, Math.max(ZOOM_MIN, ansicht.zoom * faktor));
      kameraSetzen();
    }

    // Bildschirm-Pixel → Bewegung auf dem Boden, passend zur aktuellen Drehung
    function verschieben(dx, dy) {
      const proPixel = (kamera.right - kamera.left) / kamera.zoom / container.clientWidth;
      const s = Math.sin(ansicht.winkel), c = Math.cos(ansicht.winkel);
      const tiefe = 1 / Math.max(Math.sin(ansicht.neigung), 0.3);
      ansicht.mitteX -= (dx * c + dy * s * tiefe) * proPixel;
      ansicht.mitteZ -= (-dx * s + dy * c * tiefe) * proPixel;
      const grenze = kartenRadius * 1.6;
      ansicht.mitteX = Math.min(grenze, Math.max(-grenze, ansicht.mitteX));
      ansicht.mitteZ = Math.min(grenze, Math.max(-grenze, ansicht.mitteZ));
      kameraSetzen();
    }

    function hoverSetzen(e) {
      if (!daten) return;
      const k = kachelUnter(e.clientX, e.clientY);
      const neu = k && !k.gesperrt ? k.q + ',' + k.r : null;
      renderer.domElement.style.cursor = neu ? 'pointer' : 'grab';
      hoverWechseln(neu);
    }
    // Nur die Farbe der zwei betroffenen Kacheln ändern, nicht die ganze Szene neu bauen
    function hoverWechseln(neu) {
      if (neu === hover) return;
      const alt = hover;
      hover = neu;
      [alt, neu].forEach((s) => {
        const k = s && kacheln[s];
        if (k) k.material.color.setHex(k.userData.farbe !== undefined ? feldFarbe(k.userData, s)
          : kachelFarbe(k.userData.gesperrt, k.userData.istGewaehlt, s));
      });
      neuZeichnen = true;
    }

    return { zeichne };
  }

  window.IsoKarte = { erstelle };
})();
