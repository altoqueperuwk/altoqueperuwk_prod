const { chromium } = require('C:/Users/Lenovo/.cache/codex-runtimes/codex-primary-runtime/dependencies/node/node_modules/playwright');
const fs = require('node:fs/promises');
const path = require('node:path');
const { pathToFileURL } = require('node:url');
(async () => {
  const browser = await chromium.launch({ headless: true, channel: 'msedge' });
  try {
    const page = await browser.newPage();
    const errors = [], checks = [];
    page.on('pageerror', error => errors.push(error.message));
    await page.goto(pathToFileURL(path.join(__dirname, 'manual-atc-tarjetas-erroneas.html')).href);
    for (const width of [1200, 768, 375]) {
      await page.setViewportSize({ width, height: 900 });
      checks.push(await page.evaluate(() => ({ width: innerWidth, overflow: document.documentElement.scrollWidth > innerWidth, images: [...document.images].every(image => image.complete && image.naturalWidth > 0) })));
    }
    await page.getByRole('button', { name: '3 · Sustento', exact: true }).click();
    checks.push({ step: await page.locator('#step-count').textContent(), sustentoVisible: await page.locator('[data-content="2"]').isVisible() });
    await page.locator('#theme').click();
    checks.push({ dark: await page.locator('body').evaluate(element => element.classList.contains('dark')) });
    await page.setViewportSize({ width: 1200, height: 900 });
    await page.screenshot({ path: path.join(__dirname, 'manual-preview.png'), fullPage: true });
    await page.emulateMedia({ media: 'print' });
    checks.push({ printShowsAllSteps: await page.locator('[data-content]:visible').count() });
    await fs.writeFile(path.join(__dirname, 'verificacion-manual.json'), JSON.stringify({ errors, checks }, null, 2));
    console.log(JSON.stringify({ errors, checks }));
    if (errors.length || checks.some(check => check.overflow || check.images === false) || checks.at(-1).printShowsAllSteps !== 4) process.exitCode = 1;
  } finally { await browser.close(); }
})().catch(error => { console.error(error.message); process.exitCode = 1; });
