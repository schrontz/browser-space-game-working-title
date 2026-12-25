// Modul grafik: Auswahl der Grafikstufe im Menü (⋯). „Detailliert“ = Bodentexturen (kachelboden.js, netzbau.js),
// „Einfach“ = schlichte Farben (einfach.js). Reine Anzeige; gemerkt wird sie in diesem Browser, nicht auf dem Server.
'use strict';

function setzeGrafik(stufe) {
  window.Einfach.an = stufe === 'einfach';
  document.querySelectorAll('#grafikstufe button').forEach((b) => {
    const an = (b.dataset.grafik === 'einfach') === window.Einfach.an;
    b.classList.toggle('an', an); b.setAttribute('aria-pressed', an);
  });
}
modul({
  name: 'grafik',
  knoepfe: {
    grafik: (b) => {
      setzeGrafik(b.dataset.grafik);
      localStorage.setItem('grafikstufe', b.dataset.grafik);
      // Nur die offene Ansicht neu zeichnen, die anderen folgen beim Öffnen
      if (stand) ({ siedlung: zeichneKarte, kontinent: zeichneKontinent, planet: zeichnePlanet, sonnensystem: zeichneSystem })[ansicht]();
    }
  }
});
$('grafikstufe').addEventListener('click', aktion);
setzeGrafik(localStorage.getItem('grafikstufe'));
