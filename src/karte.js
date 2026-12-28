// Isometrische Kartenansicht (Prototyp mit Platzhalter-Klötzchen).
// Zwei Arten: die Siedlung (Kachelfeld mit Gebäuden) und der Kontinent (Felder mit Gelände, siehe zeichneFelder).
// Zeichnet das Kachelfeld in 3D mit three.js. Bedienung:
//   linke Maustaste ziehen = drehen (links/rechts) und neigen (hoch/runter)
//   rechte Maustaste ziehen = verschieben, Mausrad = zoomen, Klick = Kachel wählen
//   Touch: ein Finger drehen, zwei Finger zoomen und verschieben
//   Handy-Ansicht (window.HANDY): ein Finger verschieben, zwei Finger zoomen, verschieben und drehen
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
  const HANDY = !!window.HANDY; // siehe src/handy-weiche.js; ohne sie gilt überall das Bisherige
  const ZOOM_MIN = HANDY ? 0.8 : 0.5, ZOOM_MAX = HANDY ? 6 : 4;
  const DREH_AB = 0.2;        // Handy: erst ab gut zehn Grad drehen, sonst dreht sich die Karte bei jedem Zoomen mit
  const KLICK_TOLERANZ = HANDY ? 10 : 5;   // Pixel: weniger Bewegung gilt als Klick, nicht als Ziehen

  // Zustand einer Kachel als leuchtender Rand über der Bodentextur: Rot, Grün, Blau (0 bis 1), Stärke
  const RAND = {
    gewaehlt: [0.36, 0.93, 0.96, 1], strom: [0.98, 0.76, 0.22, 0.62], pfad: [0.3, 0.98, 0.66, 1], erreichbar: [0.62, 0.72, 1, 0.55]
  };
  // Bis der Planet geladen ist
  const BODEN_START = { steckbrief: { material: 'Gestein', einstrahlung: 1, druck: 1, luft: 'atembar', wasser: 70, waerme: 1, treibhaus: 33 }, zone: 'gemäßigt', saat: 0, unbekannt: [] };

  // Kachel (q, r) → Mittelpunkt in der Welt. Gleiche Anordnung wie die bisherige Draufsicht.
  const weltPunkt = (q, r) => [GROESSE * WURZEL3 * (q + r / 2), GROESSE * 1.5 * r];
  const abstand = (q, r) => (Math.abs(q) + Math.abs(r) + Math.abs(q + r)) / 2;

  function erstelle(container, beiWahl) {
    let THREE = null;
    let daten = null;            // { ringe, gebaeude, gewaehlt, aussehen }
    const ansicht = HANDY ? { winkel: 0.52, neigung: 0.95, zoom: 2.5, mitteX: 0, mitteZ: 0 } : { winkel: Math.PI / 4, neigung: NEIGUNG_START, zoom: 1, mitteX: 0, mitteZ: 0 };
    let szene, kamera, renderer, gruppe, raycaster, schildEbene;
    let hover = null;            // "q,r" der Kachel unter der Maus
    let kartenRadius = 5;
    let schilder = [];           // [{ el, pos: Vector3 }]
    let kachelOrt = {};          // "q,r" → [x, z] der Kachel (für das Aufhellen unter der Maus)
    let kachelboden = null;      // Bodentextur und Kacheln, siehe src/kachelboden.js (erst da, wenn sie gebraucht wird)
    let einfach = null;          // Grafikstufe des letzten Bildes: true = schlichte Farben (src/einfach.js), false = Texturen
    let einfachBoden = null;     // Kacheln der einfachen Stufe
    let boden = BODEN_START;     // { steckbrief, zone, saat, unbekannt: ["q,r", …] }, siehe setzeBoden
    let neuZeichnen = true;
    let uebersetzt = false;      // erst zeichnen, wenn die Grafikprogramme fertig sind, sonst steht das Spiel so lange still
    let alteMaterialien = [];    // siehe leeren()
    const horcher = { klick: [], bild: [] };   // siehe horche()

    import(THREE_URL).then((modul) => {
      THREE = modul;
      aufbauen();
      if (daten) zeichne(daten);
    }).catch((e) => {
      container.textContent = 'Die 3D-Karte konnte nicht geladen werden: ' + (e.message || e);
    });

    function aufbauen() {
      renderer = new THREE.WebGLRenderer({ antialias: true });
      renderer.setPixelRatio(Math.min(window.devicePixelRatio || 1, HANDY ? 2 : 1.5));
      renderer.setClearColor(0x0b1020);
      container.appendChild(renderer.domElement);
      schildEbene = document.createElement('div');
      schildEbene.className = 'karte-schilder';
      container.appendChild(schildEbene);

      szene = new THREE.Scene();
      szene.add(new THREE.HemisphereLight(0xc8d4ff, 0x1a1f33, 1.6));
      const sonne = new THREE.DirectionalLight(0xffffff, 2.2);
      sonne.position.set(...window.Oberflaeche.LICHT); // dieselbe Richtung wie in der Bodentextur
      szene.add(sonne);

      kamera = new THREE.OrthographicCamera(-1, 1, 1, -1, 0.1, 200);
      raycaster = new THREE.Raycaster();
      gruppe = new THREE.Group();
      szene.add(gruppe);

      // Nach einem Absturz des Grafiktreibers ist die Bodentextur leer: neu malen
      renderer.domElement.addEventListener('webglcontextrestored', () => { renderer.setClearColor(0x0b1020); if (kachelboden) kachelboden.nochmal(); if (daten) zeichne(daten); });
      new ResizeObserver(() => { groesseAnpassen(); }).observe(container);
      steuerungEinrichten();
      groesseAnpassen();
      requestAnimationFrame(schleife);
    }
    function uebersetzen() {
      if (uebersetzt === false) { uebersetzt = null; renderer.compileAsync(szene, kamera).then(() => { uebersetzt = true; neuZeichnen = true; }); }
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
    // Materialien erst nach dem nächsten Bild freigeben: Dann nutzt die neue Szene die übersetzten Programme weiter,
    // statt sie bei jedem Neuzeichnen noch einmal übersetzen zu lassen.
    function leeren() {
      gruppe.traverse((o) => {
        if (o.geometry) o.geometry.dispose();
        if (o.material && !(kachelboden && kachelboden.material.includes(o.material))) alteMaterialien.push(o.material);
        if (o.isInstancedMesh) o.dispose();
      });
      gruppe.clear();
      schildEbene.innerHTML = '';
      schilder = [];
      kachelOrt = {};
    }

    function zeichne(neu) {
      daten = neu;
      if (!THREE) return;
      leeren();
      // Andere Grafikstufe: Das alte Bild bleibt stehen, bis die Grafikprogramme der neuen übersetzt sind
      if (einfach !== window.Einfach.an) { einfach = window.Einfach.an; einfachBoden = null; uebersetzt = false; schildEbene.style.visibility = 'hidden'; }
      if (daten.felder) { zeichneFelder(); return; }
      if (daten.umgebung) boden = { ...BODEN_START, ...daten.umgebung };   // Vorschau-Seite: Planet und Zone direkt vorgegeben
      const sichtbar = daten.ringe + 1; // ein Ring mehr, ausgegraut, als Ausblick
      const radiusNeu = GROESSE * WURZEL3 * (sichtbar + 0.6);
      if (radiusNeu !== kartenRadius) { kartenRadius = radiusNeu; groesseAnpassen(); }

      const proKachel = {}, vorkommen = {}, imAuftrag = {};
      daten.gebaeude.forEach((g) => (proKachel[g.q + ',' + g.r] = g));
      // Stromtrassen und Wege (gezeichnet werden sie in src/netzbau.js)
      const nz = daten.netz || {};
      const netzFeld = {};
      (nz.felder || []).forEach((f) => (netzFeld[f.q + ',' + f.r] = f));
      const strom = new Set(nz.strom || []), trasseAn = new Set(nz.trassen_verbunden || []), wegAn = new Set(nz.wege_verbunden || []);
      const pfad = new Set((daten.pfad || []).map((k) => k.q + ',' + k.r));
      const ohneStrom = new Set(daten.ohneStrom || []);
      const netzFelder = [], knoten = [];
      (daten.vorkommen || []).forEach((v) => (vorkommen[v.q + ',' + v.r] = v.rohstoff));
      (daten.auftraege || []).forEach((a) => (imAuftrag[a.gebaeude_id] = imAuftrag[a.gebaeude_id] || a));
      const unbekannt = new Set(boden.unbekannt || []), liste = [];

      for (let q = -sichtbar; q <= sichtbar; q++) {
        for (let r = -sichtbar; r <= sichtbar; r++) {
          const d = abstand(q, r);
          if (d > sichtbar) continue;
          const [x, z] = weltPunkt(q, r);
          const gesperrt = d > daten.ringe;
          const schluessel = q + ',' + r;
          const istGewaehlt = daten.gewaehlt && daten.gewaehlt.q === q && daten.gewaehlt.r === r;

          // Rand: gewählt, geplante Strecke oder (in der Netz-Ansicht) Strom
          const nf = netzFeld[schluessel];
          let zustand = null;
          if (!gesperrt && daten.netzAnsicht && strom.has(schluessel)) zustand = 'strom';
          if (!gesperrt && pfad.has(schluessel)) zustand = 'pfad';
          if (istGewaehlt) zustand = 'gewaehlt';
          const dunkel = gesperrt || unbekannt.has(schluessel);
          liste.push({ q, r, x, z, gesperrt, zustand, weg: nf && !gesperrt ? nf.weg : 0, wegAn: wegAn.has(schluessel), oben: KACHEL_HOEHE / 2 - (gesperrt ? 0.12 : 0), hoehe: KACHEL_HOEHE, schatten: dunkel, vorkommen: dunkel ? null : vorkommen[schluessel] });
          kachelOrt[schluessel] = [x, z];

          const g = proKachel[schluessel];
          if (g) gebaeudeKlotz(g, imAuftrag[g.id], x, z, ohneStrom.has(g.id));
          if (nf && !gesperrt) netzFelder.push({ q, r, x, z, weg: nf.weg, trasse: nf.trasse, gebaeude: !!g, wegAn: wegAn.has(schluessel), trasseAn: trasseAn.has(schluessel) });
          // Hier enden Leitungen auch ohne Mast
          if (g && g.typ === 'arche') knoten.push({ q, r, x, y: 1.2, z, an: true });
          if (g && g.typ === 'umspannwerk' && g.stufe >= 1) knoten.push({ q, r, x, y: KACHEL_HOEHE / 2 + 0.4 + g.stufe * 0.25, z, an: strom.has(schluessel) });
          const vk = vorkommen[schluessel];
          if (vk && !gesperrt) vorkommenMarke(vk, x, KACHEL_HOEHE / 2, z);
          const bs = daten.beschriftung && daten.beschriftung[schluessel];
          if (bs && !gesperrt && !g) gehaltMarke(bs, x, z);
        }
      }
      bodenZeichnen(liste, false, -0.3);
      if (netzFelder.length) netzZeichnen(netzFelder, knoten, new Set(Object.keys(proKachel)));
      gruppe.updateMatrixWorld(true); // sofort klickbar, nicht erst nach dem nächsten Bild
      uebersetzen();
      neuZeichnen = true;
    }

    // Einfache Stufe: schlichte Kacheln. Sonst Textur (nur wenn sich etwas geändert hat), Kacheln und Umgebung
    function bodenZeichnen(liste, kontinent, tiefe) {
      if (einfach) {
        einfachBoden = window.Einfach.boden(THREE, liste, kontinent);
        gruppe.add(...einfachBoden.objekte);
        hoverZeigen();
        return;
      }
      if (!kachelboden) kachelboden = window.Kachelboden.erstelle(THREE, renderer);
      liste.forEach((k) => { k.rand = k.zustand && RAND[k.zustand]; });
      kachelboden.male(liste.map((k) => ({ q: k.q, r: k.r, gelaende: k.gelaende, schatten: k.schatten, vorkommen: k.vorkommen })),
        { steckbrief: boden.steckbrief, zone: boden.zone, saat: boden.saat }, kontinent);
      gruppe.add(kachelboden.kacheln(liste), kachelboden.umgebung(tiefe), ...window.Kachelboden.brocken(THREE, liste.filter((k) => k.vorkommen), boden.saat));
      hoverZeigen();
    }
    // Aussehen des Bodens: Planet, Klimazone, Zufallszahl und Kacheln, die noch im Schatten liegen
    function setzeBoden(neu) {
      if (JSON.stringify(neu) === JSON.stringify(boden)) return;
      boden = neu;
      if (daten) zeichne(daten);
    }

    // Eigene Untergruppe: Klicks gehen hindurch auf die Kachel. Nur Masten bekommen eine unsichtbare Klickfläche,
    // weil sie vor anderen Kacheln aufragen.
    function netzZeichnen(felder, knoten, besetzt) {
      const netz = new THREE.Group();
      const bauweise = window.NetzBau.bauweise(daten.umgebung || window.NetzBau.umgebung());
      bauweise.deutlich = !!daten.netzAnsicht; // beim Verlegen leuchten die Trassen, sonst sind sie zurückhaltend
      const masten = einfach ? window.Einfach.netz(THREE, netz, felder, knoten, KACHEL_HOEHE / 2, !!daten.netzAnsicht) : window.NetzBau.baue(THREE, netz, felder, knoten, besetzt, bauweise);
      masten.forEach((m) => {
        const flaeche = new THREE.Mesh(new THREE.CylinderGeometry(0.09, 0.09, m.hoehe, 6));
        flaeche.position.set(m.x, KACHEL_HOEHE / 2 + m.hoehe / 2, m.z);
        flaeche.visible = false;
        flaeche.userData = { q: m.q, r: m.r, gesperrt: false, schluessel: m.q + ',' + m.r };
        gruppe.add(flaeche);
      });
      gruppe.add(netz);
    }

    // ---------- Kontinent ----------
    // daten.felder: [{ x, y, gelaende, hoehe, symbol, rest: { id, text }, nebel, erreichbar, vorkommen }], daten.gewaehlt: { q, r }, daten.boden wie setzeBoden
    function zeichneFelder() {
      // Der Kontinent liegt nicht mittig um die Hauptsiedlung: Ansicht beim ersten Mal auf seine Mitte setzen
      const punkte = daten.felder.map((f) => weltPunkt(f.x, f.y));
      const xs = punkte.map((p) => p[0]), zs = punkte.map((p) => p[1]);
      const mx = (Math.min(...xs) + Math.max(...xs)) / 2, mz = (Math.min(...zs) + Math.max(...zs)) / 2;
      const radiusNeu = Math.max(...punkte.map((p) => Math.hypot(p[0] - mx, p[1] - mz))) + GROESSE * 1.5;
      if (!zeichneFelder.mitteGesetzt) { zeichneFelder.mitteGesetzt = true; ansicht.mitteX = mx; ansicht.mitteZ = mz; ansicht.zoom = HANDY ? 1.9 : 1.3; }
      if (Math.abs(radiusNeu - kartenRadius) > 0.01) { kartenRadius = radiusNeu; groesseAnpassen(); }
      if (daten.boden) boden = daten.boden;
      const liste = daten.felder.map((f) => {
        const [x, z] = weltPunkt(f.x, f.y);
        const istGewaehlt = daten.gewaehlt && daten.gewaehlt.q === f.x && daten.gewaehlt.r === f.y;
        const hoehe = f.hoehe || KACHEL_HOEHE;
        kachelOrt[f.x + ',' + f.y] = [x, z];
        return { q: f.x, r: f.y, x, z, gesperrt: false, gelaende: f.nebel ? null : f.gelaende, schatten: !!f.nebel, vorkommen: f.nebel ? null : f.vorkommen, frei: !!(f.symbol || f.vorkommen),
          zustand: istGewaehlt ? 'gewaehlt' : f.erreichbar ? 'erreichbar' : null, oben: hoehe - KACHEL_HOEHE / 2, hoehe: hoehe + 0.2 };
      });
      bodenZeichnen(liste, true, -0.16);
      if (!einfach) window.Kachelboden.bewuchs(THREE, liste.filter((k) => !k.schatten), boden).forEach((m) => gruppe.add(m));
      daten.felder.forEach((f, i) => {
        const { x, z, oben } = liste[i];
        if (f.vorkommen && !f.nebel) vorkommenMarke(f.vorkommen, x, oben, z);
        if (f.symbol) {
          const el = document.createElement('div');
          el.className = f.nebel && f.symbol === '?' ? 'k-frage' : 'k-symbol';
          el.textContent = f.symbol;
          if (f.rest) { const r = document.createElement('small'); r.dataset.feldrest = f.rest.id; r.textContent = f.rest.text; el.append(r); }
          schildEbene.appendChild(el);
          schilder.push({ el, pos: new THREE.Vector3(x, oben + 0.05, z), mitte: true });
        }
      });
      gruppe.updateMatrixWorld(true);
      uebersetzen();
      neuZeichnen = true;
    }
    // Platzhalter: ein Klotz pro Gebäude. Höhe wächst mit der Stufe, Farbe wie in der Draufsicht.
    function gebaeudeKlotz(g, auftrag, x, z, ohneStrom) {
      const [kurz, farbe] = (daten.aussehen && daten.aussehen[g.typ]) || [g.name, '#888888'];
      const istArche = g.typ === 'arche';
      const stufe = Math.max(g.stufe, 0);
      const geplant = g.stufe === 0;        // noch nicht fertig gebaut → halb durchsichtig
      const hoehe = istArche ? 1.6 : HANDY ? 0.5 + Math.min(stufe, 4) * 0.2 : 0.5 + stufe * 0.25;   // Handy: niedriger, sonst verdecken sie die Kacheln dahinter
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
        : (HANDY ? '' : 'Stufe ') + g.stufe + (auftrag ? ' ↑' : '') + (ohneStrom ? ' · kein Strom' : '');
      schildEbene.appendChild(el);
      schilder.push({ el, pos: new THREE.Vector3(x, boden + hoehe + 0.15, z) });
    }

    // Rohstoffreiches Feld: farbiger Punkt mit Anfangsbuchstabe am Rand der Kachel
    function vorkommenMarke(rohstoff, x, y, z) {
      const el = document.createElement('div');
      el.className = 'vk-marke';
      // Kürzel: "Ga" (Gas) und "SE" (Seltene Erden), damit sie nicht wie Gestein aussehen
      el.textContent = { Gas: 'Ga', 'Seltene Erden': 'SE' }[rohstoff] || rohstoff[0];
      el.title = rohstoff + '-Vorkommen';
      el.style.background = (daten.rohFarbe && daten.rohFarbe[rohstoff]) || '#888';
      schildEbene.appendChild(el);
      schilder.push({ el, pos: new THREE.Vector3(x, y, z - GROESSE * 0.55), mitte: true });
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
      if (!einfach && kachelboden && kachelboden.schritt()) neuZeichnen = true;
      if (neuZeichnen && uebersetzt && container.clientWidth) {
        neuZeichnen = false;
        renderer.render(szene, kamera);
        alteMaterialien.forEach((m) => m.dispose()); alteMaterialien = [];
        schilderSetzen(); schildEbene.style.visibility = '';
        horcher.bild.forEach((f) => f());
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
        if (HANDY) {
          if (!s.b) { s.b = s.el.offsetWidth; s.h = s.el.offsetHeight; }
          s.x = ((v.x + 1) / 2) * b - s.b / 2; s.y = ((1 - v.y) / 2) * h - (s.mitte ? s.h / 2 : s.h); s.vorn = -v.z - (s.mitte ? 10 : 0);
        }
      });
      if (HANDY && zeigen) schilderLichten();
    }
    // Handy: Schilder, die sich überdecken würden, weglassen. Vorn geht vor hinten, Gebäude vor Vorkommen.
    function schilderLichten() {
      const da = [];
      [...schilder].sort((p, q) => q.vorn - p.vorn).forEach((s) => {
        const zu = da.some((d) => s.x < d.x + d.b + 3 && s.x + s.b > d.x - 3 && s.y < d.y + d.h + 2 && s.y + s.h > d.y - 2);
        s.el.style.visibility = zu ? 'hidden' : '';
        if (!zu) da.push(s);
      });
    }

    // ---------- Maus und Touch ----------
    function kachelUnter(clientX, clientY) {
      const rect = renderer.domElement.getBoundingClientRect();
      const maus = new THREE.Vector2(((clientX - rect.left) / rect.width) * 2 - 1, -((clientY - rect.top) / rect.height) * 2 + 1);
      raycaster.setFromCamera(maus, kamera);
      const treffer = raycaster.intersectObjects(gruppe.children.filter((o) => o.isMesh && !o.userData.umgebung && !o.userData.deko), false)[0];
      if (!treffer) return null;
      const ud = treffer.object.userData;
      return ud.kacheln ? ud.kacheln[treffer.instanceId] : ud;
    }

    function steuerungEinrichten() {
      const el = renderer.domElement;
      el.style.touchAction = 'none';
      const zeiger = new Map(); // pointerId → {x, y}
      let start = null;          // für die Klick-Erkennung
      let gezogen = false;
      let pinchAbstand = 0;
      let fingerWinkel = 0, gedreht = 0;   // nur Handy-Ansicht

      el.addEventListener('contextmenu', (e) => e.preventDefault());

      el.addEventListener('pointerdown', (e) => {
        el.setPointerCapture(e.pointerId);
        zeiger.set(e.pointerId, { x: e.clientX, y: e.clientY });
        if (zeiger.size === 1) { start = { x: e.clientX, y: e.clientY }; gezogen = false; }
        if (zeiger.size === 2) { pinchAbstand = pinchMass(); fingerWinkel = pinchWinkel(); gedreht = 0; gezogen = true; }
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
          if (HANDY && pinchAbstand > 0) zweiFinger(neu / pinchAbstand);
          else if (pinchAbstand > 0) zoomen(neu / pinchAbstand);
          pinchAbstand = neu;
          verschieben(dx / 2, dy / 2);
        } else if (HANDY || e.buttons & 2 || e.shiftKey) {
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
          const kachel = k && !k.gesperrt ? { q: k.q, r: k.r } : null;
          horcher.klick.forEach((f) => f(kachel));
          if (kachel) beiWahl(kachel);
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
      function pinchWinkel() { const [a, b] = [...zeiger.values()]; return Math.atan2(b.y - a.y, b.x - a.x); }
      // Zoomen um den Punkt zwischen den Fingern, drehen mit den Fingern
      function zweiFinger(faktor) {
        const [a, b] = [...zeiger.values()], rand = el.getBoundingClientRect(), vorher = ansicht.zoom;
        zoomen(faktor);
        const f = 1 - ansicht.zoom / vorher;
        verschieben(((a.x + b.x) / 2 - rand.left - rand.width / 2) * f, ((a.y + b.y) / 2 - rand.top - rand.height / 2) * f);
        const d = pinchWinkel() - fingerWinkel, dreh = Math.atan2(Math.sin(d), Math.cos(d));
        fingerWinkel += dreh; gedreht += dreh;
        if (Math.abs(gedreht) > DREH_AB) { ansicht.winkel += dreh; kameraSetzen(); }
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
    // Nur die Kachel unter der Maus aufhellen, nicht die ganze Szene neu bauen
    function hoverWechseln(neu) {
      if (neu === hover) return;
      hover = neu;
      hoverZeigen();
      neuZeichnen = true;
    }
    function hoverZeigen() {
      if (einfach) { if (einfachBoden) einfachBoden.hover(hover); }
      else if (kachelboden) kachelboden.hover(...((hover && kachelOrt[hover]) || []));
    }

    // ---------- Für Ebenen über der Karte, z. B. das Ringmenü ----------
    // horche('klick', f): vor jeder Wahl, mit der Kachel oder null (daneben getippt). horche('bild', f): nach jedem neuen Bild.
    const horche = (was, f) => horcher[was].push(f);
    // Mitte einer Kachel in Pixeln innerhalb der Karte, oder null, solange noch nichts gezeichnet ist
    function ort(q, r) {
      const o = THREE && kachelOrt[q + ',' + r];
      if (!o) return null;
      kamera.updateMatrixWorld();
      const v = new THREE.Vector3(o[0], KACHEL_HOEHE / 2, o[1]).project(kamera);
      return [((v.x + 1) / 2) * container.clientWidth, ((1 - v.y) / 2) * container.clientHeight];
    }

    return { zeichne, setzeBoden, horche, ort, verschieben };
  }

  window.IsoKarte = { erstelle };
})();
