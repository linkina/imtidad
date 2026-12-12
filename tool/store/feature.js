// Fabrique docs/store/image-presentation-{fr,en,ar}.png (1024×500).
const { chromium } = require('playwright');
const path = require('path');
(async () => {
  const b = await chromium.launch();
  const root = path.resolve(__dirname, '../..');
  for (const lang of ['fr', 'en', 'ar']) {
    const p = await b.newPage({ viewport: { width: 1024, height: 500 }, deviceScaleFactor: 1 });
    await p.goto(`file://${__dirname}/feature.html?lang=${lang}`);
    await p.evaluate(() => document.fonts.ready);
    await p.waitForTimeout(300);
    await p.screenshot({ path: `${root}/docs/store/image-presentation-${lang}.png` });
    await p.close();
  }
  await b.close();
})();
