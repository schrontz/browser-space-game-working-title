// Weiche: Handy oder nicht? Läuft als erstes und setzt window.HANDY. Nur am Handy lädt sie src/handy.css nach, und nur dann
// tut src/module/handy.js etwas. Am Laptop, am Tablet und in schmalen Fenstern bleibt alles, wie es ist.
(function () {
  'use strict';
  // Handy = Bedienung mit dem Finger und kleiner Bildschirm (kurze Seite unter 600 Pixel), egal ob hochkant oder quer
  const geraet = matchMedia('(pointer: coarse)').matches && Math.min(screen.width, screen.height) < 600;
  let klassisch = false;
  try { klassisch = localStorage.getItem('handyAnsicht') === 'klassisch'; } catch { /* ohne Speicher: neue Ansicht */ }
  window.HANDY_GERAET = geraet;
  window.HANDY = geraet && !klassisch;
  // Umschalten lädt neu, damit die Karte mit den richtigen Gesten startet
  window.handyUmschalten = (neu) => { try { localStorage.setItem('handyAnsicht', neu ? 'neu' : 'klassisch'); } catch { return; } location.reload(); };
  if (!window.HANDY) return;
  const css = document.createElement('link');
  css.rel = 'stylesheet';
  css.href = 'src/handy.css' + new URL(document.currentScript.src).search;   // gleiche Versionsnummer wie dieses Skript
  document.head.append(css);
})();
