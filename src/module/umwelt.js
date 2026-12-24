// Modul umwelt: Umweltwert in der Kopfzeile und Hinweise zur Nachbarschaft.
'use strict';

// Texte zur Umwelt, aus den Spielwerten umwelt_stufen, umwelt_ertrag_gebaeude und umwelt_nachbar
const proz = (x) => Math.round(x * 100);
const typName = (typ) => ((stand.bauliste || []).find((b) => b.typ === typ) || stand.gebaeude.find((g) => g.typ === typ) || { name: typ }).name;
function umweltWirkung(st) {
  const t = [];
  if (st.bonus) t.push(`+${proz(st.bonus)} % Leistung für alle Gebäude`);
  if (st.arbeit) t.push(`Bewohner arbeiten ${proz(st.arbeit)} % schlechter`);
  if (st.ertrag) t.push(`${(regel('umwelt_ertrag_gebaeude') || []).map(typName).join(' und ')} −${proz(st.ertrag)} %`);
  return t.join(', ') || 'keine Auswirkung';
}
function umweltChip() {
  const u = stand.bilanz.umwelt;
  if (!u || !ansichtOffen('umwelt')) return '';
  const st = u.stufe, name = st.name, stufen = regel('umwelt_stufen') || [], nb = regel('umwelt_nachbar') || {};
  const grenzen = stufen.map((s, i) => (i === 0 ? `${s.name} unter ${(stufen[1] || {}).ab}` : `${s.name} ab ${s.ab}`)).join(', ');
  const hinweis = `Umweltbelastung: Ausstoß ${zahl(u.ausstoss)} minus Natur ${zahl(u.natur)} = ${zahl(u.wert)}. ` +
    `Stufen: ${grenzen}. Jetzt: ${umweltWirkung(st)}.` +
    (u.nachbarn ? ` ${u.nachbarn} ${typName(nb.ziel)} stehen neben einem ${typName(nb.quelle)} (−${proz(nb.malus)} % Bewohner).` : '');
  const klasse = st.bonus > 0 ? 'plus' : st.arbeit || st.ertrag ? 'minus' : '';
  return `<div class="roh ${klasse === 'minus' ? 'mangel' : ''}" data-hinweis="${esc(hinweis)}">Umwelt<b>${zahl1(u.wert)}</b><span class="rate ${klasse}">${esc(name)}${st.bonus ? ` +${proz(st.bonus)} %` : ''}</span></div>`;
}
// Hinweis in der Seitenleiste: Steht das Gebäude neben einem, das ihm schadet?
function umweltNachbarHinweis(g) {
  const nb = regel('umwelt_nachbar');
  if (!nb || g.typ !== nb.ziel || !stand.gebaeude.some((n) => n.typ === nb.quelle && n.stufe >= 1 && hexAbstand(n, g) === 1)) return '';
  return `<p class="minus">Steht neben einem ${esc(typName(nb.quelle))}: ${proz(nb.malus)} % weniger Bewohner.</p>`;
}

modul({ name: 'umwelt', kopf: umweltChip });
