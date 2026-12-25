// Kachelboden: zeichnet den Boden unter der isometrischen Karte (src/karte.js), für Siedlung und Kontinent.
// Der Boden wird einmal als Textur gemalt (von oben, Muster aus src/oberflaeche.js) und läuft ohne Kanten über
// die Kacheln. Beim Drehen und Zoomen wird die fertige Textur nur noch angezeigt. Neu gemalt wird, wenn sich
// Gelände, erkundete Felder oder der Planet ändern. Alle Kacheln zusammen sind ein einziges 3D-Objekt.
// Rohstoffvorkommen (Wasser, Öl, Erzadern …) sind im Boden zu sehen, dazu kleine Brocken und Kristalle (brocken).
// Unerkundete Felder liegen im Schatten; was der Zustand einer Kachel ist, zeigt ein leuchtender Rand.
(function () {
  'use strict';

  const O = window.Oberflaeche, WURZEL3 = Math.sqrt(3);
  const ART = { See: 0, Ebene: 1, Wald: 2, 'Hügel': 3, Gebirge: 4 };
  // Nummer im Blaukanal der Nachschlage-Textur, siehe lager() im Muster unten
  const VORKOMMEN = { Ferrit: 1, Quarzit: 2, Gestein: 3, Kohle: 4, Wasser: 5, Gas: 6, 'Öl': 7, 'Seltene Erden': 8 };
  const RASTER = 64;                      // Felder je Richtung in der Nachschlage-Textur
  const HINTERGRUND = [11 / 255, 16 / 255, 32 / 255];

  // Weltpunkt → Sechseck, passend zu weltPunkt() in src/karte.js
  const HEX = `
vec2 hexBei(vec2 x){float r=x.y/1.5,q=x.x/1.7320508-r*.5,t=-q-r;float a=floor(q+.5),b=floor(r+.5),c=floor(t+.5);
  float da=abs(a-q),db=abs(b-r),dc=abs(c-t);if(da>db&&da>dc)a=-b-c;else if(db>dc)b=-a-c;return vec2(a,b);}`;
  const MAL_FS = O.GLSL + HEX + `
varying vec2 vUv;uniform sampler2D uFelder;uniform vec4 uAusschnitt;uniform vec3 uHinten,uLicht;uniform float uKontinent;
// r: Art + 1 (0 = kein Feld), g: Schatten, b: Vorkommen (0 = keins)
// texelFetch statt texture2D: In Schleifen kommen manche Grafiktreiber mit texture2D nicht zurecht
vec4 eintrag(vec2 h){ivec2 i=ivec2(h)+${RASTER / 2};return i.x<0||i.y<0||i.x>=${RASTER}||i.y>=${RASTER}?vec4(0.):texelFetch(uFelder,i,0);}
vec2 feld(vec2 x){vec4 t=eintrag(hexBei(x));return vec2(floor(t.r*255.+.5),t.g);}
vec3 P(vec2 x){return vec3(x.x,3.,x.y)*.9+uSeed;}
// Vorkommen im Boden: bleibt innerhalb seiner Kachel, damit klar ist, welche gemeint ist
vec3 lager(vec2 x,vec3 c){
  vec2 h=hexBei(x);float t=floor(eintrag(h).b*255.+.5);
  if(t<.5)return c;
  vec2 d=x-vec2(1.7320508*(h.x+h.y*.5),1.5*h.y);
  vec3 p=P(x)+vec3(h.x,0.,h.y)*3.1;
  float n=fbm(p*1.9),f=fbm(p*6.5+9.),l=length(d)+(n-.5)*.75,M=1.-smoothstep(.52,.74,l);
  if(length(d)>.86)return c;
  // Zellen nur einmal rechnen, je nach Rohstoff in anderer Größe (Ferrit, Kohle und Öl brauchen keine)
  vec3 z=vec3(0.);
  if(t>1.5&&t<3.5||t>4.5&&t<6.5||t>7.5)z=zellen(p*(t<2.5?4.6:t<3.5?3.1:t<5.5?(aT>=100.?3.4:1.9):t<6.5?2.2:2.3)+(t>7.5?(f-.5)*.5:0.));
  if(t<1.5){ // Ferrit: rostrote Erde mit Erzadern
    float a=smoothstep(.5,.74,grat(p*1.5));
    c=mix(c,mix(vec3(.36,.15,.09),vec3(.56,.25,.14),f),M*.85);
    c=mix(c,vec3(.86,.45,.27),M*a*.85);hB+=M*a*.13;gz=max(gz*(1.-M),M*a*.35);
  }else if(t<2.5){ // Quarzit: helle, kantige Kristallflächen
    float k=M*smoothstep(.03,.1,z.y);
    c=mix(c,vec3(.5,.44,.6),M*.7);c=mix(c,mix(vec3(.68,.6,.86),vec3(.98,.96,1.),z.z),k);hB+=k*(.05+.12*z.z);gz=max(gz*(1.-M),k*.5);
  }else if(t<3.5){ // Gestein: Geröllfeld aus grauen Blöcken
    float k=M*smoothstep(.05,.17,z.y);
    c=mix(c,vec3(.3,.29,.28),M*.75);c=mix(c,mix(vec3(.46,.46,.48),vec3(.76,.75,.73),z.z)*(.8+.4*f),k);hB+=k*(.24-.16*z.x);
  }else if(t<4.5){ // Kohle: schwarze Flöze in dunkler Erde
    float s=sin((p.x*.8+p.z*.6)*13.+n*11.);
    c=mix(c,vec3(.3,.26,.23),M*.85);float k=M*smoothstep(-.35,.15,s);
    c=mix(c,mix(vec3(.05,.05,.06),vec3(.27,.27,.31),smoothstep(.42,.66,f)),k);hB+=k*.05+M*f*.08;gz=max(gz*(1.-M),k*smoothstep(.5,.7,f)*.5);
  }else if(t<5.5){ // Wasser: Teich, je nach Temperatur offen, zugefroren oder als Salzkruste
    float w=1.-smoothstep(.54,.57,l),u=1.-smoothstep(.57,.76,l);
    if(aT>=100.){float r=1.-smoothstep(0.,.07,z.y);c=mix(c,mix(vec3(.86,.9,.9),vec3(.5,.66,.68),r),u);hB-=u*r*.05;}
    else if(aT<-5.){float r=1.-smoothstep(0.,.05,z.y);c=mix(c,vec3(.86,.92,.96),u*.8);c=mix(c,mix(vec3(.5,.77,.9),vec3(.24,.5,.68),r),w);hB=mix(hB,-r*.04,w);gz=max(gz,w*.5);}
    else{c=mix(c,mix(vec3(.62,.54,.36),vec3(.34,.46,.24),f),u*.75);
      c=mix(c,mix(vec3(.24,.66,.72),vec3(.05,.27,.5),smoothstep(.56,.2,l)),w);hB=mix(hB,-.03+fbm(p*4.)*.05,w);gz=max(gz,w);}
  }else if(t<6.5){ // Gas: schwefelgelbe Kruste mit Austrittslöchern
    float a=.27+.12*z.z,k=M*(1.-smoothstep(a*.55,a*.75,z.x)),r=M*smoothstep(a*2.1,a,z.x);
    c=mix(c,mix(vec3(.45,.44,.24),vec3(.62,.6,.34),f),M*.8);c=mix(c,vec3(.86,.82,.45),r);c=mix(c,vec3(.12,.3,.14),k);
    hB+=(r-k*1.6)*.1;gl=max(gl*(1.-M),k*1.6);
  }else if(t<7.5){ // Öl: schwarze, schillernde Lachen in verfärbter Erde
    float o=smoothstep(.0,.035,fbm(p*2.3+50.)-.36-smoothstep(.2,.8,length(d))*.24);
    c=mix(c,vec3(.34,.24,.13),M*.85);
    vec3 s=.5+.5*cos(6.283*(n*3.+f*.5)+vec3(0.,2.1,4.2));
    c=mix(c,vec3(.03,.028,.035)+s*.24*smoothstep(.4,.7,f),o);hB=mix(hB,f*.02,o);gz=max(gz*(1.-M),o);
  }else{ // Seltene Erden: dunkler Fels, durchzogen von leuchtenden Adern
    float r=M*(1.-smoothstep(.02,.1,z.y));
    c=mix(c,mix(vec3(.2,.13,.25),vec3(.36,.24,.42),f),M*.9);
    c=mix(c,mix(vec3(.95,.42,.9),vec3(.5,.75,1.),smoothstep(.42,.62,n)),r);hB+=M*z.y*.12;gl=max(gl*(1.-M),r*.9);
  }
  return c;
}
vec3 farbe(vec2 x,float art){return lager(x,grund(P(x),art));}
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
  vec3 c=farbe(x,art);float g0=gl,z0=gz;
  if(draussen&&uKontinent>.5){
    vec3 tief=aSee>3.5?TIEF:aSee>.5&&aSee<1.5?c*.8:NASS;
    c=mix(mix(tief,c,.35)*.75,mix(c,FLACH,aSee<.5?.6:.15),smoothstep(0.,.75,land));
  }
  // Neigung aus den Nachbarpunkten; an der Grenze zweier Geländearten springt die Höhe, dort bleibt es flach
  vec2 neigung=vec2(dFdx(hB)/dFdx(x.x),dFdy(hB)/dFdy(x.y));if(fwidth(art)>.01)neigung=vec2(0.);neigung=clamp(neigung,-1.6,1.6);
  if(art>.5&&aSee<.5&&aLava<.5){float s=smoothstep(.0,.45,ufer)*(1.-smoothstep(-12.,2.,-aT));c=mix(c,mix(BODEN2,HOCH,.45)*1.12,s*.75);}
  vec3 N=normalize(vec3(-neigung.x*.55,1.,-neigung.y*.55));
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

  // Ein Boden je Karte. Ablauf: male(…), dann kacheln(…) und umgebung(…) in die Szene hängen, in jedem Bild schritt():
  // true = der Boden sieht jetzt anders aus, Karte neu zeichnen.
  function erstelle(THREE, renderer) {
    const felder = new Uint8Array(RASTER * RASTER * 4), nachschlag = new THREE.DataTexture(felder, RASTER, RASTER);
    const licht = new THREE.Vector3(...O.LICHT), ausschnitt = new THREE.Vector4(-1, -1, 2, 2);
    const mu = { ...O.uniforms(THREE), uFelder: { value: nachschlag }, uAusschnitt: { value: ausschnitt }, uLicht: { value: licht },
      uHinten: { value: new THREE.Vector3(...HINTERGRUND) }, uKontinent: { value: 0 } };
    const malen = new THREE.ShaderMaterial({ uniforms: mu, vertexShader: O.BACK_VS, fragmentShader: MAL_FS, depthTest: false });
    // Schlichte Fläche, bis der Boden gemalt ist oder falls die Grafikkarte die Muster nicht schafft
    const schlicht = new THREE.DataTexture(new Uint8Array([44, 50, 66, 255]), 1, 1); schlicht.needsUpdate = true;
    const au = { uBoden: { value: schlicht }, uKorn: { value: korn(THREE) }, uAusschnitt: { value: ausschnitt }, uHover: { value: new THREE.Vector3() }, uLicht: { value: licht } };
    const kachelMaterial = new THREE.ShaderMaterial({ uniforms: au, vertexShader: KACHEL_VS, fragmentShader: KACHEL_FS });
    const grundMaterial = new THREE.ShaderMaterial({ uniforms: au, vertexShader: GRUND_VS, fragmentShader: GRUND_FS });
    let kennung = '', rahmen = '', mitte = [0, 0], letzte = null;
    const auftrag = { material: malen, breite: O.groesse.karte, hoehe: O.groesse.karte, vorher: () => {}, pruefen: true, fertig: (t) => { au.uBoden.value = t; } };
    const ofen = O.ofen(THREE, renderer, ersatz);
    // Notlösung ohne Muster: jede Kachel in der Grundfarbe ihres Geländes
    function ersatz() {
      const n = 512, d = new Uint8Array(n * n * 4), a = letzte.aussehen, f = a.f.map(O.rgb), bewachsen = a.leben > 0.3;
      const farbe = [f[5], bewachsen ? f[8] : f[2], bewachsen ? f[10] : f[1], bewachsen ? f[9] : f[2], f[3]];
      for (let i = 0; i < n * n; i++) {
        const x = ausschnitt.x + (((i % n) + 0.5) / n) * ausschnitt.z, z = ausschnitt.y + ((Math.floor(i / n) + 0.5) / n) * ausschnitt.w;
        const r = z / 1.5, q = x / WURZEL3 - r / 2; let a = Math.round(q), b = Math.round(r); const c = Math.round(-q - r);
        const da = Math.abs(a - q), db = Math.abs(b - r), dc = Math.abs(c + q + r);
        if (da > db && da > dc) a = -b - c; else if (db > dc) b = -a - c;
        const j = ((b + RASTER / 2) * RASTER + a + RASTER / 2) * 4, da2 = Math.abs(a) < 32 && Math.abs(b) < 32 && felder[j];
        const v = da2 ? (felder[j + 1] ? [0.1, 0.12, 0.17] : farbe[felder[j] - 1]) : letzte.kontinent ? f[4] : HINTERGRUND;
        d.set([v[0] * 255, v[1] * 255, v[2] * 255, 255], i * 4);
      }
      const t = new THREE.DataTexture(d, n, n); t.magFilter = t.minFilter = THREE.LinearFilter; t.needsUpdate = true;
      au.uBoden.value = t;
    }

    // liste: [{ q, r, gelaende, schatten, vorkommen }], boden: { steckbrief, zone, saat }, kontinent: true/false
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
        felder[i] = (art === undefined ? 1 : art) + 1; felder[i + 1] = f.schatten ? 255 : 0;
        felder[i + 2] = f.schatten ? 0 : VORKOMMEN[f.vorkommen] || 0; felder[i + 3] = 255;
      });
      nachschlag.needsUpdate = true;
      mitte = [(x0 + x1) / 2, (z0 + z1) / 2];
      const halb = Math.max(...liste.map((f) => Math.hypot(WURZEL3 * (f.q + f.r / 2) - mitte[0], 1.5 * f.r - mitte[1]))) + (kontinent ? 6 : 5);
      ausschnitt.set(mitte[0] - halb, mitte[1] - halb, 2 * halb, 2 * halb);
      O.setze(mu, [aussehen], boden.saat || 0);
      O.schalte(malen, [aussehen]);
      mu.uKontinent.value = kontinent ? 1 : 0;
      letzte = { aussehen, kontinent };
      // Neuer Ausschnitt oder Planet: Der alte Boden passt nicht mehr. Sonst bleibt er stehen, bis der neue fertig ist.
      const neuerRahmen = JSON.stringify([ausschnitt.toArray(), aussehen, boden.saat]);
      if (neuerRahmen !== rahmen) { rahmen = neuerRahmen; au.uBoden.value = schlicht; auftrag.grob = true; }
      ofen.male([auftrag]);
    }
    // Die Grafikkarte wurde zurückgesetzt, die gemalte Textur ist weg. Ab jetzt sparsamer malen.
    function nochmal() { kennung = rahmen = ''; auftrag.breite = auftrag.hoehe = O.groesse.karte / 2; }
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
    return { male, nochmal, schritt: ofen.schritt, kacheln, umgebung, material: [kachelMaterial, grundMaterial], hover: (x, z) => au.uHover.value.set(x || 0, z || 0, x === undefined ? 0 : 1) };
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
    kristall: (T) => zusammen(T, [verschoben(new T.CylinderGeometry(0.16, 0.2, 0.7, 6), 0.35), verschoben(new T.ConeGeometry(0.16, 0.3, 6), 0.85),
      new T.ConeGeometry(0.13, 0.75, 6).rotateZ(-0.5).translate(0.24, 0.3, 0.04), new T.ConeGeometry(0.12, 0.6, 6).rotateX(0.55).translate(-0.06, 0.24, 0.22)]),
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
            if (e < (f.vorkommen ? 0.55 : f.frei ? 0.32 : 0)) continue;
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
  // Kleine Brocken und Kristalle auf Vorkommen: [Form, Farbe hell, Farbe dunkel, Größe, Eigenleuchten]
  const LAGER = {
    Ferrit: ['brocken', '#c46a44', '#7a3520', 0.17, 0], Quarzit: ['kristall', '#f4efff', '#b9a3e3', 0.27, 0.25], Gestein: ['brocken', '#b9b7b2', '#77777c', 0.22, 0],
    Kohle: ['brocken', '#34343c', '#15151a', 0.18, 0], 'Seltene Erden': ['kristall', '#f0a6f2', '#9a5fd0', 0.25, 0.45]
  };
  // liste: [{ q, r, x, z, oben, vorkommen }]. Sie liegen in den Ecken der Kachel: Dort stören sie weder Gebäude noch Wege.
  function brocken(THREE, liste, zufall) {
    const o = new THREE.Object3D(), hell = new THREE.Color(), dunkel = new THREE.Color();
    return Object.entries(LAGER).map(([rohstoff, [form, c1, c2, groesse, leuchten]]) => {
      const teile = [];
      liste.filter((f) => f.vorkommen === rohstoff).forEach((f) => {
        const zz = (i, k) => z01(f.q * 5.3 + i, f.r * 9.1 + k, (zufall || 0) % 83);
        for (let ecke = 0; ecke < 5; ecke++) {        // die sechste Ecke gehört dem Kürzel (Karte: vorkommenMarke)
          for (let i = 0; i < 2; i++) {
            const nr = ecke * 2 + i, w = -Math.PI / 6 + (ecke * Math.PI) / 3 + (zz(nr, 1) - 0.5) * 0.34, e = 0.62 + 0.15 * zz(nr, 2);
            if (zz(nr, 3) < 0.25) continue;
            teile.push({ x: f.x + Math.cos(w) * e, y: f.oben - 0.01, z: f.z + Math.sin(w) * e, s: groesse * (0.55 + 0.65 * zz(nr, 4)), w: zz(nr, 5) * 6, misch: zz(nr, 6) });
          }
        }
      });
      if (!teile.length) return null;
      const m = new THREE.InstancedMesh(FORMEN[form](THREE), new THREE.MeshLambertMaterial({ flatShading: true, emissive: leuchten ? c2 : '#000000', emissiveIntensity: leuchten }), teile.length);
      teile.forEach((t, i) => {
        o.position.set(t.x, t.y, t.z); o.scale.setScalar(t.s); o.rotation.y = t.w; o.updateMatrix();
        m.setMatrixAt(i, o.matrix); m.setColorAt(i, hell.set(c1).lerp(dunkel.set(c2), t.misch));
      });
      m.userData = { deko: true };
      return m;
    }).filter(Boolean);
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

  window.Kachelboden = { erstelle, bewuchs, brocken };
})();
