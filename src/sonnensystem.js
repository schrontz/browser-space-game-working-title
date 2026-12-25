// Sonnensystem: Sonne, Umlaufbahnen und Planeten in 3D (three.js). Die Daten liefert src/module/sonnensystem.js.
// Bedienung wie beim Globus:
//   ziehen (Maus oder ein Finger) = drehen, Mausrad oder zwei Finger = zoomen, Klick auf einen Planeten = auswählen
//   Tastatur: Pfeiltasten drehen, + und − zoomen
// Winkel und Reihenfolge der Planeten stimmen. Abstände sind gestaucht und Größen angenähert, sonst sähe man
// innen nur einen Klumpen und außen nur Punkte.
// Grafikstufen: „Detailliert“ malt die Planeten mit denselben Mustern und Farben wie Karte und Globus
// (src/oberflaeche.js), dazu Wolken und Lufthülle. Bis das fertig ist, und falls die Grafikkarte es nicht kann, steht dort
// ein im Browser gemaltes Bild. „Einfach“ nimmt je Planet eine Farbe.
(function () {
  'use strict';

  const THREE_URL = 'https://cdn.jsdelivr.net/npm/three@0.188.0/build/three.module.js';
  const O = window.Oberflaeche, RAD = Math.PI / 180;
  const INNEN = 2.1, AUSSEN = 10;             // innerste und äußerste Bahn im Bild
  const BLICKWINKEL = 38, ABSTAND = 26;       // Kamera
  const ZOOM_MIN = 0.7, ZOOM_MAX = 5, NEIGUNG_MIN = 12, NEIGUNG_MAX = 88;
  const KLICK_TOLERANZ = 5, TREFFER = 18;     // Pixel: weniger Bewegung gilt als Klick; so nah zählt als getroffen
  const BILD = 256, FEIN = 1024;              // Breite der Planetenbilder: Ersatzbild, gemalt von der Grafikkarte

  const klemme = (x, a, b) => Math.min(b, Math.max(a, x));
  const misch = (a, b, t) => a.map((v, i) => v + (b[i] - v) * t);

  // ---------- Bild eines Planeten ----------
  // Rauschen auf der Kugel, damit es keine Naht gibt: Zufallswerte an Gitterpunkten, dazwischen weich gemischt
  function rauschen(saat) {
    const wert = (x, y, z) => {
      let h = (Math.imul(x, 374761393) ^ Math.imul(y, 668265263) ^ Math.imul(z, 2147483647) ^ Math.imul(saat, 1274126177)) | 0;
      h = Math.imul(h ^ (h >>> 13), 1103515245);
      return ((h ^ (h >>> 16)) >>> 0) / 4294967296;
    };
    const weich = (t) => t * t * (3 - 2 * t);
    const eins = (x, y, z) => {
      const a = Math.floor(x), b = Math.floor(y), c = Math.floor(z), u = weich(x - a), v = weich(y - b), w = weich(z - c);
      let s = 0;
      for (let i = 0; i < 8; i++) {
        const p = i & 1, q = (i >> 1) & 1, r = i >> 2;
        s += wert(a + p, b + q, c + r) * (p ? u : 1 - u) * (q ? v : 1 - v) * (r ? w : 1 - w);
      }
      return s;
    };
    return (x, y, z) => { let s = 0, st = 0.5; for (let i = 0; i < 5; i++) { s += eins(x, y, z) * st; x *= 2.03; y *= 2.03; z *= 2.03; st /= 2; } return s / 0.97; };
  }
  function male(steckbrief, saat) {
    const a = O.aussehen(steckbrief), f = a.f.map(O.rgb), n = rauschen(saat | 0), b = BILD, h = b / 2;
    const bild = document.createElement('canvas'); bild.width = b; bild.height = h;
    const c = bild.getContext('2d'), d = c.createImageData(b, h);
    const orte = [], hoehen = [];
    for (let y = 0; y < h; y++) for (let x = 0; x < b; x++) {
      const la = (0.5 - (y + 0.5) / h) * Math.PI, lo = ((x + 0.5) / b) * 2 * Math.PI, p = [Math.cos(la) * Math.cos(lo), Math.sin(la), Math.cos(la) * Math.sin(lo)];
      orte.push(p); hoehen.push(n(p[0] * 2.2 + 9, p[1] * 2.2 + 9, p[2] * 2.2 + 9));
    }
    // Meer (oder Lava): so viel Fläche, wie im Steckbrief steht
    const sortiert = hoehen.slice().sort((p, q) => p - q), nass = a.lava ? 0.35 : steckbrief.wasser / 100;
    const ufer = sortiert[Math.min(sortiert.length - 1, Math.floor(nass * sortiert.length))], tief = sortiert[0], hoch = sortiert[sortiert.length - 1];
    const gruen = steckbrief.luft === 'atembar' && !a.gas;
    orte.forEach((p, i) => {
      const e = hoehen[i], fein = n(p[0] * 9 + 40, p[1] * 9 + 40, p[2] * 9 + 40);
      let farbe;
      if (a.gas) {
        // Gasriese: Wolkenbänder, etwas verwirbelt
        const s = 0.5 + 0.5 * Math.sin(p[1] * 17 + (e - 0.5) * 6 + saat % 7);
        farbe = misch(misch(f[0], f[1], klemme(s * 2, 0, 1)), s > 0.5 ? f[3] : f[2], klemme(s * 2 - 1, 0, 1) * 0.8 + fein * 0.2);
      } else if (nass > 0 && e < ufer) {
        farbe = misch(f[4], f[5], klemme((e - tief) / (ufer - tief), 0, 1) ** (a.lava ? 1 : 5));
      } else {
        const t = klemme((e - ufer) / (hoch - ufer || 1) + (fein - 0.5) * 0.5, 0, 1);
        farbe = gruen ? misch(f[9], f[t > 0.55 ? 3 : 8], t) : t < 0.5 ? misch(f[0], f[1], t * 2) : misch(f[2], f[3], t * 2 - 1);
      }
      if (gruen && Math.abs(p[1]) + (fein - 0.5) * 0.15 > 0.93) farbe = [0.9, 0.95, 1];
      for (let k = 0; k < 3; k++) d.data[i * 4 + k] = klemme(farbe[k], 0, 1) * 255;
      d.data[i * 4 + 3] = 255;   // im Ersatzbild leuchtet Lava überall gleich
    });
    c.putImageData(d, 0, 0);
    return bild;
  }
  // ---------- Muster auf der Grafikkarte ----------
  const KUGELPUNKT = `
varying vec2 vUv;
vec3 kugelpunkt(){float lo=(vUv.x-.5)*6.2831853,la=(vUv.y-.5)*3.14159265;return vec3(cos(la)*cos(lo),sin(la),-cos(la)*sin(lo));}
`;
  // Oberfläche und Wolken in einem Bild, Alpha = Glut. Die Verteilung von Land und Meer ist nur Optik.
  const PLANET_FS = O.GLSL + KUGELPUNKT + `uniform float uUfer,uGas,uWolken;uniform vec3 uWolkeF;
void main(){
  vec3 p=kugelpunkt(),q=p*4.5+uSeed;lade(0);float breite=degrees(asin(clamp(p.y,-1.,1.)));
  if(uGas>.5){
    // Gasriese: Wolkenbänder, an den Rändern verwirbelt
    float w=fbm(p*vec3(2.2,5.,2.2)+uSeed)-.5,z=p.y*3.6+w*.55+uSeed.x,b=fbm(vec3(z*2.2,uSeed.y,3.)),s=fbm(vec3(p.x*3.+w*4.,z*9.,p.z*3.+w*4.)+uSeed.zxy);
    vec3 c=mix(TIEF,BODEN1,smoothstep(.28,.45,b));c=mix(c,BODEN2,smoothstep(.42,.56,b));c=mix(c,HOCH,smoothstep(.55,.72,b));
    gl_FragColor=vec4(c*(.72+.56*s),0.);return;
  }
  float e=fbm(p*1.7+uSeed.zxy),h=fbm(p*3.4+uSeed.yzx),art=0.,ufer=smoothstep(uUfer-.09,uUfer,e);
  if(e>uUfer)art=h>.62?4.:h>.54?3.:h<.44?2.:1.;
  vec3 c=grund(q,art);float g=gl;
  if(art<.5&&aSee<.5){
    c=mix(mix(NASS*.62,NASS*1.1,smoothstep(.3,.7,h)),FLACH*.95,ufer*ufer*.85);
    if(aSchnee>.5)c=mix(c,vec3(.86,.92,.96),smoothstep(-1.,1.5,abs(breite)+(h-.5)*22.-(80.+(aT-15.)*.7)));
  }
  vec3 s=p*vec3(2.3,3.9,2.3)+uSeed.yzx;float wa=fbm(s+1.7)-.5,wirbel=fbm(s+vec3(wa*2.4,wa,wa*2.4)),fein=fbm(p*17.+wa*5.),th=mix(.74,.44,uWolken);
  float d=step(.01,uWolken)*smoothstep(th,th+.2,wirbel+(fein-.5)*.16)*.8;
  gl_FragColor=vec4(mix(c,uWolkeF*(.62+.38*smoothstep(.28,.74,wirbel*.65+fein*.35)),d),g*(1.-d));
}`;
  const SONNE_FS = O.GLSL + KUGELPUNKT + `uniform vec3 uSonne;
void main(){vec3 p=kugelpunkt();float g=fbm(p*5.),k=fbm(p*16.+g*3.),f=smoothstep(.62,.8,fbm(p*3.+30.));
  gl_FragColor=vec4(clamp(mix(uSonne*vec3(.94,.84,.7),uSonne*1.04,smoothstep(.3,.62,k))*(.9+.2*g)*(1.-.14*f),0.,1.),1.);}`;
  // Anzeige: Licht aus der Mitte des Systems, Rand der Lufthülle wie beim Globus (src/globus.js)
  const KUGEL_VS = 'varying vec3 vN,vW;varying vec2 vUv;void main(){vUv=uv;vN=normalize(position);vec4 w=modelMatrix*vec4(position,1.);vW=w.xyz;gl_Position=projectionMatrix*viewMatrix*w;}';
  const KUGEL_FS = `
precision highp float;varying vec3 vN,vW;varying vec2 vUv;uniform sampler2D uBild;uniform vec3 uLuftF;uniform float uLuft,uGlut;
void main(){
  vec3 N=normalize(vN),V=normalize(cameraPosition-vW),L=normalize(-(vW-N*.2));vec4 a=texture2D(uBild,vUv);
  float tag=smoothstep(-.15,.3,dot(N,L));vec3 f=pow(a.rgb,vec3(2.2)),c=f*(max(dot(N,L),0.)*1.7+.22)+f*a.a*uGlut*1.6;
  float fr=pow(1.-max(dot(N,V),0.),2.8);c=mix(c,pow(uLuftF,vec3(2.2))*(tag*1.05+.05),fr*uLuft*.9);
  c=c/(1.+max(c-.75,0.)*.5);gl_FragColor=vec4(pow(c,vec3(1./2.2)),1.);}`;
  const HOF_FS = `
precision highp float;varying vec3 vN,vW;uniform vec3 uLuftF;uniform float uLuft;
void main(){vec3 N=normalize(vN),V=normalize(cameraPosition-vW);float r=-dot(N,V),g=pow(clamp(r*1.8,0.,1.),2.4);
  gl_FragColor=vec4(uLuftF*g*smoothstep(-.4,.7,dot(N,normalize(-vW)))*uLuft*.8,1.);}`;
  const SONNE_ANZEIGE_FS = `
precision highp float;varying vec3 vN,vW;varying vec2 vUv;uniform sampler2D uBild;
void main(){float m=max(dot(normalize(vN),normalize(cameraPosition-vW)),0.);vec3 c=texture2D(uBild,vUv).rgb;gl_FragColor=vec4(mix(c*.78,min(c*1.12+.08,1.),pow(m,.6)),1.);}`;

  // Eine Farbe für die einfache Stufe
  function schlicht(s) {
    const f = O.aussehen(s).f;
    return s.wasser >= 20 ? f[5] : s.material !== 'Gas' && s.temperatur > 700 ? '#e0532a' : f[s.material === 'Eis' ? 2 : 1];
  }

  function erstelle(container, beiWahl) {
    let THREE = null, daten = null, szene, kamera, renderer, gruppe, bilder = new Map(), koerper = [], gemalt = '', schildEbene, ofen, mu, kaputt = false;
    let neuZeichnen = true, letzteZeit = null;
    const ansicht = { laenge: -90, breite: 38, zoom: 1 };

    import(THREE_URL).then((m) => { THREE = m; aufbauen(); if (daten) zeichne(daten); }).catch((e) => {
      container.textContent = 'Das Sonnensystem konnte nicht geladen werden: ' + (e.message || e);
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
      kamera = new THREE.PerspectiveCamera(BLICKWINKEL, 1, 0.1, 400);
      // Das Licht kommt von der Sonne in der Mitte; etwas Grundlicht, damit die Nachtseite nicht ganz verschwindet
      szene.add(new THREE.PointLight(0xffffff, 3.2, 0, 0), new THREE.AmbientLight(0xffffff, 0.45));
      const orte = [];
      for (let i = 0; i < 900; i++) {
        const y = Math.random() * 2 - 1, w = Math.random() * 2 * Math.PI, r = Math.sqrt(1 - y * y);
        orte.push(new THREE.Vector3(Math.cos(w) * r, y, Math.sin(w) * r).multiplyScalar(180));
      }
      szene.add(new THREE.Points(new THREE.BufferGeometry().setFromPoints(orte), new THREE.PointsMaterial({ color: 0x9aa6d6, size: 1.6, sizeAttenuation: false })));
      gruppe = new THREE.Group(); szene.add(gruppe);
      mu = { ...O.uniforms(THREE), uUfer: { value: 0 }, uGas: { value: 0 }, uWolken: { value: 0 }, uWolkeF: { value: new THREE.Vector3() }, uSonne: { value: new THREE.Vector3() } };
      // Kann die Grafikkarte die Muster nicht malen, bleiben die im Browser gemalten Bilder stehen
      ofen = O.ofen(THREE, renderer, () => { kaputt = true; bilder.forEach((b) => { b.uniform.value = b.ersatz; }); neuZeichnen = true; });
      renderer.domElement.addEventListener('webglcontextrestored', () => {
        renderer.setClearColor(0x0b1020);
        bilder.clear(); gemalt = '';
        if (daten) zeichne(daten);
      });
      new ResizeObserver(groesseAnpassen).observe(container);
      steuerungEinrichten();
      groesseAnpassen();
      requestAnimationFrame(schleife);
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
      const d = ABSTAND / Math.min(1, kamera.aspect / 1.25), b = ansicht.breite * RAD, l = ansicht.laenge * RAD;
      kamera.position.set(Math.cos(b) * Math.cos(l) * d, Math.sin(b) * d, -Math.cos(b) * Math.sin(l) * d);
      kamera.zoom = ansicht.zoom;
      kamera.lookAt(0, 0, 0);
      kamera.updateProjectionMatrix();
      kamera.updateMatrixWorld();
      neuZeichnen = true;
    }
    function drehen(grad, neigen) {
      ansicht.laenge = (ansicht.laenge + grad) % 360;
      ansicht.breite = klemme(ansicht.breite + neigen, NEIGUNG_MIN, NEIGUNG_MAX);
      kameraSetzen();
    }
    function zoomen(f) { ansicht.zoom = klemme(ansicht.zoom * f, ZOOM_MIN, ZOOM_MAX); kameraSetzen(); }

    // ---------- Daten ----------
    // daten: { sonne: { farbe, leuchtkraft }, lebenszone: [von, bis], gewaehlt: nr, zeit: () => Sekunden,
    //          planeten: [{ nr, name, heimat, abstand, umlauf, start, bild, steckbrief }] }
    function zeichne(neu) {
      daten = neu;
      if (!THREE) return;
      const kennung = window.Einfach.an + JSON.stringify([neu.sonne, neu.planeten]);
      if (kennung !== gemalt) { gemalt = kennung; bauen(); }
      koerper.forEach((k) => {
        const an = k.nr === neu.gewaehlt;
        k.bahn.material.color.set(an ? 0x4fc1c6 : k.heimat ? 0x5f9f7a : 0x3a4675);
        k.schild.classList.toggle('gewaehlt', an);
      });
      neuZeichnen = true;
    }
    function bauen() {
      gruppe.traverse((o) => { if (o.geometry) o.geometry.dispose(); if (o.material) { if (o.material.map) o.material.map.dispose(); o.material.dispose(); } });
      gruppe.clear(); schildEbene.innerHTML = '';
      const p = daten.planeten, einfach = window.Einfach.an, ln = p.map((x) => Math.log(x.abstand)), n = p.length - 1;
      // Bahnen im Bild: halb nach der Reihenfolge, halb nach dem echten Abstand
      const radien = p.map((x, i) => INNEN + (AUSSEN - INNEN) * (0.6 * i / n + 0.4 * (ln[i] - ln[0]) / (ln[n] - ln[0])));
      const radiusFuer = (abstand) => {
        const l = Math.log(abstand), i = klemme(ln.findIndex((x) => x > l) - 1, 0, n - 1);
        return radien[i] + (radien[i + 1] - radien[i]) * (l - ln[i]) / (ln[i + 1] - ln[i]);
      };
      sonneBauen(einfach);
      const zone = new THREE.Mesh(new THREE.RingGeometry(radiusFuer(daten.lebenszone[0]), radiusFuer(daten.lebenszone[1]), 128),
        new THREE.MeshBasicMaterial({ color: 0x3fae6c, transparent: true, opacity: 0.13, side: THREE.DoubleSide, depthWrite: false }));
      zone.rotation.x = -Math.PI / 2; zone.position.y = -0.01;
      gruppe.add(zone);
      const kreis = Array.from({ length: 180 }, (_, i) => new THREE.Vector3(Math.cos(2 * i * RAD), 0, -Math.sin(2 * i * RAD)));
      koerper = p.map((x, i) => {
        const bahn = new THREE.LineLoop(new THREE.BufferGeometry().setFromPoints(kreis.map((v) => v.clone().multiplyScalar(radien[i]))), new THREE.LineBasicMaterial());
        const material = einfach ? new THREE.MeshLambertMaterial({ color: schlicht(x.steckbrief) }) : planetMaterial(x);
        const groesse = klemme(0.26 * Math.pow(x.steckbrief.groesse, 0.42), 0.13, 0.42);
        const kugel = new THREE.Mesh(new THREE.SphereGeometry(groesse, 48, 32), material);
        if (!einfach && material.uniforms.uLuft.value > 0) {
          kugel.add(new THREE.Mesh(new THREE.SphereGeometry(groesse * 1.16, 48, 32), new THREE.ShaderMaterial({ uniforms: material.uniforms, vertexShader: KUGEL_VS, fragmentShader: HOF_FS,
            transparent: true, blending: THREE.AdditiveBlending, depthWrite: false, side: THREE.BackSide })));
        }
        gruppe.add(bahn, kugel);
        const schild = document.createElement('div');
        schild.className = 'schild system-schild' + (x.heimat ? ' heimat' : '');
        schild.innerHTML = '<b></b><small></small>';
        schild.firstChild.textContent = x.name; schild.lastChild.textContent = x.steckbrief.typ;
        schildEbene.appendChild(schild);
        return { ...x, radius: radien[i], groesse, bahn, kugel, schild, bildort: null };
      });
      letzteZeit = null;
      // Neue Bilder von der Grafikkarte malen lassen, über mehrere Bilder verteilt
      const offen = einfach || kaputt ? [] : [...bilder.values()].filter((b) => !b.fertig).map((b) => b.auftrag);
      if (offen.length) ofen.male(offen);
    }
    // Bild einer Kugel: zuerst das Ersatzbild, später das von der Grafikkarte
    function bildFuer(kennung, ersatz, fs, breite, vorher, arten) {
      if (bilder.has(kennung)) return bilder.get(kennung).uniform;
      const t = new THREE.CanvasTexture(ersatz());
      t.wrapS = THREE.RepeatWrapping; t.anisotropy = 4;
      const material = new THREE.ShaderMaterial({ uniforms: mu, vertexShader: O.BACK_VS, fragmentShader: fs, depthTest: false });
      if (arten) O.schalte(material, arten);
      const b = { uniform: { value: t }, ersatz: t, fertig: false };
      b.auftrag = { material, breite, hoehe: breite / 2, vorher, pruefen: true, grob: true, fertig: (neu) => { b.uniform.value = neu; b.fertig = neu.image.width === breite; } };
      bilder.set(kennung, b);
      return b.uniform;
    }
    function planetMaterial(x) {
      const s = x.steckbrief, a = O.aussehen(s), nass = a.lava ? 0.3 : a.see === 4 ? 0.25 : klemme(s.wasser / 100, 0.02, 0.97);
      const uBild = bildFuer(x.nr + ':' + x.bild + JSON.stringify(s), () => male(s, x.bild), PLANET_FS, FEIN, () => {
        O.setze(mu, [a], x.bild | 0);
        // Höhe der Küste, damit ungefähr so viel Fläche unter Wasser liegt wie im Steckbrief
        mu.uUfer.value = 0.5 + 0.06 * Math.log(nass / (1 - nass));
        mu.uGas.value = a.gas; mu.uWolken.value = a.wolken; mu.uWolkeF.value.set(...O.rgb(a.f[7]));
      }, [a]);
      return new THREE.ShaderMaterial({ vertexShader: KUGEL_VS, fragmentShader: KUGEL_FS,
        uniforms: { uBild, uLuft: { value: a.luft }, uLuftF: { value: new THREE.Vector3(...O.rgb(a.f[6])) }, uGlut: { value: a.lava ? 1 : a.glut } } });
    }
    function sonneBauen(einfach) {
      const r = klemme(0.85 + 0.2 * Math.log10(daten.sonne.leuchtkraft), 0.4, 1), farbe = new THREE.Color(daten.sonne.farbe);
      if (einfach) { gruppe.add(new THREE.Mesh(new THREE.SphereGeometry(r, 48, 32), new THREE.MeshBasicMaterial({ color: farbe }))); return; }
      const uBild = bildFuer('Sonne' + daten.sonne.farbe, () => {
        const b = document.createElement('canvas'), c = b.getContext('2d'); b.width = b.height = 4; c.fillStyle = daten.sonne.farbe; c.fillRect(0, 0, 4, 4); return b;
      }, SONNE_FS, FEIN, () => mu.uSonne.value.set(...O.rgb(daten.sonne.farbe)));
      gruppe.add(new THREE.Mesh(new THREE.SphereGeometry(r, 64, 40), new THREE.ShaderMaterial({ uniforms: { uBild }, vertexShader: KUGEL_VS, fragmentShader: SONNE_ANZEIGE_FS })));
      // Schein der Sonne: ein weicher Kreis, der immer zur Kamera zeigt
      const b = document.createElement('canvas'); b.width = b.height = 256;
      const c = b.getContext('2d'), v = c.createRadialGradient(128, 128, 0, 128, 128, 128), css = (a) => `rgba(${O.rgb(daten.sonne.farbe).map((x) => Math.round(x * 255)).join(',')},${a})`;
      [[0, 1], [0.3, 0.75], [0.36, 0.42], [0.6, 0.12], [1, 0]].forEach(([s, a]) => v.addColorStop(s, css(a)));
      c.fillStyle = v; c.fillRect(0, 0, 256, 256);
      const t = new THREE.CanvasTexture(b); t.colorSpace = THREE.SRGBColorSpace;
      const schein = new THREE.Sprite(new THREE.SpriteMaterial({ map: t, blending: THREE.AdditiveBlending, depthWrite: false, transparent: true }));
      schein.scale.setScalar(r * 6);
      gruppe.add(schein);
    }

    // ---------- Zeichnen ----------
    function schleife() {
      if (container.clientWidth && koerper.length) {
        if (!window.Einfach.an && ofen.schritt()) neuZeichnen = true;
        // Neu zeichnen nur, wenn sich ein Planet sichtbar bewegt hat (der schnellste um 0,05 Grad) oder die Ansicht
        const zeit = daten.zeit(), schnell = Math.min(...koerper.map((k) => k.umlauf));
        if (letzteZeit === null || Math.abs(zeit - letzteZeit) / schnell * 360 > 0.05) {
          letzteZeit = zeit; neuZeichnen = true;
          koerper.forEach((k) => { const w = (k.start + 360 * ((zeit / k.umlauf) % 1)) * RAD; k.kugel.position.set(Math.cos(w) * k.radius, 0, -Math.sin(w) * k.radius); });
        }
        if (neuZeichnen) { neuZeichnen = false; renderer.render(szene, kamera); schilderSetzen(); }
      }
      requestAnimationFrame(schleife);
    }
    function schilderSetzen() {
      const b = container.clientWidth, h = container.clientHeight, v = new THREE.Vector3();
      koerper.forEach((k) => {
        const weit = kamera.position.distanceTo(k.kugel.position);
        v.copy(k.kugel.position).project(kamera);
        const px = k.groesse / (weit * Math.tan(BLICKWINKEL / 2 * RAD)) * h / 2 * ansicht.zoom;
        k.bildort = { x: (v.x + 1) / 2 * b, y: (1 - v.y) / 2 * h, px };
        k.schild.style.transform = `translate(${k.bildort.x}px, ${k.bildort.y + px + 5}px) translate(-50%, 0)`;
        k.schild.style.zIndex = Math.round(1000 - weit * 10);
      });
    }

    // ---------- Maus, Touch und Tastatur ----------
    function planetUnter(x, y) {
      const r = renderer.domElement.getBoundingClientRect();
      let best = null, nah = Infinity;
      koerper.forEach((k) => {
        if (!k.bildort) return;
        const d = Math.hypot(k.bildort.x - (x - r.left), k.bildort.y - (y - r.top)) - k.bildort.px;
        if (d < TREFFER && d < nah) { nah = d; best = k; }
      });
      return best;
    }
    function steuerungEinrichten() {
      const el = renderer.domElement, zeiger = new Map();
      let start = null, gezogen = false, pinch = 0;
      const pinchMass = () => { const [a, b] = [...zeiger.values()]; return Math.hypot(a.x - b.x, a.y - b.y); };
      el.style.touchAction = 'none';
      el.tabIndex = 0;
      el.setAttribute('role', 'img');
      el.setAttribute('aria-label', 'Sonnensystem. Pfeiltasten drehen, Plus und Minus zoomen. Die Planeten stehen auch als Liste daneben.');
      el.addEventListener('pointerdown', (e) => {
        el.setPointerCapture(e.pointerId);
        zeiger.set(e.pointerId, { x: e.clientX, y: e.clientY });
        if (zeiger.size === 1) { start = { x: e.clientX, y: e.clientY }; gezogen = false; }
        if (zeiger.size === 2) { pinch = pinchMass(); gezogen = true; }
      });
      el.addEventListener('pointermove', (e) => {
        const alt = zeiger.get(e.pointerId);
        if (!alt) { el.style.cursor = planetUnter(e.clientX, e.clientY) ? 'pointer' : 'grab'; return; }
        if (start && Math.hypot(e.clientX - start.x, e.clientY - start.y) > KLICK_TOLERANZ) gezogen = true;
        zeiger.set(e.pointerId, { x: e.clientX, y: e.clientY });
        if (!gezogen) return;
        if (zeiger.size === 2) { const neu = pinchMass(); if (pinch > 0) zoomen(neu / pinch); pinch = neu; }
        else { el.style.cursor = 'grabbing'; drehen(-(e.clientX - alt.x) * 0.3, (e.clientY - alt.y) * 0.3); }
      });
      const ende = (e) => {
        const klick = zeiger.size === 1 && !gezogen && e.type === 'pointerup' && e.button === 0;
        zeiger.delete(e.pointerId);
        if (zeiger.size < 2) pinch = 0;
        el.style.cursor = 'grab';
        if (klick) { const k = planetUnter(e.clientX, e.clientY); beiWahl(k ? k.nr : null); }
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

  window.Sonnensystem = { erstelle };
})();
