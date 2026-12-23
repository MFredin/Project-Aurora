// Rasterises icons and imagery, and prints the guide. Run after build.py.
const fs = require('fs'), path = require('path');
const { chromium } = require('playwright');
const R = __dirname;
(async () => {
  const browser = await chromium.launch();
  const page = await browser.newPage();
  async function png(src, out, w, h) {
    const data = 'data:image/svg+xml;base64,' + fs.readFileSync(path.join(R, src)).toString('base64');
    await page.setViewportSize({ width: w, height: h });
    await page.setContent(`<body style="margin:0"><img src="${data}" style="display:block;width:${w}px;height:${h}px">`);
    fs.mkdirSync(path.dirname(path.join(R, out)), { recursive: true });
    await page.screenshot({ path: path.join(R, out), omitBackground: true });
  }
  for (const s of [64, 128, 180, 192, 256, 512, 1024]) await png('icons/src/app-icon.svg', `icons/app-icon-${s}.png`, s, s);
  for (const s of [180, 1024]) await png('icons/src/app-icon-square.svg', `icons/app-icon-square-${s}.png`, s, s);
  for (const s of [192, 512]) await png('icons/src/app-icon-maskable.svg', `icons/app-icon-maskable-${s}.png`, s, s);
  for (const s of [16, 32, 48]) await png('icons/src/favicon.svg', `icons/favicon-${s}.png`, s, s);
  await png('imagery/social-card.svg', 'imagery/social-card.png', 1200, 630);
  // The app's copies.
  const A = '../aurora_reader_flutter';
  for (const m of ['light', 'dark']) {
    for (const n of ['world-tree', 'huginn', 'muninn']) await png(`imagery/${n}-${m}.svg`, `${A}/assets/brand/${n}-${m}.png`, 600, 660);
  }
  await png('logos/ravnory-pair-color.svg', `${A}/assets/brand/pair-light.png`, 400, 400);
  await png('logos/ravnory-pair-color-on-dark.svg', `${A}/assets/brand/pair-dark.png`, 400, 400);
  await png('icons/src/favicon.svg', `${A}/web/favicon.png`, 32, 32);
  for (const s of [192, 512]) {
    await png('icons/src/app-icon.svg', `${A}/web/icons/Icon-${s}.png`, s, s);
    await png('icons/src/app-icon-maskable.svg', `${A}/web/icons/Icon-maskable-${s}.png`, s, s);
  }
  await png('icons/src/app-icon-square.svg', `${A}/web/icons/apple-touch-icon.png`, 180, 180);
  const guide = path.join(R, 'guide/guide.html');
  if (fs.existsSync(guide)) {
    await page.setViewportSize({ width: 1123, height: 794 });
    await page.goto('file://' + guide);
    await page.evaluate(() => document.fonts.ready);
    await page.pdf({ path: path.join(R, 'guide/Ravnory-Brand-Guide.pdf'), width: '1123px', height: '794px', printBackground: true });
  }
  await browser.close();
})();
