// Oberflächen: wie der Boden eines Planeten aussieht. Gemeinsame Grundlage für die Siedlung und den
// Kontinent (src/karte.js) und die Kugel (src/globus.js), nach Jans Entwurf „Planetenoberflächen“.
//   aussehen(steckbrief, zone)  Steckbrief und Klimazone → Farben und Stärke der Muster
//   saat(text)                  Zufallszahl fürs Aussehen aus einem Text (nie der Welt-Seed, der bleibt auf dem Server)
//   GLSL, uniforms, setze       Muster für die Grafikkarte
//   ofen(…)                     malt Texturen über mehrere Bilder verteilt, danach werden sie nur noch angezeigt
// Das Licht kommt immer aus derselben Richtung (LICHT), damit späterer Schattenwurf dazu passt.
(function () {
  'use strict';

  const LICHT = [6, 12, 4];
  const klemme = (x, a = 0, b = 1) => Math.min(b, Math.max(a, x));

  // Klimazonen eines Planeten, nur fürs Aussehen: Temperatur, Wasser und Bewuchs im Vergleich zum Mittel
  const ZONEN = {
    tropisch: { grad: 13, leben: 1.15 }, trocken: { grad: 17, wasser: 0.1, leben: 0.16 },
    'gemäßigt': { grad: 0 }, arktisch: { grad: -35 }
  };
  // Bewuchs: Wiese hell und dunkel, Wald hell und dunkel
  const BEWUCHS = {
    tropisch: ['#6c8f3f', '#32693a', '#2c6a2c', '#124522'], trocken: ['#a39a55', '#7f8443', '#6d7a3c', '#4d5c2e'],
    'gemäßigt': ['#7f8d50', '#54743f', '#35592f', '#1f3d25'], arktisch: ['#8b9a78', '#6c8268', '#4d6b57', '#2f4c40']
  };

  function temperatur(s) {
    if (s.temperatur != null) return +s.temperatur;
    return 255 * Math.pow(s.einstrahlung, 0.25) - 273 + (s.treibhaus != null ? +s.treibhaus : 33 * Math.pow(s.druck, 0.57));
  }

  // Farben: [tief, Boden 1, Boden 2, hoch, flüssig tief, flüssig flach, Luft, Wolke, dazu 4 × Bewuchs]
  function farben(s, t, w) {
    const p = s.druck;
    if (s.material === 'Gas') return t < -170 ? ['#274b8f', '#3f74b8', '#79add6', '#c9e2ec', '#274b8f', '#79add6', '#8fc4ee', '#e4f1f5']
      : ['#7d4f38', '#b98560', '#dcc09a', '#f1e4cb', '#7d4f38', '#dcc09a', '#e8cfa8', '#f6ecd8'];
    if (t > 700) return ['#120e10', '#2a2224', '#40332f', '#5e4a42', '#c92f08', '#ffb238', '#ff8a4a', '#6b4a40'];
    if (s.material === 'Eis') return p > 0.8 ? ['#6b4a2a', '#a87a42', '#c79a5c', '#e2c48c', '#1d2430', '#3a4652', '#e0a04c', '#e6b264']
      : ['#6f9ab3', '#a9c8d6', '#d5e5ea', '#f4f9fa', '#4d8199', '#a8d0dc', '#a8d4ec', '#ffffff'];
    if (p > 10) return ['#6b3a1e', '#9c5a2a', '#c07a38', '#dea25a', '#5a3018', '#b87838', '#f0c878', '#f0d79a'];
    if (w >= 20 && t < 100) return ['#7a6a48', '#a08a5a', '#8c7450', '#8d8782', '#123f6b', '#3591a8', '#7ab8f0', '#ffffff'];
    // Trockene Gegend auf einem Planeten mit Meeren: heller Sand statt roter Staub
    if (s.wasser >= 20 && t < 100) return ['#94703f', '#c59d62', '#dcbc80', '#b08a5e', '#123f6b', '#3591a8', '#7ab8f0', '#ffffff'];
    if (p >= 0.003) return ['#7c3f28', '#b4613a', '#d08a56', '#dcae80', '#8a4a30', '#e4cda8', '#e8b48c', '#f2dcc4'];
    if (t > 60) return ['#4e4540', '#7a6c62', '#998a7c', '#bcaf9f', '#3c3430', '#a59a8c', '#ffffff', '#ffffff'];
    return ['#4a4a50', '#74747a', '#94939a', '#bab9be', '#3a3a40', '#c8c7cc', '#ffffff', '#ffffff'];
  }

  function aussehen(s, zone) {
    const z = ZONEN[zone] || {}, t = temperatur(s) + (z.grad || 0), w = s.wasser * (z.wasser == null ? 1 : z.wasser);
    const p = +s.druck, gas = s.material === 'Gas', eis = s.material === 'Eis', lava = !gas && t > 700, waerme = s.waerme == null ? 1 : +s.waerme;
    return {
      f: farben(s, t, w).concat(BEWUCHS[zone] || BEWUCHS['gemäßigt']), zone, t, wasser: w / 100, gas: gas ? 1 : 0, lava: lava ? 1 : 0, eis: eis ? 1 : 0,
      krater: gas || lava ? 0 : (p <= 0 ? 1 : klemme((-Math.log10(p) - 1) / 2)) * klemme(1.25 - waerme * 0.6, 0.1),
      risse: gas ? 0 : eis ? 0.8 : lava ? 1 : 0,
      duenen: !gas && !eis && !lava && w < 20 && p >= 0.003 ? 1 : 0,
      leben: s.luft === 'atembar' && t > -12 && t < 48 && w > 5 && !gas && !eis ? klemme(klemme((t + 12) / 12) * klemme((48 - t) / 10) * (z.leben || 1)) : 0,
      glut: lava ? 1 : gas ? 0 : klemme((waerme - 2) / 4),
      wolken: gas || lava || p < 0.01 ? 0 : p > 10 ? 1 : eis && p > 0.8 ? 0.8 : klemme(0.16 + w / 100 * 0.42 + Math.log10(p) * 0.1, 0, 0.75),
      luft: gas ? 0.8 : p <= 0 ? 0 : klemme((Math.log10(p) + 3) / 4),
      // Was in den Senken steht: 0 Wasser, 1 Eis, 2 Lava, 3 Methan, 4 nichts (trockenes Becken)
      see: lava ? 2 : t > 100 || w < 2 ? 4 : eis && p > 0.8 ? 3 : t < -15 ? 1 : 0,
      schnee: t > 100 || w < 0.5 ? 0 : 1
    };
  }

  function saat(text) {
    let h = 2166136261;
    for (const c of String(text)) h = Math.imul(h ^ c.charCodeAt(0), 16777619);
    return (h >>> 0) % 1000000;
  }

  // ---------- Muster für die Grafikkarte ----------
  // Bis zu MAX_ARTEN verschiedene Aussehen in einem Bild (die Kugel braucht eins je Kontinent und eins fürs Meer).
  // lade(k) holt eins davon, danach liefert grund(p, art) Farbe, Höhe (hB), Glut (gl) und Glanz (gz).
  // art: 0 See, 1 Ebene, 2 Wald, 3 Hügel, 4 Gebirge
  // Was ein Planet nicht braucht (Lava, Krater, Eis …), wird gar nicht erst übersetzt (MIT_…, siehe schalter): Sonst dauert
  // das Übersetzen für die Grafikkarte auf manchen Rechnern viele Sekunden oder scheitert.
  const MAX_ARTEN = 9;
  const GLSL = `
precision highp float;
uniform vec3 uF[${12 * MAX_ARTEN}]; uniform vec4 uW[${3 * MAX_ARTEN}]; uniform vec3 uSeed;
vec3 F[12]; float aT,aLava,aEis,aKrater,aRisse,aDuenen,aLeben,aGlut,aSee,aSchnee,aWasser;
#define TIEF F[0]
#define BODEN1 F[1]
#define BODEN2 F[2]
#define HOCH F[3]
#define NASS F[4]
#define FLACH F[5]
void lade(int k){for(int i=0;i<12;i++)F[i]=uF[k*12+i];
  vec4 a=uW[k*3],b=uW[k*3+1],c=uW[k*3+2];aT=a.x;aLava=a.y;aEis=a.z;aKrater=a.w;aRisse=b.x;aDuenen=b.y;aLeben=b.z;aGlut=b.w;aSee=c.x;aSchnee=c.y;aWasser=c.z;}
float hash(vec3 p){p=fract(p*.1031);p+=dot(p,p.zyx+31.32);return fract((p.x+p.y)*p.z);}
vec3 hash3(vec3 p){return vec3(hash(p),hash(p+17.3),hash(p+41.7));}
float rausch(vec3 p){vec3 i=floor(p),f=fract(p);f=f*f*f*(f*(f*6.-15.)+10.);
  return mix(mix(mix(hash(i),hash(i+vec3(1,0,0)),f.x),mix(hash(i+vec3(0,1,0)),hash(i+vec3(1,1,0)),f.x),f.y),
    mix(mix(hash(i+vec3(0,0,1)),hash(i+vec3(1,0,1)),f.x),mix(hash(i+vec3(0,1,1)),hash(i+vec3(1,1,1)),f.x),f.y),f.z);}
float fbm(vec3 p){float a=.5,s=0.,n=0.;for(int i=0;i<5;i++){s+=a*rausch(p);n+=a;p=p*2.03+7.1;a*=.5;}return s/n;}
// Grate: spitze Kämme für Gebirge
const mat3 DREH=mat3(.36,.48,-.8,-.8,.6,0.,.48,.64,.6);   // je Lage gedreht, sonst sieht man das Raster des Rauschens
float grat(vec3 p){p=DREH*p;float a=.5,s=0.,n=0.;for(int i=0;i<4;i++){float r=1.-abs(rausch(p)*2.-1.);s+=a*r*r;n+=a;p=DREH*p*2.07+3.7;a*=.5;}return s/n;}
// Zellen: x = Abstand zur Mitte, y = Abstand zur Kante, z = Zufall der Zelle
vec3 zellen(vec3 p){vec3 i=floor(p),f=fract(p);float a=9.,b=9.,z=0.;
  for(int x=-1;x<=1;x++)for(int y=-1;y<=1;y++)for(int k=-1;k<=1;k++){vec3 g=vec3(x,y,k);vec3 h=hash3(i+g);float d=length(g+h*.8+.1-f);
    if(d<a){b=a;a=d;z=h.x;}else if(d<b)b=d;}return vec3(a,b-a,z);}
float krater(vec3 p){vec3 c=zellen(p);float r=.16+.28*c.z*c.z,d=c.x/r;
  return d<1.?mix(-1.,.9,smoothstep(.45,1.,d)):.9*exp(-(d-1.)*5.);}
float hB=0.,gl=0.,gz=0.;
vec3 grund(vec3 p,float art){
  hB=0.;gl=0.;gz=0.;
  float g=fbm(p*.55),m=fbm(p*1.25+20.),f=fbm(p*4.2+40.);vec3 c;
  hB=f*.12;
  if(art<.5){
    if(aSee<.5){float w=fbm(vec3(p.x*1.6,p.z*3.4,p.y*1.6));hB=w*.1;gz=1.;return mix(NASS,FLACH,.12+.5*smoothstep(.35,.7,m)+.12*w);}
    #ifdef MIT_SEEEIS
    if(aSee<1.5){vec3 z=zellen(p*1.1+(f-.5)*.4);float r=1.-smoothstep(0.,.05,z.y);hB=-r*.1;gz=.35;return mix(mix(vec3(.66,.82,.89),vec3(.9,.95,.98),m),vec3(.3,.55,.68),r*.75);}
    #endif
    #ifdef MIT_LAVA
    if(aSee<2.5){vec3 z=zellen(p*1.5+(f-.5)*.8);float r=1.-smoothstep(.02,.2,z.y);gl=.35+.65*r;return mix(NASS,FLACH,r);}
    #endif
    if(aSee<3.5){gz=1.;hB=m*.04;return mix(NASS,FLACH,m);}
    #ifdef MIT_TROCKEN
    vec3 z=zellen(p*2.1);float r=1.-smoothstep(0.,.07,z.y);hB=-r*.09;return mix(mix(BODEN2,FLACH,.55+.3*m),BODEN1,r*.7);
    #else
    return NASS;
    #endif
  }
  float berg=0.;
  c=mix(BODEN1,BODEN2,smoothstep(.36,.64,m));c=mix(c,TIEF,smoothstep(.56,.36,g)*.4);
  if(art>3.5){berg=grat(p*1.1+5.);hB+=berg*.55;c=mix(c,mix(TIEF,HOCH,smoothstep(.2,.75,berg+(f-.5)*.4)),.85);}
  else if(art>2.5){float k=fbm(p*1.5+11.);hB+=k*.6;c=mix(c,HOCH,.4*smoothstep(.45,.7,k+(f-.5)*.3));c*=.82+.36*smoothstep(.3,.7,k);}
  if(aDuenen>.5&&art<3.5){float s=sin(p.z*7.+p.x*2.+p.y*4.+g*18.);c*=1.+.1*s;hB+=s*.035;}
  #ifdef MIT_KRATER
  if(aKrater>.05){float k=krater(p*.95)*.6+krater(p*2.4+9.)*.4;c*=1.+.3*aKrater*k;hB+=.09*aKrater*k;}
  #endif
  #ifdef MIT_EIS
  if(aEis>.5){vec3 z=zellen(p*.8+(f-.5)*.5);float r=(1.-smoothstep(0.,.05,z.y))*aRisse;c=mix(c,TIEF,r*.85);hB-=r*.07;}
  #endif
  #ifdef MIT_LAVA
  if(aLava>.5||aGlut>.05){vec3 z=zellen(p*1.1+(f-.5)*.6);float r=(1.-smoothstep(0.,.06,z.y))*smoothstep(.62,.42,g)*max(aLava,aGlut);
    c=mix(c,vec3(1.,.45,.1),r);gl=r;hB-=r*.05;}
  #endif
  if(aLeben>.01){
    // Wiese mit offenen Erdflecken; im Wald dunkler und dichter
    vec3 gr=art>1.5&&art<2.5?mix(F[11],F[10],smoothstep(.35,.65,m)):mix(F[8],F[9],smoothstep(.36,.6,m+(f-.5)*.35));
    float kahl=smoothstep(.6,.72,fbm(p*1.9+71.)+(f-.5)*.25);
    float dicht=art>3.5?.22*(1.-smoothstep(.3,.6,berg)):art>2.5?.72:art>1.5?1.:1.-.75*kahl;
    float w=smoothstep(1.-aLeben-.12,1.-aLeben+.12,.12+.76*m+(f-.5)*.5);
    c=mix(c,gr,dicht*mix(w,1.,smoothstep(.7,1.,aLeben)));}
  if(aSchnee>.5&&aEis<.5&&aWasser>.1){float h=art>3.5?16.*berg+6.:art>2.5?4.:0.;
    float s=smoothstep(4.,-14.,aT-h+(m-.5)*30.);if(art>3.5&&aT<22.)s=max(s,smoothstep(.55,.72,berg+(f-.5)*.3));
    c=mix(c,vec3(.82,.87,.92),s*.94);hB+=s*.03;}
  return c*(.8+.4*f);
}`;

  function uniforms(THREE) {
    return {
      uF: { value: Array.from({ length: 12 * MAX_ARTEN }, () => new THREE.Vector3()) },
      uW: { value: Array.from({ length: 3 * MAX_ARTEN }, () => new THREE.Vector4()) },
      uSeed: { value: new THREE.Vector3() }
    };
  }
  function schalter(arten) {
    const da = (f) => arten.some(f), d = {};
    if (da((a) => a.see === 1)) d.MIT_SEEEIS = 1;
    if (da((a) => a.see === 4)) d.MIT_TROCKEN = 1;
    if (da((a) => a.krater > 0.05)) d.MIT_KRATER = 1;
    if (da((a) => a.eis)) d.MIT_EIS = 1;
    if (da((a) => a.lava || a.glut > 0.05 || a.see === 2)) d.MIT_LAVA = 1;
    return d;
  }
  // Schalter am Malstoff setzen, neu übersetzt wird nur bei einer Änderung
  function schalte(material, arten) {
    const neu = schalter(arten);
    if (JSON.stringify(neu) === JSON.stringify(material.defines || {})) return;
    material.defines = neu; material.needsUpdate = true;
  }
  const rgb = (hex) => { const n = parseInt(hex.slice(1), 16); return [(n >> 16) / 255, ((n >> 8) & 255) / 255, (n & 255) / 255]; };
  // arten: Liste aus aussehen(…), zufall: Zahl aus saat(…) oder „bild“ vom Server
  function setze(u, arten, zufall) {
    arten.slice(0, MAX_ARTEN).forEach((a, k) => {
      a.f.forEach((h, i) => u.uF.value[k * 12 + i].set(...rgb(h)));
      u.uW.value[k * 3].set(a.t, a.lava, a.eis, a.krater);
      u.uW.value[k * 3 + 1].set(a.risse, a.duenen, a.leben, a.glut);
      u.uW.value[k * 3 + 2].set(a.see, a.schnee, a.wasser, 0);
    });
    const z = (zufall % 997) + 1;
    u.uSeed.value.set((z * 3.71) % 50, (z * 7.13) % 50, (z * 11.9) % 50);
  }

  // Ofen: malt Texturen, ohne das Spiel anzuhalten. Das Übersetzen läuft nebenher, danach malt schritt() je Bild einen
  // Streifen. Die Farben liegen fertig für den Bildschirm darin (sRGB); wer sie anzeigt, gibt sie unverändert aus.
  //   male(auftraege)  bricht ab, was noch offen ist. Auftrag: { material, breite, hoehe, vorher, fertig(textur), grob }
  //                    vorher() setzt die Werte für diesen Auftrag; grob: true = zuerst sofort eine kleine Fassung zeigen;
  //                    pruefen: true = nachsehen, ob wirklich etwas gemalt wurde
  //   schritt()        einmal je Bild aufrufen, true = es gibt etwas Neues zu zeigen
  //   gescheitert      wird aufgerufen, wenn die Grafikkarte die Muster nicht malen kann
  const STREIFEN = 16, GROB = 6;
  function ofen(THREE, renderer, gescheitert) {
    const szene = new THREE.Scene(), kamera = new THREE.OrthographicCamera(-1, 1, 1, -1, 0, 1), flaeche = new THREE.Mesh(new THREE.PlaneGeometry(2, 2));
    flaeche.frustumCulled = false; szene.add(flaeche);
    let offen = [], bereit = false, lauf = 0, streifen = 0, ziel = null, kaputt = false;
    renderer.debug.onShaderError = (gl, programm, vs, fs) => {
      kaputt = true;
      console.error('Oberfläche: Muster lassen sich nicht übersetzen. ' + (gl.getProgramInfoLog(programm) || '') + (gl.getShaderInfoLog(fs) || ''));
    };
    const neuesZiel = (b, h) => {
      const z = new THREE.WebGLRenderTarget(b, h, { depthBuffer: false, generateMipmaps: true, minFilter: THREE.LinearMipmapLinearFilter });
      z.texture.anisotropy = Math.min(4, renderer.capabilities.getMaxAnisotropy());
      z.texture.wrapS = THREE.RepeatWrapping;   // auf der Kugel ohne Naht
      return z;
    };
    // Streifen von … bis … (in Bildpunkten) malen; verkleinerte Fassungen erst, wenn alles gemalt ist
    function malen(z, material, von, bis) {
      const autoClear = renderer.autoClear;
      flaeche.material = material; renderer.autoClear = false;
      z.scissorTest = true; z.scissor.set(0, von, z.width, bis - von);
      z.texture.generateMipmaps = bis >= z.height;
      renderer.setRenderTarget(z);
      renderer.render(szene, kamera);
      renderer.setRenderTarget(null);
      renderer.autoClear = autoClear;
    }
    // Ist überhaupt etwas angekommen? Ein paar Punkte aus der kleinen Fassung genügen.
    function leer(z) {
      const p = new Uint8Array(4 * z.width);
      renderer.readRenderTargetPixels(z, 0, z.height >> 1, z.width, 1, p);
      return !p.some((v, i) => i % 4 < 3 && v > 0);
    }
    function abliefern(a, z) { if (a.ziel) a.ziel.dispose(); a.ziel = z; a.fertig(z.texture); }
    function male(auftraege) {
      if (kaputt) { gescheitert(); return; }
      if (ziel) { ziel.dispose(); ziel = null; }
      offen = auftraege.slice(); streifen = 0; bereit = false;
      const nr = ++lauf, stoffe = [...new Set(offen.map((a) => a.material))];
      const probe = neuesZiel(1, 1);
      Promise.all(stoffe.map((m) => { flaeche.material = m; renderer.setRenderTarget(probe); const p = renderer.compileAsync(szene, kamera); renderer.setRenderTarget(null); return p; }))
        .then(() => { probe.dispose(); if (nr === lauf) bereit = true; });
    }
    function schritt() {
      if (!bereit || !offen.length) return false;
      if (offen.some((a) => a.grob)) {
        // Kleine Fassung in einem Rutsch: kostet nur einen Bruchteil und füllt die Karte sofort
        for (const a of offen) {
          if (!a.grob) continue;
          a.grob = false;
          const z = neuesZiel(Math.ceil(a.breite / GROB), Math.ceil(a.hoehe / GROB));
          a.vorher(); malen(z, a.material, 0, z.height);
          if (kaputt || (a.pruefen && leer(z))) { kaputt = true; offen = []; z.dispose(); gescheitert(); return true; }
          abliefern(a, z);
        }
        return true;
      }
      const a = offen[0], hoch = 2 * Math.ceil(a.hoehe / STREIFEN / 2);
      if (!ziel) ziel = neuesZiel(a.breite, a.hoehe);
      a.vorher(); malen(ziel, a.material, streifen, Math.min(a.hoehe, streifen + hoch));
      streifen += hoch;
      if (streifen < a.hoehe) return false;
      const z = ziel; ziel = null; streifen = 0; offen.shift();
      abliefern(a, z);
      return true;
    }
    return { male, schritt };
  }
  const BACK_VS = 'varying vec2 vUv;void main(){vUv=uv;gl_Position=vec4(position.xy,0.,1.);}';

  // Bildpunkte je Textur: Auf Geräten ohne Maus (Handy, Tablet) halb so groß, das spart Grafikspeicher
  const klein = !!(window.matchMedia && window.matchMedia('(pointer: coarse)').matches);
  const groesse = { karte: klein ? 1536 : 2048, kugel: klein ? 1536 : 3072 };

  window.Oberflaeche = { aussehen, saat, rgb, uniforms, setze, schalte, ofen, groesse, GLSL, BACK_VS, LICHT, MAX_ARTEN };
})();
