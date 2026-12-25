// Baukasten: feste Listen (Gebäude, Grundformen, Materialien, fertige Bauteile) und das Datenformat.
// Alle Maße sind ganze Zahlen: 100 = Radius einer Spielkachel. Die Kachel ist 173 breit (x) und 200 tief (z).
(function () {
  'use strict';

  const HOECHSTSTUFE = 20;
  const GEBAEUDE = Object.entries({
    arche: 'Arche', wohngebaeude: 'Wohngebäude', lager: 'Lager', ferritmine: 'Ferritmine', quarzitbohrer: 'Quarzitbohrer', steinbruch: 'Steinbruch',
    wasserpumpe: 'Wasserpumpe', kohlemine: 'Kohlemine', treibhaus: 'Treibhaus', kohlekraftwerk: 'Kohlekraftwerk', windrad: 'Windrad',
    stahlwerk: 'Stahlwerk', betonmischwerk: 'Betonmischwerk', glashuette: 'Glashütte', gasfoerderung: 'Gasförderung', gaskraftwerk: 'Gaskraftwerk', gastank: 'Gastank',
    oelbohrturm: 'Ölbohrturm', seltene_erden_mine: 'Seltene-Erden-Mine', kunststoffwerk: 'Kunststoffwerk', siliziumschmelze: 'Siliziumschmelze', raffinerie: 'Raffinerie',
    solaranlage: 'Solaranlage', geothermie: 'Geothermiekraftwerk', umspannwerk: 'Umspannwerk', logistikzentrum: 'Logistikzentrum', expeditionszentrum: 'Expeditionszentrum',
    wirtschaftslabor: 'Wirtschaftslabor', kolonielabor: 'Kolonielabor', energielabor: 'Energielabor', umweltlabor: 'Umweltlabor', raumfahrtlabor: 'Raumfahrtlabor', startrampe: 'Startrampe'
  }).map(([id, name]) => ({ id, name, stufen: id === 'arche' ? 6 : HOECHSTSTUFE }));

  // [Name, Startmaße Breite/Höhe/Tiefe, Bedeutung von „oben“ oder null]
  const FORMEN = {
    quader: { name: 'Quader', mass: [50, 40, 50], oben: 'Oben schmaler' },
    zylinder: { name: 'Zylinder', mass: [40, 50, 40], oben: 'Oben schmaler' },
    sechseck: { name: 'Sechseck', mass: [60, 40, 60], oben: 'Oben schmaler' },
    dach: { name: 'Satteldach', mass: [60, 20, 50], oben: 'Länge des Firsts' },
    pult: { name: 'Schräge', mass: [50, 20, 50], oben: null },
    kuppel: { name: 'Kuppel', mass: [50, 25, 50], oben: null },
    kugel: { name: 'Kugel', mass: [40, 40, 40], oben: null },
    ring: { name: 'Ring', mass: [50, 6, 50], oben: null },
    bogen: { name: 'Rohrbogen', mass: [30, 30, 8], oben: null }
  };

  const MUSTER = {
    glatt: 'glatt', platten: 'Platten mit Nieten', blech: 'Wellblech', lamellen: 'Lamellen', beton: 'Beton', rost: 'Flecken und Rost',
    ziegel: 'Ziegel', streifen: 'Warnstreifen', fenster: 'Fensterreihen', gitter: 'Gitter (durchsichtig)', solar: 'Solarzellen'
  };

  // glanz und metall: 0 bis 100. leuchten: 0 bis 100, bei „fenster“ leuchten nur die Fenster.
  const M = (id, name, muster, farbe, farbe2, glanz = 20, metall = 10, leuchten = 0) => ({ id, name, muster, farbe, farbe2, glanz, metall, leuchten, text: '' });
  const MATERIALIEN = [
    M('huelle', 'Helle Hülle', 'platten', '#c9c5b8', '#8d8a80', 35, 20), M('stahl', 'Stahlplatten', 'platten', '#7d8794', '#565e69', 45, 35),
    M('dunkel', 'Dunkles Metall', 'glatt', '#4a4d55', '#33363c', 40, 35), M('blech', 'Wellblech', 'blech', '#9aa3ab', '#737b84', 35, 25),
    M('rost', 'Rostiges Blech', 'rost', '#8c6a55', '#8f4524', 12, 10), M('kupfer', 'Kupfer', 'glatt', '#a8683f', '#7d4a2c', 50, 40),
    M('beton', 'Beton', 'beton', '#a39e93', '#827d73', 5, 0), M('ziegel', 'Ziegel', 'ziegel', '#93513b', '#6b3a2b', 5, 0),
    M('lamellen', 'Lüftungslamellen', 'lamellen', '#6c747e', '#3c4249', 30, 25), M('tuerkis', 'Türkiser Akzent', 'glatt', '#2f9aa0', '#22767b', 40, 10),
    M('orange', 'Oranger Akzent', 'glatt', '#d9772f', '#a85a20', 35, 5), M('warn', 'Warnstreifen', 'streifen', '#e5b52c', '#2c2d31', 25, 0),
    M('fenster', 'Wand mit Fenstern', 'fenster', '#b9b6ab', '#ffd98a', 30, 10, 80), M('licht', 'Leuchte', 'glatt', '#ffd98a', '#ffffff', 40, 0, 100),
    M('glut', 'Glut', 'rost', '#ff6a1c', '#ffd24a', 10, 0, 100), M('glas', 'Glas', 'glatt', '#5b9fb0', '#3f7d8e', 90, 20),
    M('gitter', 'Gitterträger', 'gitter', '#8b929b', '#6b727b', 30, 30), M('solar', 'Solarzellen', 'solar', '#1f4684', '#a9c4e8', 80, 20),
    M('gruen', 'Bewuchs', 'rost', '#4f7d3a', '#2f5a2a', 5, 0)
  ];

  const STANDARD = { form: 'quader', name: '', x: 0, y: 0, z: 0, b: 50, h: 40, t: 50, dx: 0, dy: 0, dz: 0, oben: 100, mat: 'huelle', farbe: '', text: '', ab: 1, bis: 0, gruppe: '' };
  const GRENZEN = { x: [-150, 150], y: [-60, 400], z: [-150, 150], b: [1, 250], h: [1, 400], t: [1, 250], dx: [-180, 180], dy: [-360, 360], dz: [-180, 180], oben: [0, 200], ab: [1, HOECHSTSTUFE], bis: [0, HOECHSTSTUFE] };
  const HEX = /^#[0-9a-f]{6}$/i;
  const text = (v, n) => (typeof v === 'string' ? v : '').slice(0, n);
  // Alles, was von außen kommt (andere Person, Claude, eingefügter Text), geht hier durch
  function teil(roh) {
    const t = { ...STANDARD }; roh = roh && typeof roh === 'object' ? roh : {};
    if (Object.hasOwn(FORMEN, roh.form)) { t.form = roh.form; [t.b, t.h, t.t] = FORMEN[roh.form].mass; }
    for (const [k, [a, b]] of Object.entries(GRENZEN)) { const v = Number(roh[k]); if (roh[k] != null && Number.isFinite(v)) t[k] = Math.round(Math.min(b, Math.max(a, v)) * 2) / 2; }
    t.ab = Math.round(t.ab); t.bis = Math.round(t.bis);
    t.name = text(roh.name, 80); t.text = text(roh.text, 2000); t.gruppe = text(roh.gruppe, 40); t.mat = text(roh.mat, 60) || 'huelle';
    t.farbe = HEX.test(roh.farbe) ? roh.farbe : '';
    return t;
  }
  function material(id, roh) {
    const z = (v) => Math.min(100, Math.max(0, Math.round(Number(v) || 0)));
    return { id, name: text(roh.name, 60) || 'Ohne Namen', muster: Object.hasOwn(MUSTER, roh.muster) ? roh.muster : 'glatt', farbe: HEX.test(roh.farbe) ? roh.farbe : '#999999', farbe2: HEX.test(roh.farbe2) ? roh.farbe2 : '#666666',
      glanz: z(roh.glanz), metall: z(roh.metall), leuchten: z(roh.leuchten), text: text(roh.text, 2000), eigen: true };
  }
  const neueId = () => Array.from(crypto.getRandomValues(new Uint8Array(6)), (b) => (b % 36).toString(36)).join('') + Date.now().toString(36).slice(-4);
  // Liste oder Objekt von Teilen → { id: Teil }. Ohne Form ist es der Rest eines gelöschten Teils und zählt nicht.
  function teile(roh) {
    const aus = {}, paare = Array.isArray(roh) ? roh.map((t) => [neueId(), t]) : Object.entries(roh || {});
    paare.slice(0, 600).forEach(([id, t]) => { if (t && typeof t.form === 'string' && /^[\w-]{1,60}$/.test(id) && id !== '__proto__') aus[id] = teil(t); });
    return aus;
  }

  // Fertige Bauteile. Ursprung unten in der Mitte; „wand“ = heftet sich an Wände (Rückseite bei z = 0, Vorderseite zeigt nach +z).
  const T = (form, x, y, z, b, h, t, mat, mehr = {}) => ({ form, x, y, z, b, h, t, mat, ...mehr });
  const BAUTEILE = [
    { id: 'schornstein', name: 'Schornstein', teile: [T('zylinder', 0, 0, 0, 20, 90, 20, 'ziegel', { oben: 70 }), T('zylinder', 0, 86, 0, 17, 6, 17, 'dunkel'), T('ring', 0, 60, 0, 19, 3, 19, 'dunkel')] },
    { id: 'tank', name: 'Tank stehend', teile: [T('zylinder', 0, 0, 0, 36, 4, 36, 'beton'), T('zylinder', 0, 4, 0, 32, 40, 32, 'huelle'), T('kuppel', 0, 44, 0, 32, 9, 32, 'huelle'), T('ring', 0, 24, 0, 34, 2, 34, 'dunkel')] },
    { id: 'tankliegend', name: 'Tank liegend', teile: [T('quader', -16, 0, 0, 6, 12, 22, 'dunkel'), T('quader', 16, 0, 0, 6, 12, 22, 'dunkel'), T('zylinder', 0, -6, 0, 26, 56, 26, 'huelle', { dz: 90 }), T('kugel', -28, 9, 0, 14, 26, 26, 'huelle'), T('kugel', 28, 9, 0, 14, 26, 26, 'huelle')] },
    { id: 'silo', name: 'Silo', teile: [T('zylinder', 0, 14, 0, 30, 60, 30, 'blech'), T('zylinder', 0, 74, 0, 30, 12, 30, 'dunkel', { oben: 20 }), T('zylinder', 0, 4, 0, 10, 10, 10, 'dunkel', { oben: 200 }), T('quader', -11, 0, -11, 3, 16, 3, 'dunkel'), T('quader', 11, 0, -11, 3, 16, 3, 'dunkel'), T('quader', -11, 0, 11, 3, 16, 3, 'dunkel'), T('quader', 11, 0, 11, 3, 16, 3, 'dunkel')] },
    { id: 'kuehlturm', name: 'Kühlturm', teile: [T('zylinder', 0, 0, 0, 60, 45, 60, 'beton', { oben: 65 }), T('zylinder', 0, 45, 0, 39, 20, 39, 'beton', { oben: 115 }), T('zylinder', 0, 63, 0, 40, 3, 40, 'dunkel')] },
    { id: 'rohr', name: 'Rohrleitung', teile: [T('zylinder', 0, 0, 0, 6, 20, 6, 'kupfer'), T('bogen', 4.5, 20, 0, 15, 15, 6, 'kupfer', { dy: 180 }), T('zylinder', 27, 17, 0, 6, 30, 6, 'kupfer', { dz: 90 })] },
    { id: 'tor', name: 'Tor', wand: true, teile: [T('quader', 0, 0, 1, 32, 30, 3, 'warn'), T('quader', 0, 0, 2, 26, 27, 3, 'lamellen')] },
    { id: 'tuer', name: 'Tür', wand: true, teile: [T('quader', 0, 0, 1, 13, 21, 2, 'dunkel'), T('quader', 0, 0, 2, 10, 19, 2, 'tuerkis')] },
    { id: 'fensterband', name: 'Fensterband', wand: true, teile: [T('quader', 0, 0, 0.5, 44, 10, 2, 'dunkel'), ...[-16.5, -5.5, 5.5, 16.5].map((x) => T('quader', x, 1.5, 1, 9, 7, 2, 'licht'))] },
    { id: 'lampe', name: 'Lampe', wand: true, teile: [T('quader', 0, 0, 2, 3, 2, 5, 'dunkel'), T('quader', 0, -2, 4, 6, 2, 4, 'licht')] },
    { id: 'leiter', name: 'Leiter', wand: true, teile: [T('quader', -5, 0, 2, 1.5, 50, 1.5, 'dunkel'), T('quader', 5, 0, 2, 1.5, 50, 1.5, 'dunkel'), ...[5, 13, 21, 29, 37, 45].map((y) => T('quader', 0, y, 2, 10, 1.5, 1, 'dunkel'))] },
    { id: 'luefter', name: 'Lüfter', teile: [T('quader', 0, 0, 0, 22, 8, 22, 'lamellen'), T('zylinder', 0, 8, 0, 18, 3, 18, 'dunkel'), T('quader', 0, 10, 0, 16, 1.5, 3, 'stahl'), T('quader', 0, 10, 0, 3, 1.5, 16, 'stahl')] },
    { id: 'antenne', name: 'Antenne', teile: [T('quader', 0, 0, 0, 8, 4, 8, 'dunkel'), T('zylinder', 0, 4, 0, 2, 45, 2, 'dunkel', { oben: 50 }), T('kugel', 0, 48, 0, 4, 4, 4, 'licht'), T('quader', 0, 30, 0, 14, 1, 1, 'dunkel'), T('quader', 0, 37, 0, 9, 1, 1, 'dunkel')] },
    { id: 'schuessel', name: 'Satellitenschüssel', teile: [T('zylinder', 0, 0, 0, 5, 18, 5, 'dunkel'), T('kuppel', 0, 16, 3, 32, 8, 32, 'huelle', { dx: -130 }), T('zylinder', 0, 21, 10, 1.5, 14, 1.5, 'dunkel', { dx: 50 })] },
    { id: 'foerderband', name: 'Förderband', teile: [T('quader', 0, 12.5, 0, 72, 4, 12, 'gitter', { dz: 28 }), T('quader', 0, 15.5, 0, 72, 2, 10, 'dunkel', { dz: 28 }), T('quader', 22, 0, 0, 4, 25, 10, 'gitter'), T('quader', -8, 0, 0, 4, 9, 10, 'gitter')] },
    { id: 'kran', name: 'Kran', teile: [T('quader', 0, 0, 0, 18, 6, 18, 'beton'), T('quader', 0, 6, 0, 8, 84, 8, 'gitter', { farbe: '#e5b52c' }), T('quader', 16, 90, 0, 78, 6, 6, 'gitter', { farbe: '#e5b52c' }), T('quader', -18, 82, 0, 12, 12, 10, 'beton'), T('quader', 0, 86, 7, 9, 10, 8, 'orange'), T('quader', 44, 55, 0, 1, 35, 1, 'dunkel'), T('quader', 44, 51, 0, 6, 4, 6, 'dunkel')] },
    { id: 'gitterturm', name: 'Förderturm', teile: [T('quader', 0, 0, 0, 36, 90, 36, 'gitter', { oben: 35 }), T('quader', 0, 90, 0, 18, 5, 18, 'stahl'), T('zylinder', 0, 92, 0, 14, 5, 14, 'dunkel', { dx: 90 })] },
    { id: 'solarpanel', name: 'Solarpanel', teile: [T('zylinder', 0, 0, 0, 4, 14, 4, 'dunkel'), T('quader', 0, 14, 0, 46, 2, 28, 'solar', { dx: 30 })] },
    { id: 'container', name: 'Container', teile: [T('quader', 0, 0, 0, 34, 15, 15, 'blech', { farbe: '#2f9aa0' })] },
    { id: 'landebein', name: 'Landebein', teile: [T('quader', 0, 6, 0, 34, 6, 7, 'dunkel', { dz: -30 }), T('zylinder', 14, 0, 0, 18, 4, 18, 'dunkel', { oben: 80 })] }
  ];

  const PLANETEN = [
    ['Startplanet, gemäßigt', { material: 'Gestein', einstrahlung: 1, druck: 1, luft: 'atembar', wasser: 70, waerme: 1, treibhaus: 33 }, 'gemäßigt'],
    ['Startplanet, trocken', { material: 'Gestein', einstrahlung: 1, druck: 1, luft: 'atembar', wasser: 70, waerme: 1, treibhaus: 33 }, 'trocken'],
    ['Startplanet, arktisch', { material: 'Gestein', einstrahlung: 1, druck: 1, luft: 'atembar', wasser: 70, waerme: 1, treibhaus: 33 }, 'arktisch'],
    ['Wüstenplanet', { material: 'Gestein', einstrahlung: 0.45, druck: 0.01, luft: 'giftig', wasser: 1, waerme: 1, treibhaus: 5 }, 'gemäßigt'],
    ['Eiswelt', { material: 'Eis', einstrahlung: 0.04, druck: 0.0001, luft: 'keine', wasser: 90, waerme: 0.5, treibhaus: 0 }, 'gemäßigt'],
    ['Lavawelt', { material: 'Gestein', einstrahlung: 300, druck: 0.1, luft: 'giftig', wasser: 0, waerme: 4, treibhaus: 10 }, 'gemäßigt']
  ].map(([name, steckbrief, zone]) => ({ name, steckbrief, zone }));

  // Beschreibung des Formats für Claude (Knopf „Claude fragen“). Ausführlich: docs/baukasten.md im Repo.
  const FORMAT = `Ein Entwurf ist eine Liste von Teilen. Maße: 100 = Radius der Sechseck-Kachel; bebaubar ist etwa x und z von -70 bis 70, Höhe je nach Gebäude 40 bis 180.
Koordinaten: x nach rechts, y nach oben (0 = Boden), z nach vorn. x und z = Mitte des Teils, y = Unterkante des ungedrehten Teils. b = Breite (x), h = Höhe (y), t = Tiefe (z).
dx, dy, dz = Drehung in Grad um die Mitte (Reihenfolge dy, dx, dz). Ein liegender Zylinder entlang x: dz 90, dabei ist h seine Länge.
form: quader, zylinder, sechseck (oben = Größe der Oberseite in Prozent, 100 = gerade), dach (Satteldach, First entlang x, oben = Firstlänge in Prozent, 0 = Pyramide), pult (Schräge, hinten hoch, vorn 0), kuppel, kugel, ring (liegend, h = Rohrdicke), bogen (90-Grad-Rohr, t = Rohrdicke).
mat = id eines Materials. farbe = eigener Farbton "#rrggbb" oder "". text = Beschreibung von Oberfläche und Details in Worten.
ab = Ausbaustufe, ab der das Teil erscheint. bis = letzte Stufe, 0 = bleibt. Ab Stufe 1 muss schon ein vollständiges kleines Gebäude stehen.
gruppe = gleicher kurzer Text für Teile, die zusammengehören. name = kurzer deutscher Name.`;

  window.Daten = { GEBAEUDE, FORMEN, MUSTER, MATERIALIEN, BAUTEILE, PLANETEN, FORMAT, STANDARD, GRENZEN, HOECHSTSTUFE, teil, teile, material, text, neueId };
})();
