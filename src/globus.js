// Globus: der ganze Planet als drehbare Kugel (three.js). Die Daten liefert src/module/planeten.js.
// Bedienung:
//   ziehen (Maus oder ein Finger) = drehen, links/rechts und hoch/runter
//   Mausrad oder zwei Finger = zoomen, Klick auf einen Kontinent = auswählen
//   Tastatur: Pfeiltasten drehen, + und − zoomen
// Oberfläche und Wolken malt die Grafikkarte einmal als Textur, mit denselben Mustern wie der Boden der Karten
// (src/oberflaeche.js), danach werden sie nur noch angezeigt. Unter den Wolken liegt nichts versteckt:
// Der Server schickt nur entdeckte Kontinente.
(function () {
  'use strict';

  const THREE_URL = 'https://cdn.jsdelivr.net/npm/three@0.188.0/build/three.module.js';
  const O = window.Oberflaeche, ART = { See: 0, Ebene: 1, Wald: 2, 'Hügel': 3, Gebirge: 4 };
  const RAD = Math.PI / 180, WURZEL3 = Math.sqrt(3);
  const BLICKWINKEL = 32, ABSTAND = 4.1;      // Kamera
  const ZOOM_MIN = 0.8, ZOOM_MAX = 4;
  const NEIGUNG_MAX = 85;                     // nicht über die Pole kippen, sonst steht alles kopf
  const KLICK_TOLERANZ = 5;                   // Pixel: weniger Bewegung gilt als Klick
  const RAND_KLAR = 3, RAND_WOLKEN = 11;      // Grad um einen Kontinent: wolkenfrei bis …, dicht ab …
  const RASTER = 64, MAX_K = O.MAX_ARTEN - 1; // Felder je Kontinent in der Nachschlage-Textur, höchste Zahl an Kontinenten

  // Punkt auf der Kugel. Passt zur Textur von SphereGeometry (Länge 0 in der Bildmitte).
  const punkt = (breite, laenge) => {
    const b = breite * RAD, l = laenge * RAD;
    return [Math.cos(b) * Math.cos(l), Math.sin(b), -Math.cos(b) * Math.sin(l)];
  };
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

  // ---------- Muster auf der Grafikkarte ----------
  // Gemeinsamer Anfang: Bildpunkt → Punkt auf der Kugel, Kontinente (wie vorbereiten und feldBei oben)
  const KOPF = O.GLSL + `
varying vec2 vUv;uniform sampler2D uFelder;uniform int uAnzahl;
uniform vec4 uMitte[${MAX_K}];uniform vec4 uOst[${MAX_K}];uniform vec4 uNord[${MAX_K}];uniform float uProGrad[${MAX_K}];
vec3 kugelpunkt(){float lo=(vUv.x-.5)*6.2831853,la=(vUv.y-.5)*3.14159265;return vec3(cos(la)*cos(lo),sin(la),-cos(la)*sin(lo));}
float winkel(int k,vec3 p){return degrees(acos(clamp(dot(p,uMitte[k].xyz),-1.,1.)));}
vec2 lage(int k,vec3 p,float w){vec2 o=vec2(dot(p,uOst[k].xyz),dot(p,uNord[k].xyz));o*=w*uProGrad[k]/max(length(o),1e-5);return vec2(uOst[k].w+o.x,uNord[k].w-o.y);}
// Art + 1 eines Feldes: 0 = Meer, 7 = unerkundetes Land
float feld(int k,vec2 x){float r=x.y/1.5,q=x.x/1.7320508-r*.5,t=-q-r;float a=floor(q+.5),b=floor(r+.5),c=floor(t+.5);
  float da=abs(a-q),db=abs(b-r),dc=abs(c-t);if(da>db&&da>dc)a=-b-c;else if(db>dc)b=-a-c;
  if(abs(a)>31.||abs(b)>31.)return 0.;
  return floor(texelFetch(uFelder,ivec2(int(a)+${RASTER / 2},int(b)+${RASTER / 2}+k*${RASTER}),0).r*255.+.5);}
`;
  // uZiel 0: Farbe und Glut, 1: Neigung der Oberfläche und Glanz
  const LAND_FS = KOPF + `uniform int uZiel;
const float MASS=9.;
void main(){
  vec3 p=kugelpunkt(),q=p*MASS+uSeed;float breite=degrees(asin(clamp(p.y,-1.,1.)));
  float art=-1.,ufer=0.,dunkel=0.;int nr=uAnzahl;
  for(int k=0;k<${MAX_K};k++){if(k>=uAnzahl)break;float w=winkel(k,p);if(w>uMitte[k].w+8.)continue;
    vec2 x=lage(k,p,w)+(vec2(fbm(p*14.+vec3(7.,0.,0.)),fbm(p*14.+vec3(0.,31.,0.)))-.5)*2.6;
    float f=feld(k,x);
    if(f>.5){art=f-1.;nr=k;}
    for(int i=0;i<8;i++){float v=float(i)*.7854;vec2 r=vec2(cos(v),sin(v));float n=feld(k,x+r*.45);
      if(f>.5){if(n<.5||n==1.)ufer+=.125;if(n>6.5)dunkel+=.125;}
      else ufer+=.05*step(.5,n)+.045*step(.5,feld(k,x+r*1.1))+.03*step(.5,feld(k,x+r*2.));}}
  bool meer=art<-.5,verborgen=art>5.5;
  lade(nr);
  float a=meer?0.:verborgen?1.:art;
  // Welten ohne Wasser: Zwischen den Kontinenten wechseln Becken und dunkleres Tiefland
  bool tiefland=meer&&aSee>1.5&&fbm(p*2.6+uSeed.zxy)+(fbm(p*9.)-.5)*.25>.46;if(tiefland)a=1.;
  vec3 c=grund(q,a);float g0=gl,z0=gz;
  // Neigung nach Osten und Norden aus den Nachbarpunkten; wo die Geländeart wechselt, bleibt es flach
  vec2 h=vec2(dFdx(hB)/(dFdx(vUv.x)*6.2831853*max(cos(radians(breite)),.05)),dFdy(hB)/(dFdy(vUv.y)*3.14159265));if(fwidth(a)>.01||fwidth(float(nr))>.01)h=vec2(0.);
  float eis=0.;
  if(meer){
    float t=fbm(p*3.+uSeed.zxy);
    if(aSee<.5)c=mix(mix(NASS*.62,NASS*1.1,smoothstep(.3,.7,t)),FLACH*.95,smoothstep(.02,.75,ufer)*.85);
    else c*=tiefland?.6:.8+.4*t;
    if(aSee<.5&&aSchnee>.5){float k=abs(breite)+(fbm(p*7.+3.)-.5)*22.-(80.+(aT-15.)*.7);eis=smoothstep(-1.,1.5,k);
      c=mix(c,vec3(.86,.92,.96)*(.9+.16*rausch(q*3.)),eis);z0*=1.-eis;}
  }else{
    if(a>.5&&aSee<.5&&aT>-10.)c=mix(c,mix(BODEN2,HOCH,.45)*1.1,smoothstep(.1,.6,ufer)*.6);
    // Unerkundetes Land liegt im Schatten: Umriss sichtbar, Gelände nicht
    if(verborgen){c=mix(vec3(dot(c,vec3(.3,.5,.2))),c,.35)*.42*vec3(.86,.94,1.12);}
    else c*=1.-.35*dunkel;
  }
  if(uZiel==0){gl_FragColor=vec4(c,verborgen?0.:g0);return;}
  float k=(meer&&aSee<.5?0.:verborgen?.4:1.)*(a>3.5?1.3:1.)/MASS;
  gl_FragColor=vec4(clamp(h*k*.35,-1.,1.)*.5+.5,z0,1.);
}`;
  // Wolken: r = Helligkeit, a = Dichte. Über Unentdecktem ganz dicht, sonst nur ein lockerer Schleier
  const WOLKEN_FS = KOPF + `uniform float uFrei,uDichte;
void main(){
  vec3 p=kugelpunkt();float breite=degrees(asin(clamp(p.y,-1.,1.)));
  float n=fbm(vec3(p.x*3.+50.,p.y*5.,p.z*3.)+uSeed.yzx);
  vec3 s=p*vec3(2.3,3.9,2.3)+uSeed.yzx;float wa=fbm(s+1.7)-.5;float wirbel=fbm(s+vec3(wa*2.4,wa,wa*2.4)),fein=fbm(p*17.+wa*5.);
  float zu=1.,land=0.;
  for(int k=0;k<${MAX_K};k++){if(k>=uAnzahl)break;float w=winkel(k,p);
    zu=min(zu,smoothstep(uMitte[k].w+${RAND_KLAR}.,uMitte[k].w+${RAND_WOLKEN}.,w+(n-.5)*14.));
    land=max(land,1.-smoothstep(uMitte[k].w*.6,uMitte[k].w+3.,w));}
  // Vom Satelliten abgetastet: von Süden her frei bis zu dieser Breite
  if(uFrei>=90.)zu=0.;else if(uFrei>-90.)zu=min(zu,smoothstep(uFrei-6.,uFrei,breite+(n-.5)*6.));
  float th=mix(.74,.44,uDichte);
  float schleier=step(.01,uDichte)*smoothstep(th,th+.2,wirbel+(fein-.5)*.16)*mix(.8,.34,land);
  float hell=.5+.5*smoothstep(.28,.74,wirbel*.65+fein*.35);
  gl_FragColor=vec4(hell,hell,hell,max(schleier,zu));
}`;
  const KUGEL_VS = 'varying vec3 vP;varying vec2 vUv;void main(){vP=position;vUv=uv;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}';
  const LICHT_FS = `
precision highp float;varying vec3 vP;varying vec2 vUv;uniform vec3 uLicht,uLuftF,uWolkeF;uniform float uLuft;uniform sampler2D uFarbe,uDaten,uWolken;`;
  const KUGEL_FS = LICHT_FS + `
void main(){
  vec3 p=normalize(vP),V=normalize(cameraPosition-vP),L=normalize(uLicht);
  vec4 a=texture2D(uFarbe,vUv),d=texture2D(uDaten,vUv);
  vec3 o=normalize(cross(vec3(0.,1.,.0001),p)),r=cross(p,o);
  vec2 g=(d.xy*2.-1.);vec3 N=normalize(p-(o*g.x+r*g.y)*1.5);
  float tag=smoothstep(-.15,.3,dot(p,L));
  vec3 f=pow(a.rgb,vec3(2.2));
  float sch=texture2D(uWolken,vUv+vec2(-.004,.005)).a;
  vec3 c=f*(max(dot(N,L),0.)*1.75*(1.-.4*sch)+.13);
  vec3 H=normalize(L+V);c+=d.z*(1.-sch)*pow(max(dot(p,H),0.),260.)*vec3(1.,.97,.9)*.16*tag;
  c+=f*a.a*1.6;
  float fr=pow(1.-max(dot(p,V),0.),2.8);c=mix(c,pow(uLuftF,vec3(2.2))*(tag*1.05+.03),fr*uLuft*.9);
  c=c/(1.+max(c-.75,0.)*.5);gl_FragColor=vec4(pow(c,vec3(1./2.2)),1.);}`;
  const DECKE_FS = LICHT_FS + `
void main(){
  vec3 p=normalize(vP),V=normalize(cameraPosition-vP),L=normalize(uLicht);vec4 w=texture2D(uWolken,vUv);
  float da=texture2D(uWolken,vUv+vec2(-.003,.004)).r-w.r;            // Licht- und Schattenseite der Wolken
  float li=max(dot(p,L),0.)*1.05+.08,tag=smoothstep(-.15,.3,dot(p,L));
  vec3 c=pow(uWolkeF,vec3(2.2))*li*(.18+.82*w.r*w.r)*(1.-clamp(da*2.2,-.3,.5));
  float fr=pow(1.-max(dot(p,V),0.),2.8);c=mix(c,pow(uLuftF,vec3(2.2))*(tag*1.05+.03),fr*uLuft*.8);
  gl_FragColor=vec4(pow(clamp(c,0.,1.),vec3(1./2.2)),w.a);}`;
  // Lufthülle: Schein um die Kugel, auf der Lichtseite heller
  const HOF_FS = LICHT_FS + `
void main(){vec3 N=normalize(vP),V=normalize(cameraPosition-vP);float r=-dot(N,V),g=pow(clamp(r*2.4,0.,1.),2.6);
  gl_FragColor=vec4(uLuftF*g*smoothstep(-.4,.7,dot(N,normalize(uLicht)))*uLuft*.9,1.);}`;

  function erstelle(container, beiWahl) {
    let THREE = null, daten = null, kontinente = [], gemalt = '', ausgerichtet = null;
    let szene, kamera, renderer, kugel, wolken, hof, licht, strahl, mu, au, malLand, malWolken, ofen, landKennung = '', schildEbene, schilder = [];
    let neuZeichnen = true;
    let einfach = null;          // Grafikstufe des letzten Bildes: true = schlichte Farben (src/einfach.js)
    const ansicht = { laenge: 0, breite: 15, zoom: 1 };

    import(THREE_URL).then((m) => { THREE = m; aufbauen(); if (daten) zeichne(daten); }).catch((e) => {
      container.textContent = 'Der Globus konnte nicht geladen werden: ' + (e.message || e);
    });

    function aufbauen() {
      renderer = new THREE.WebGLRenderer({ antialias: true });
      renderer.setPixelRatio(Math.min(window.devicePixelRatio || 1, 1.5));
      renderer.setClearColor(0x0b1020);
      container.appendChild(renderer.domElement);
      schildEbene = document.createElement('div');
      schildEbene.className = 'karte-schilder';
      container.appendChild(schildEbene);
      szene = new THREE.Scene();
      kamera = new THREE.PerspectiveCamera(BLICKWINKEL, 1, 0.1, 100);
      strahl = new THREE.Raycaster();
      licht = new THREE.Vector3();
      const felder = new THREE.DataTexture(new Uint8Array(RASTER * RASTER * MAX_K * 4), RASTER, RASTER * MAX_K);
      const liste = (f) => ({ value: Array.from({ length: MAX_K }, f) }), vier = () => new THREE.Vector4();
      mu = { ...O.uniforms(THREE), uFelder: { value: felder }, uAnzahl: { value: 0 }, uMitte: liste(vier), uOst: liste(vier), uNord: liste(vier),
        uProGrad: liste(() => 1), uZiel: { value: 0 }, uFrei: { value: -90 }, uDichte: { value: 0 } };
      const maler = (fs) => new THREE.ShaderMaterial({ uniforms: mu, vertexShader: O.BACK_VS, fragmentShader: fs, depthTest: false });
      malLand = maler(LAND_FS); malWolken = maler(WOLKEN_FS);
      au = { uFarbe: { value: null }, uDaten: { value: null }, uWolken: { value: null }, uLicht: { value: licht }, uLuft: { value: 0 },
        uLuftF: { value: new THREE.Vector3() }, uWolkeF: { value: new THREE.Vector3(1, 1, 1) } };
      const huelle = (radius, fs, mehr) => new THREE.Mesh(new THREE.SphereGeometry(radius, 128, 80), new THREE.ShaderMaterial({ uniforms: au, vertexShader: KUGEL_VS, fragmentShader: fs, ...mehr }));
      kugel = huelle(1, KUGEL_FS); wolken = huelle(1.012, DECKE_FS, { transparent: true, depthWrite: false });
      hof = huelle(1.1, HOF_FS, { transparent: true, blending: THREE.AdditiveBlending, depthWrite: false, side: THREE.BackSide });
      [kugel, wolken, hof].forEach((m) => { m.visible = false; });   // erst zeigen, wenn die Texturen da sind
      szene.add(kugel, wolken, hof);
      ofen = O.ofen(THREE, renderer, ersatz);
      renderer.domElement.addEventListener('webglcontextrestored', () => {
        // Die Texturen sind weg: neu malen, ab jetzt sparsamer
        renderer.setClearColor(0x0b1020);
        gemalt = landKennung = ''; kugel.visible = wolken.visible = hof.visible = false; b0 = O.groesse.kugel / 2;
        [auftrag.farbe, auftrag.daten, auftrag.wolken].forEach((a, i) => { a.breite = i ? b0 / 2 : b0; a.hoehe = a.breite / 2; });
        if (daten) zeichne(daten);
      });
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
      licht.set(-2, 2, 4).applyQuaternion(kamera.quaternion);
      neuZeichnen = true;
    }
    function drehen(grad, neigen) {
      ansicht.laenge = ((ansicht.laenge + grad + 540) % 360) - 180;
      ansicht.breite = Math.min(NEIGUNG_MAX, Math.max(-NEIGUNG_MAX, ansicht.breite + neigen));
      kameraSetzen();
    }
    function zoomen(f) { ansicht.zoom = Math.min(ZOOM_MAX, Math.max(ZOOM_MIN, ansicht.zoom * f)); kameraSetzen(); }

    // ---------- Daten ----------
    // daten: { bild, steckbrief, wolkenfreiBis, satellit, kontinente: [{ nr, name, zone, breite, laenge, radius, felder, siedlungen }] }
    function zeichne(neu) {
      daten = neu;
      if (!THREE) return;
      const erstes = ausgerichtet !== neu.bild;   // neuer Planet: einmal den Startkontinent nach vorn drehen
      const kennung = window.Einfach.an + JSON.stringify(neu);
      if (kennung === gemalt) return;
      gemalt = kennung;
      kontinente = neu.kontinente.map(vorbereiten);
      // Andere Stufe: ganz neu malen, detailliert zuerst wieder mit der kleinen Fassung
      if (einfach !== window.Einfach.an) { einfach = window.Einfach.an; landKennung = ''; kugel.visible = wolken.visible = hof.visible = false; }
      if (einfach) malenEinfach(); else malen(neu);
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
    // Aufträge für den Ofen. Beim ersten Mal zuerst eine kleine Fassung, danach bleibt das alte Bild stehen, bis das neue fertig ist.
    let b0 = O.groesse.kugel;
    const auftrag = {
      farbe: { breite: b0, hoehe: b0 / 2, pruefen: true, vorher: () => { mu.uZiel.value = 0; }, fertig: (t) => { au.uFarbe.value = t; } },
      daten: { breite: b0 / 2, hoehe: b0 / 4, vorher: () => { mu.uZiel.value = 1; }, fertig: (t) => { au.uDaten.value = t; if (!auftrag.daten.grob && t.image.width === b0 / 2) landOffen = false; } },
      wolken: { breite: b0 / 2, hoehe: b0 / 4, vorher: () => {}, fertig: (t) => { au.uWolken.value = t; zeigen(); } }
    };
    let landOffen = false;
    function zeigen() { kugel.visible = wolken.visible = true; hof.visible = au.uLuft.value > 0; neuZeichnen = true; }
    // Notlösung, falls die Grafikkarte die Muster nicht malen kann: einfache Farben, passend zum Planeten
    function ersatz() {
      flach(O.rgb(O.aussehen(daten.steckbrief).f[4]).map((v) => v * 1.15), kontinente.map((k) => {
        const a = O.aussehen(daten.steckbrief, k.zone), f = a.f.map(O.rgb), g = a.leben > 0.3;
        return { gelaende: { See: f[5], Ebene: g ? f[8] : f[2], Wald: g ? f[10] : f[1], 'Hügel': g ? f[9] : f[2], Gebirge: f[3] }, unerkundet: [0.13, 0.16, 0.2] };
      }));
    }
    // Kugel ohne Muster: Meer, Land und Wolken als schlichte Flächen, im Browser gemalt.
    // farben: je Kontinent { gelaende: { Name: [r, g, b] }, unerkundet: [r, g, b] }
    const flachBild = {};
    function flach(meer, farben) {
      const male = (name, b, jePunkt) => {
        const h = b / 2, d = new Uint8Array(b * h * 4);
        for (let y = 0; y < h; y++) {
          const breite = ((y + 0.5) / h - 0.5) * 180;
          for (let x = 0; x < b; x++) { const c = jePunkt(punkt(breite, ((x + 0.5) / b - 0.5) * 360), breite), i = (y * b + x) * 4; for (let n = 0; n < 4; n++) d[i + n] = c[n] * 255; }
        }
        if (flachBild[name]) flachBild[name].dispose();
        const t = flachBild[name] = new THREE.DataTexture(d, b, h);
        t.magFilter = THREE.LinearFilter; t.minFilter = THREE.LinearMipmapLinearFilter; t.generateMipmaps = true; t.wrapS = THREE.RepeatWrapping; t.needsUpdate = true;
        return t;
      };
      // Der Satellit ändert nur die Wolken: Das Land nur malen, wenn es sich geändert hat
      const kennung = JSON.stringify([meer, farben, kontinente.map((k) => [k.breite, k.laenge, k.radius, k.felder])]);
      if (kennung !== flachBild.kennung) {
        flachBild.kennung = kennung;
        male('farbe', 2048, (p) => {
          let c = meer;
          kontinente.forEach((k, n) => { const w = winkelZu(k, p), f = w <= k.radius + 2 && feldBei(k, p, w, 0, 0); if (f) c = farben[n].gelaende[f.gelaende] || farben[n].unerkundet; });
          return [c[0], c[1], c[2], 0];
        });
      }
      const weich = (a, b, x) => { const t = Math.min(1, Math.max(0, (x - a) / (b - a))); return t * t * (3 - 2 * t); }, frei = daten.wolkenfreiBis;
      male('wolken', 512, (p, breite) => {
        let zu = frei >= 90 ? 0 : frei > -90 ? weich(frei - 6, frei, breite) : 1;
        if (zu) kontinente.forEach((k) => { zu = Math.min(zu, weich(k.radius + RAND_KLAR, k.radius + RAND_WOLKEN, winkelZu(k, p))); });
        return [0.8, 0.8, 0.8, zu];
      });
      if (!flachBild.daten) { flachBild.daten = new THREE.DataTexture(new Uint8Array([128, 128, 0, 255]), 1, 1); flachBild.daten.needsUpdate = true; }
      au.uFarbe.value = flachBild.farbe; au.uDaten.value = flachBild.daten; au.uWolken.value = flachBild.wolken;
      zeigen();
    }
    function malenEinfach() {
      const E = window.Einfach.KUGEL, gelaende = Object.fromEntries(Object.entries(E.gelaende).map(([n, f]) => [n, O.rgb(f)]));
      au.uLuft.value = 0; au.uWolkeF.value.set(0.86, 0.9, 0.97);
      flach(O.rgb(E.meer), kontinente.map((k) => ({ gelaende, unerkundet: O.rgb(E.unerkundet[k.zone] || E.unerkundet['gemäßigt']) })));
    }
    // Texturen malen. Der Satellit ändert nur die Wolken, das Land bleibt dann, wie es ist.
    function malen(neu) {
      const planet = O.aussehen(neu.steckbrief), teile = kontinente.slice(0, MAX_K);
      const kennung = JSON.stringify([neu.bild, neu.steckbrief, neu.kontinente.map((k) => [k.nr, k.zone, k.breite, k.laenge, k.radius, k.felder])]);
      if (kennung !== landKennung) {
        landKennung = kennung;
        const d = mu.uFelder.value.image.data;
        d.fill(0);
        teile.forEach((k, n) => {
          mu.uMitte.value[n].set(...k.mitte, k.radius); mu.uOst.value[n].set(...k.ost, k.mx); mu.uNord.value[n].set(...k.nord, k.my); mu.uProGrad.value[n] = k.proGrad;
          k.felder.forEach((f) => { d[((n * RASTER + f.y + RASTER / 2) * RASTER + f.x + RASTER / 2) * 4] = f.gelaende in ART ? ART[f.gelaende] + 1 : 7; });
        });
        mu.uFelder.value.needsUpdate = true;
        mu.uAnzahl.value = teile.length;
        const arten = teile.map((k) => O.aussehen(neu.steckbrief, k.zone)).concat(planet);
        O.setze(mu, arten, neu.bild | 0);
        O.schalte(malLand, arten); O.schalte(malWolken, arten);
        landOffen = true;
      }
      mu.uFrei.value = neu.wolkenfreiBis; mu.uDichte.value = planet.wolken;
      au.uLuft.value = planet.luft; au.uLuftF.value.set(...O.rgb(planet.f[6])); au.uWolkeF.value.set(...O.rgb(planet.f[7]));
      auftrag.farbe.material = auftrag.daten.material = malLand; auftrag.wolken.material = malWolken;
      const liste = landOffen ? [auftrag.farbe, auftrag.daten, auftrag.wolken] : [auftrag.wolken];
      if (!kugel.visible) liste.forEach((a) => { a.grob = true; });
      ofen.male(liste);
    }
    function schild(text, klasse, ort) {
      const el = document.createElement('div');
      el.className = klasse; el.textContent = text;
      schildEbene.appendChild(el);
      schilder.push({ el, pos: new THREE.Vector3(...ort).multiplyScalar(1.015) });
    }

    // ---------- Zeichnen ----------
    function schleife() {
      if (!einfach && container.clientWidth && ofen.schritt()) neuZeichnen = true;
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
