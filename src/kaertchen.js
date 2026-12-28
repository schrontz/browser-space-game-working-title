// Kärtchen: kleines Feld mit Text und Knöpfen direkt auf einer Karte, neben dem Ringmenü oder einer Kachel. Diese Datei
// kennt das Spiel nicht. Den Inhalt (HTML) liefern die Module, Klicks auf Knöpfe nimmt der Kern an (aktion in kern/kopf.js).
// Auf schmalen Karten (Handy) bleibt es weg: Dort steht dasselbe in der Seitenleiste direkt darunter.
(function () {
  'use strict';

  const RAND = 8, ABSTAND = 8;   // Pixel: Luft zum Rand der Karte und zu dem, woneben das Kärtchen steht
  const KARTE_MIN = window.HANDY ? Infinity : 560;   // schmalere Karten zeigen kein Kärtchen, die Handy-Ansicht nie: Dort steht alles im Blatt

  function erstelle(container) {
    const el = document.createElement('div');
    el.className = 'kaertchen'; el.hidden = true;
    container.append(el);
    let inhalt = '', neben = null;

    const passt = () => container.clientWidth >= KARTE_MIN;
    // neben: { x, y, halb, ziel } = Mitte und halbe Breite dessen, was frei bleiben soll, und der Punkt, auf dessen Höhe
    // das Kärtchen steht. Ohne neben steht es unten in der Mitte.
    function stelle(wo) {
      neben = wo;
      if (el.hidden) return;
      const b = container.clientWidth, h = container.clientHeight, w = el.offsetWidth, k = el.offsetHeight;
      let x = (b - w) / 2, y = h - k - 2 * RAND;
      if (neben) {
        const rechts = neben.x + neben.halb + ABSTAND, links = neben.x - neben.halb - ABSTAND - w;
        const gehtRechts = rechts + w <= b - RAND, gehtLinks = links >= RAND, lieberRechts = neben.ziel[0] >= neben.x;
        if (gehtRechts && (lieberRechts || !gehtLinks)) x = rechts;
        else if (gehtLinks) x = links;
        else x = lieberRechts ? RAND : b - w - RAND;   // zu eng: an den Rand, aber nicht über das Gewählte
        y = neben.ziel[1] - k / 2;
      }
      el.style.transform = `translate(${Math.round(Math.max(RAND, x))}px, ${Math.round(Math.max(RAND, Math.min(h - k - RAND, y)))}px)`;
    }
    // Leeres HTML blendet aus. Gleicher Inhalt bleibt stehen, damit eine Nachfrage wie „Wirklich abreißen?“ nicht verschwindet.
    function zeige(html, wo) {
      if (!passt()) html = '';
      if (html !== inhalt) { el.innerHTML = inhalt = html; el.hidden = !html; }
      stelle(wo);
    }
    new ResizeObserver(() => { if (!el.hidden) { if (passt()) stelle(neben); else zeige('', null); } }).observe(container);
    return { zeige, stelle, passt, sichtbar: () => !el.hidden };
  }

  window.Kaertchen = { erstelle };
})();
