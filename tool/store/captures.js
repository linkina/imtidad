// Captures Google Play (1080×1920) depuis la version web : flutter build web --release --no-web-resources-cdn,
// puis node tool/store/serve.js & et node tool/store/captures.js fr docs/store/captures/fr.
// Le SDK Firebase web est servi depuis le paquet npm « firebase » (FIREBASE_JS, dossier node_modules/firebase)
// et aucune requête n'est envoyée au vrai projet Firebase.
const { chromium } = require('playwright');
const lang = process.argv[2] || 'fr';
(async () => {
  const b = await chromium.launch();
  const ctx = await b.newContext({ viewport: { width: 360, height: 640 }, deviceScaleFactor: 3, locale: lang, timezoneId: 'Africa/Casablanca' });
  await ctx.route(/www\.gstatic\.com\/firebasejs\//, (r) => {
    const f = r.request().url().split('/').pop();
    r.fulfill({ path: (process.env.FIREBASE_JS || 'node_modules/firebase') + '/' + f, contentType: 'text/javascript' });
  });
  // Pas de vraie connexion au projet Firebase pendant les captures.
  await ctx.route(/googleapis\.com|firebaseio|apis\.google\.com|accounts\.google\.com/, (r) => r.abort());
  const p = await ctx.newPage();
  p.on('pageerror', e => console.log('E', e.message.slice(0, 200)));
  await p.goto('http://127.0.0.1:8770/');
  await p.evaluate((lang) => {
    const s = (k, v) => localStorage.setItem('flutter.' + k, JSON.stringify(v));
    s('settings.onboarded', true); s('settings.locale', lang); s('settings.themeMode', 'light');
    s('prayer.city', JSON.stringify({ name: 'Rabat', nameAr: 'الرباط', country: 'MA', lat: 34.01325, lon: -6.83255, tz: 'Africa/Casablanca' }));
  }, lang);
  await p.reload();
  await p.waitForTimeout(8000);
  const out = process.argv[3] || '/tmp';
  const rtl = lang === 'ar';
  const tabX = (i) => rtl ? 330 - 60 * i : 30 + 60 * i;
  const only = process.argv[4];
  let shots = [
    ['1-accueil', null],
    ['3-wird', [tabX(1), 600]],
    ['4-hifz', [tabX(2), 600]],
    ['5-adhkar', [tabX(3), 600]],
    ['6-siyam', [tabX(4), 600]],
    // Lecteur, en dernier (il passe le wird en mode page) : onglet Wird →
    // « Page » → « Continuer mon wird » → page suivante (al-Baqara).
    ['2-lecture', [tabX(1), 600], [rtl ? 233 : 127, 327], [rtl ? 133 : 227, 232], ['drag']],
  ];
  if (only) shots = shots.filter(s => s[0].startsWith(only));
  for (const [name, tap, ...more] of shots) {
    await p.reload();
    await p.waitForTimeout(9000);
    if (tap) { await p.mouse.click(tap[0], tap[1]); await p.waitForTimeout(5000); }
    for (const m of more) { if (m[0] === 'drag') { await p.mouse.move(60, 300); await p.mouse.down(); await p.mouse.move(200, 300, { steps: 10 }); await p.mouse.move(320, 300, { steps: 10 }); await p.mouse.up(); } else await p.mouse.click(m[0], m[1]); await p.waitForTimeout(4000); }
    await p.screenshot({ path: `${out}/${name}.png` });
  }
  await b.close();
})();
