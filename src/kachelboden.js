// Kachelboden: zeichnet den Boden unter der isometrischen Karte (src/karte.js), für Siedlung und Kontinent.
// Der Boden wird einmal als Textur gemalt (von oben, Muster aus src/oberflaeche.js) und läuft ohne Kanten über
// die Kacheln. Beim Drehen und Zoomen wird die fertige Textur nur noch angezeigt. Neu gemalt wird, wenn sich
// Gelände, erkundete Felder oder der Planet ändern. Alle Kacheln zusammen sind ein einziges 3D-Objekt.
// Unerkundete Felder liegen im Schatten; was der Zustand einer Kachel ist, zeigt ein leuchtender Rand.
(function () {
  'use strict';

  const O = window.Oberflaeche, WURZEL3 = Math.sqrt(3);
  const ART = { See: 0, Ebene: 1, Wald: 2, 'Hügel': 3, Gebirge: 4 };
  const RASTER = 64;                      // Felder je Richtung in der Nachschlage-Textur
  const HINTERGRUND = [11 / 255, 16 / 255, 32 / 255];

  // Weltpunkt → Sechseck, passend zu weltPunkt() in src/karte.js
  const HEX = `
vec2 hexBei(vec2 x){float r=x.y/1.5,q=x.x/1.7320508-r*.5,t=-q-r;float a=floor(q+.5),b=floor(r+.5),c=floor(t+.5);
  float da=abs(a-q),db=abs(b-r),dc=abs(c-t);if(da>db&&da>dc)a=-b-c;else if(db>dc)b=-a-c;return vec2(a,b);}`;
  const MAL_FS = O.GLSL + HEX + `
varying vec2 vUv;uniform sampler2D uFelder;uniform vec4 uAusschnitt;uniform vec3 uHinten,uLicht;uniform float uKontinent;
// r: Art + 1 (0 = kein Feld), g: Schatten
vec2 feld(vec2 x){vec4 t=texture2D(uFelder,(hexBei(x)+${RASTER / 2}.5)/${RASTER}.);return vec2(floor(t.r*255.+.5),t.g);}
vec3 P(vec2 x){return vec3(x.x,3.,x.y)*.9+uSeed;}
vec3 farbe(vec2 x,float art){return grund(P(x),art);}
void main(){
  lade(0);
  vec2 x=uAusschnitt.xy+vUv*uAusschnitt.zw;
  vec3 p=P(x);
  vec2 v=vec2(fbm(p*1.7+3.),fbm(p*1.7+33.))-.5;
  vec2 e=feld(x),n=feld(x+v*1.1);
  float art=e.x-1.;if(art>.5&&n.x>1.5)art=n.x-1.;
  bool draussen=e.x<.5;
  float schatten=draussen?1.:e.y,ufer=0.,land=0.;
  // Umgebung abtasten: weiche Schattenkante, Uferstreifen, flaches Wasser vor der Küste
  for(int i=0;i<12;i++){float w=float(i)*.5236;vec2 r=vec2(cos(w),sin(w));
    vec2 a=feld(x+r*.3),b=feld(x+v*.5+r*.2);
    schatten+=a.x<.5?1.:a.y;
    if(uKontinent>.5?b.x<1.5:abs(b.x-1.)<.5)ufer+=1.;
    if(draussen&&uKontinent>.5){vec2 k=v*1.6;land+=min(feld(x+k+r*.55).x,1.)*.4+min(feld(x+k+r*1.3).x,1.)*.35+min(feld(x+k+r*2.3).x,1.)*.25;}}
  schatten/=13.;ufer/=12.;land/=12.;
  if(draussen){art=uKontinent>.5?0.:1.;schatten=uKontinent>.5?0.:1.;}
  vec3 c=farbe(x,art);float h0=hB,g0=gl,z0=gz;const float E=.02;
  if(draussen&&uKontinent>.5){
    vec3 tief=aSee>3.5?TIEF:aSee>.5&&aSee<1.5?c*.8:NASS;
    c=mix(mix(tief,c,.35)*.75,mix(c,FLACH,aSee<.5?.6:.15),smoothstep(0.,.75,land));
  }
  farbe(x+vec2(E,0.),art);float hx=hB;farbe(x+vec2(0.,E),art);float hz=hB;
  if(art>.5&&aSee<.5&&aLava<.5){float s=smoothstep(.0,.45,ufer)*(1.-smoothstep(-12.,2.,-aT));c=mix(c,mix(BODEN2,HOCH,.45)*1.12,s*.75);}
  vec3 N=normalize(vec3(-(hx-h0)/E*.55,1.,-(hz-h0)/E*.55));
  float li=max(dot(N,normalize(uLicht)),0.);
  vec3 f=pow(c,vec3(2.2))*(li*1.15+.3);
  if(z0>0.)f+=z0*.2*pow(max(dot(N,normalize(vec3(.3,.8,.45))),0.),60.);
  f+=pow(c,vec3(2.2))*g0*1.4;
  // Unerkundet: Der Boden bleibt verborgen, nur ein dunkler Dunst ist zu sehen
  float m=fbm(p*.8+60.);
  vec3 dunkel=mix(vec3(.007,.010,.022),vec3(.024,.031,.058),smoothstep(.3,.7,m))+pow(F[6],vec3(2.2))*.012;
  f=mix(f,dunkel,smoothstep(.12,.7,schatten));
  // Zum Rand der Karte hin in den Hintergrund auslaufen
  float rand=length(vUv*2.-1.);
  f=mix(f,pow(uHinten,vec3(2.2)),smoothstep(uKontinent>.5?.62:.74,.99,rand));
  gl_FragColor=vec4(pow(clamp(f,0.,1.),vec3(1./2.2)),1.);
}`;
  const KACHEL_VS = `
attribute vec4 rand;varying vec3 vW,vN;varying vec2 vM;varying vec4 vRand;
void main(){vec4 w=modelMatrix*instanceMatrix*vec4(position,1.);vW=w.xyz;vN=normal;vRand=rand;
  vM=vec2(instanceMatrix[3].x,instanceMatrix[3].z);gl_Position=projectionMatrix*viewMatrix*w;}`;
  const KACHEL_FS = `
precision highp float;varying vec3 vW,vN;varying vec2 vM;varying vec4 vRand;
uniform sampler2D uBoden,uKorn;uniform vec4 uAusschnitt;uniform vec3 uHover,uLicht;
vec3 boden(vec2 x){return texture2D(uBoden,(x-uAusschnitt.xy)/uAusschnitt.zw).rgb;}
void main(){
  vec2 d=vW.xz-vM;float r=max(abs(d.x),abs(d.x)*.5+abs(d.y)*.8660254),kante=.8660254-r;
  vec3 c;
  if(vN.y>.5){
    // Feines Korn, damit der Boden auch ganz nah nicht verschwimmt
    float k=texture2D(uKorn,vW.xz*.9).r*.6+texture2D(uKorn,vW.zx*2.7).r*.4;
    c=boden(vW.xz)*(.84+.32*k);
    float px=fwidth(r);
    float linie=1.-smoothstep(px*.4,px*1.4+.012,kante);
    c=mix(c,c*.62+.035,linie*.8);
    if(distance(vM,uHover.xy)<.1&&uHover.z>.5)c=c*1.18+.05;
    // Zustand: leuchtender Rand mit weichem Schein nach innen
    float a=vRand.a;
    c=mix(c,vRand.rgb,a*.13);
    c+=vRand.rgb*a*.45*exp(-kante*9.);
    c=mix(c,mix(vRand.rgb,vec3(1.),.25),a*(1.-smoothstep(.045,.045+px*1.5+.012,kante)));
  }else{
    // Seitenwand: Farbe vom Rand der Kachel, mit Gesteinsschichten
    float s=texture2D(uKorn,vec2((vW.x+vW.z)*.35,vW.y*2.6)).r;
    c=boden(mix(vM,vW.xz,.9))*(.34+.3*s)*(.75+.4*max(dot(normalize(vN),normalize(uLicht)),0.));
  }
  gl_FragColor=vec4(c,1.);
}`;
  const GRUND_VS = 'varying vec2 vX;void main(){vec4 w=modelMatrix*vec4(position,1.);vX=w.xz;gl_Position=projectionMatrix*viewMatrix*w;}';
  const GRUND_FS = 'precision highp float;varying vec2 vX;uniform sampler2D uBoden;uniform vec4 uAusschnitt;void main(){gl_FragColor=vec4(texture2D(uBoden,(vX-uAusschnitt.xy)/uAusschnitt.zw).rgb,1.);}';

  // Kleine, nahtlos wiederholbare Kornstruktur
  function korn(THREE) {
    const n = 256, d = new Uint8Array(n * n * 4), z = (x, y, s) => { const v = Math.sin(x * 127.1 + y * 311.7 + s * 74.7) * 43758.5453; return v - Math.floor(v); };
    for (let y = 0; y < n; y++) for (let x = 0; x < n; x++) {
      let w = 0, staerke = 0.5;
      for (let f = 16; f <= 128; f *= 2) {
        const u = (x / n) * f, v = (y / n) * f, i = Math.floor(u), j = Math.floor(v), a = u - i, b = v - j, i2 = (i + 1) % f, j2 = (j + 1) % f;
        const sa = a * a * (3 - 2 * a), sb = b * b * (3 - 2 * b);
        w += staerke * ((z(i, j, f) * (1 - sa) + z(i2, j, f) * sa) * (1 - sb) + (z(i, j2, f) * (1 - sa) + z(i2, j2, f) * sa) * sb);
        staerke *= 0.62;
      }
      d.fill(Math.min(255, w * 215), (y * n + x) * 4, (y * n + x) * 4 + 3); d[(y * n + x) * 4 + 3] = 255;
    }
    const t = new THREE.DataTexture(d, n, n);
    t.wrapS = t.wrapT = THREE.RepeatWrapping; t.magFilter = THREE.LinearFilter; t.minFilter = THREE.LinearMipmapLinearFilter;
    t.generateMipmaps = true; t.anisotropy = 4; t.needsUpdate = true;
    return t;
  }

  // Ein Boden je Karte. Ablauf: male(…), dann kacheln(…) und umgebung(…) in die Szene hängen, vor jedem Bild backen().
  function erstelle(THREE, renderer) {
    const felder = new Uint8Array(RASTER * RASTER * 4), nachschlag = new THREE.DataTexture(felder, RASTER, RASTER);
    const licht = new THREE.Vector3(...O.LICHT), ausschnitt = new THREE.Vector4(-1, -1, 2, 2);
    const mu = { ...O.uniforms(THREE), uFelder: { value: nachschlag }, uAusschnitt: { value: ausschnitt }, uLicht: { value: licht },
      uHinten: { value: new THREE.Vector3(...HINTERGRUND) }, uKontinent: { value: 0 } };
    const malen = new THREE.ShaderMaterial({ uniforms: mu, vertexShader: O.BACK_VS, fragmentShader: MAL_FS, depthTest: false });
    const au = { uBoden: { value: null }, uKorn: { value: korn(THREE) }, uAusschnitt: { value: ausschnitt }, uHover: { value: new THREE.Vector3() }, uLicht: { value: licht } };
    const kachelMaterial = new THREE.ShaderMaterial({ uniforms: au, vertexShader: KACHEL_VS, fragmentShader: KACHEL_FS });
    const grundMaterial = new THREE.ShaderMaterial({ uniforms: au, vertexShader: GRUND_VS, fragmentShader: GRUND_FS });
    let ziel = null, kennung = '', offen = false, mitte = [0, 0];

    // liste: [{ q, r, gelaende, schatten }], boden: { steckbrief, zone, saat }, kontinent: true/false
    function male(liste, boden, kontinent) {
      const aussehen = O.aussehen(boden.steckbrief, boden.zone), neu = JSON.stringify([liste, aussehen, boden.saat, kontinent]);
      if (neu === kennung) return;
      kennung = neu;
      felder.fill(0);
      let x0 = Infinity, x1 = -Infinity, z0 = Infinity, z1 = -Infinity;
      liste.forEach((f) => {
        const x = WURZEL3 * (f.q + f.r / 2), z = 1.5 * f.r, i = ((f.r + RASTER / 2) * RASTER + f.q + RASTER / 2) * 4;
        x0 = Math.min(x0, x); x1 = Math.max(x1, x); z0 = Math.min(z0, z); z1 = Math.max(z1, z);
        const art = ART[f.gelaende];
        felder[i] = (art === undefined ? 1 : art) + 1; felder[i + 1] = f.schatten ? 255 : 0; felder[i + 3] = 255;
      });
      nachschlag.needsUpdate = true;
      mitte = [(x0 + x1) / 2, (z0 + z1) / 2];
      const halb = Math.max(...liste.map((f) => Math.hypot(WURZEL3 * (f.q + f.r / 2) - mitte[0], 1.5 * f.r - mitte[1]))) + (kontinent ? 6 : 5);
      ausschnitt.set(mitte[0] - halb, mitte[1] - halb, 2 * halb, 2 * halb);
      O.setze(mu, [aussehen], boden.saat || 0);
      mu.uKontinent.value = kontinent ? 1 : 0;
      offen = true;
    }
    // Erst direkt vor dem nächsten Bild malen: So kostet mehrmaliges Neuzeichnen hintereinander nur eine Textur
    function backen() {
      if (!offen) return;
      offen = false;
      ziel = O.backe(THREE, renderer, ziel, O.groesse.karte, O.groesse.karte, malen);
      au.uBoden.value = ziel.texture;
    }
    // liste: [{ q, r, x, z, oben, hoehe, rand: [r, g, b, Stärke] oder null }]; jede Kachel bekommt ihre Daten über instanceId
    function kacheln(liste) {
      const form = new THREE.CylinderGeometry(1, 1, 1, 6), m = new THREE.InstancedMesh(form, kachelMaterial, liste.length);
      const o = new THREE.Object3D(), rand = new Float32Array(liste.length * 4);
      liste.forEach((k, i) => {
        o.position.set(k.x, k.oben - k.hoehe / 2, k.z); o.scale.set(1, k.hoehe, 1); o.updateMatrix(); m.setMatrixAt(i, o.matrix);
        if (k.rand) rand.set(k.rand, i * 4);
      });
      form.setAttribute('rand', new THREE.InstancedBufferAttribute(rand, 4));
      m.userData = { kacheln: liste };
      return m;
    }
    // Fläche unter und neben den Kacheln: Meer um den Kontinent, dunkles Umland um die Siedlung
    function umgebung(y) {
      const m = new THREE.Mesh(new THREE.PlaneGeometry(ausschnitt.z, ausschnitt.w), grundMaterial);
      m.rotation.x = -Math.PI / 2; m.position.set(mitte[0], y, mitte[1]);
      m.userData = { umgebung: true };
      return m;
    }
    return { male, backen, kacheln, umgebung, material: [kachelMaterial, grundMaterial], hover: (x, z) => au.uHover.value.set(x || 0, z || 0, x === undefined ? 0 : 1) };
  }

  // ---------- Bewuchs und Berge auf dem Kontinent ----------
  const z01 = (a, b, c) => { const x = Math.sin(a * 127.1 + b * 311.7 + c * 74.7) * 43758.5453; return x - Math.floor(x); };
  // Berg: kantiger Kegel mit unregelmäßigen Graten, Spitze bei y = 1
  function bergForm(THREE) {
    const g = new THREE.ConeGeometry(1, 1, 9, 5).toNonIndexed(), p = g.attributes.position;
    for (let i = 0; i < p.count; i++) {
      const x = p.getX(i), y = p.getY(i) + 0.5, z = p.getZ(i), w = Math.round((Math.atan2(z, x) / Math.PI) * 4.5 + 9) % 9, e = Math.round(y * 5);
      const f = y > 0.99 ? 0 : (0.78 + 0.5 * z01(w, e, 1)) * (w % 2 ? 1.12 : 0.86);
      p.setXYZ(i, x * f, Math.max(0, y + (y > 0.05 && y < 0.95 ? (z01(w, e, 2) - 0.5) * 0.16 : 0)), z * f);
    }
    g.computeVertexNormals();
    return g;
  }
  const verschoben = (g, y) => { g.translate(0, y, 0); return g; };
  function zusammen(THREE, teile) {
    const alle = teile.map((g) => (g.index ? g.toNonIndexed() : g)), n = alle.reduce((s, g) => s + g.attributes.position.count, 0);
    const pos = new Float32Array(n * 3), nor = new Float32Array(n * 3); let o = 0;
    alle.forEach((g) => { pos.set(g.attributes.position.array, o); nor.set(g.attributes.normal.array, o); o += g.attributes.position.array.length; });
    const g = new THREE.BufferGeometry();
    g.setAttribute('position', new THREE.BufferAttribute(pos, 3)); g.setAttribute('normal', new THREE.BufferAttribute(nor, 3));
    return g;
  }
  // Formen, alle mit dem Fuß bei y = 0 und Höhe 1
  const FORMEN = {
    berg: bergForm,
    nadelbaum: (T) => zusammen(T, [verschoben(new T.CylinderGeometry(0.07, 0.09, 0.25, 5), 0.12), verschoben(new T.ConeGeometry(0.42, 0.5, 7), 0.4), verschoben(new T.ConeGeometry(0.33, 0.42, 7), 0.62), verschoben(new T.ConeGeometry(0.21, 0.34, 7), 0.83)]),
    laubbaum: (T) => zusammen(T, [verschoben(new T.CylinderGeometry(0.06, 0.09, 0.45, 5), 0.22), verschoben(new T.IcosahedronGeometry(0.34, 1), 0.64), new T.IcosahedronGeometry(0.24, 1).translate(0.2, 0.52, 0.08), new T.IcosahedronGeometry(0.22, 1).translate(-0.16, 0.55, -0.14)]),
    nadel: (T) => zusammen(T, [verschoben(new T.CylinderGeometry(0, 0.24, 1, 5), 0.5), new T.CylinderGeometry(0, 0.15, 0.6, 5).rotateZ(-0.35).translate(0.2, 0.26, 0.05)]),
    saeule: (T) => zusammen(T, [verschoben(new T.CylinderGeometry(0.24, 0.26, 1, 6), 0.5), new T.CylinderGeometry(0.2, 0.22, 0.65, 6).translate(0.38, 0.32, 0.1), new T.CylinderGeometry(0.18, 0.2, 0.4, 6).translate(0.12, 0.2, 0.38)]),
    brocken: (T) => new T.DodecahedronGeometry(0.5, 0).scale(1, 0.8, 1).translate(0, 0.3, 0)
  };
  // Was auf welchem Planeten im „Wald“ steht (Jans Tabelle): [Form, Farbe hell, Farbe dunkel, Größe, Anzahl]
  function waldArt(a) {
    if (a.lava) return [['saeule', '#4a3f42', '#2a2427', 0.42, 6]];
    if (a.eis) return [['nadel', a.f[3], a.f[1], 0.62, 7]];
    if (a.leben > 0.3 && a.zone === 'tropisch') return [['laubbaum', '#3f8a35', '#1f5f2a', 0.62, 11]];
    if (a.leben > 0.3) return [['nadelbaum', '#35683a', '#1f4a30', 0.58, 7], ['laubbaum', '#5d8a3c', '#3b6b30', 0.46, 5]];
    if (a.leben > 0.05) return [['laubbaum', '#8d9450', '#66743a', 0.3, 6], ['brocken', a.f[2], a.f[1], 0.2, 3]];
    if (a.schnee && a.wasser > 0.2 && a.t > -45 && a.krater < 0.3) return [['nadelbaum', '#8fa9a4', '#52756c', 0.55, 9]];
    return a.duenen ? [['nadel', a.f[2], a.f[1], 0.55, 6]] : [['brocken', a.f[3], a.f[1], 0.3, 9]];
  }

  // liste: [{ q, r, x, z, oben, gelaende, frei }], frei = Mitte der Kachel für ein Symbol freihalten
  function bewuchs(THREE, liste, boden) {
    const a = O.aussehen(boden.steckbrief, boden.zone), toepfe = {}, c1 = new THREE.Color(), c2 = new THREE.Color();
    const stelle = (form, x, y, z, breite, hoehe, w, farbe) => (toepfe[form] = toepfe[form] || []).push({ x, y, z, breite, hoehe, w, farbe });
    const art = waldArt(a), schneit = a.schnee && !a.eis && a.wasser > 0.1;
    liste.forEach((f) => {
      const zz = (i, k) => z01(f.q * 3.1 + i, f.r * 7.7 + k, (boden.saat || 0) % 89);
      if (f.gelaende === 'Wald') {
        let nr = 0;
        art.forEach(([form, hell, dunkel, gr, anzahl]) => {
          for (let i = 0; i < anzahl; i++, nr++) {
            // Goldener Winkel: gleichmäßig verteilt, ohne Muster
            const w = nr * 2.39996 + zz(1, 2) * 6, e = Math.sqrt((nr + 0.6) / 12) * 0.74, s = gr * (0.75 + 0.5 * zz(nr, 3));
            if (f.frei && e < 0.32) continue;
            stelle(form, f.x + Math.cos(w) * e, f.oben - 0.01, f.z + Math.sin(w) * e, s, s, zz(nr, 4) * 6, c1.set(hell).lerp(c2.set(dunkel), zz(nr, 5)).getHex());
          }
        });
      }
      if (f.gelaende === 'Gebirge') {
        const n = 3, dreh = zz(9, 1) * 6;
        for (let i = 0; i < n; i++) {
          const w = dreh + (i * 6.283) / n, e = f.frei ? 0.5 : i ? 0.36 : 0.12, h = (i && !f.frei ? 0.5 : f.frei ? 0.42 : 0.95) * (0.85 + 0.3 * zz(i, 6)), b = i && !f.frei ? 0.34 : f.frei ? 0.28 : 0.5;
          stelle('berg', f.x + Math.cos(w) * e, f.oben - 0.02, f.z + Math.sin(w) * e, b, h, zz(i, 7) * 6, c1.set(a.f[1]).lerp(c2.set(a.f[3]), 0.35 + 0.4 * zz(i, 8)).getHex());
        }
      }
    });
    return Object.entries(toepfe).map(([form, teile]) => {
      const g = FORMEN[form](THREE), m = new THREE.InstancedMesh(g, new THREE.MeshLambertMaterial({ flatShading: form !== 'laubbaum' }), teile.length);
      const o = new THREE.Object3D(), farbe = new THREE.Color();
      if (form === 'berg' || form === 'nadelbaum' || form === 'laubbaum') faerben(THREE, g, m.material, form, a, schneit);
      teile.forEach((t, i) => {
        o.position.set(t.x, t.y, t.z); o.scale.set(t.breite, t.hoehe, t.breite); o.rotation.y = t.w; o.updateMatrix();
        m.setMatrixAt(i, o.matrix); m.setColorAt(i, farbe.setHex(t.farbe));
      });
      m.userData = { deko: true };
      return m;
    });
  }
  // Schnee auf Gipfeln, glühende Vulkanspitzen, dunklere Stämme: als Farbe der Eckpunkte
  function faerben(THREE, g, material, form, a, schneit) {
    const p = g.attributes.position, farbe = new Float32Array(p.count * 3);
    for (let i = 0; i < p.count; i += 3) {
      const y = (p.getY(i) + p.getY(i + 1) + p.getY(i + 2)) / 3, oben = Math.max(p.getY(i), p.getY(i + 1), p.getY(i + 2));
      let f = [0.75 + 0.35 * y, 0.75 + 0.35 * y, 0.75 + 0.35 * y];
      if (form === 'berg' && schneit && y > (a.t < 0 ? 0.25 : a.t < 22 ? 0.58 : 0.75) + 0.12 * z01(i, 3, 5)) f = [4.4, 4.8, 5.4];
      if (form === 'berg' && a.lava && y > 0.72) f = [6, 1.6, 0.4];
      if (form !== 'berg') { const stamm = oben < (form === 'laubbaum' ? 0.46 : 0.27) && Math.hypot(p.getX(i), p.getZ(i)) < 0.12; if (stamm) f = [0.9, 0.5, 0.4]; else if (a.t < -5 && y > 0.45) f = [3.4, 3.6, 3.9]; }
      for (let k = 0; k < 3; k++) farbe.set(f, (i + k) * 3);
    }
    g.setAttribute('color', new THREE.BufferAttribute(farbe, 3));
    material.vertexColors = true;
  }

  window.Kachelboden = { erstelle, bewuchs };
})();
