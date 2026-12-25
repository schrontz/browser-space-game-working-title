// Kern: Anmeldung und Start. Wird als letzte Datei geladen, wenn alle Module angemeldet sind.
'use strict';

// ---------- Anmeldung ----------
async function zeigeSpiel(session) {
  $('login').hidden = !!session;
  $('spiel').hidden = !session;
  if (session) { $('menue-user').textContent = session.user.email || ''; await ladeRegeln(); await laden(); }
}
$('login-form').addEventListener('submit', async (e) => {
  e.preventDefault();
  $('login-meldung').textContent = '';
  const { error } = await db.auth.signInWithPassword({ email: $('email').value, password: $('passwort').value });
  if (error) $('login-meldung').textContent = 'Einloggen fehlgeschlagen: ' + error.message;
});
$('btn-registrieren').addEventListener('click', async () => {
  $('login-meldung').textContent = '';
  const { data, error } = await db.auth.signUp({ email: $('email').value, password: $('passwort').value });
  if (error) $('login-meldung').textContent = 'Konto anlegen fehlgeschlagen: ' + error.message;
  else if (!data.session) $('login-meldung').textContent = 'Fast geschafft: Bitte bestätige den Link in der E-Mail, die gerade kam. Danach hier einloggen.';
});
$('btn-menue').addEventListener('click', () => ($('menue').hidden = !$('menue').hidden));
$('btn-logout').addEventListener('click', () => db.auth.signOut());
$('btn-neustart').addEventListener('click', () => {
  const b = $('btn-neustart');
  if (b.dataset.sicher) { delete b.dataset.sicher; b.textContent = 'Spiel neu starten'; gewaehlt = null; rufe('spiel_neustart'); }
  else { b.dataset.sicher = '1'; b.textContent = 'Wirklich? Nochmal tippen'; }
});

db.auth.onAuthStateChange((_ereignis, session) => { setTimeout(() => zeigeSpiel(session), 0); });
