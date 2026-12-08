// Render HTML design sources to PNG with Playwright and the local Chrome.
// Usage:
//   node render.js page <html> <out.png> <width> <height> [dpr]
//   node render.js pages <list.json>          list = [{html, out, w, h, dpr}]
//   node render.js elements <html> <outDir> [scales=1,2,3]
//     exports every [data-export] element with a transparent background to
//     <outDir>/@{s}x/<name>.png and writes <outDir>/manifest.raw.json
// Requires the playwright package; set PLAYWRIGHT_PATH and CHROME_PATH if they live elsewhere.
const path = require('path');
const fs = require('fs');
const { chromium } = require(process.env.PLAYWRIGHT_PATH || 'playwright');
const CHROME = process.env.CHROME_PATH || 'C:/Program Files/Google/Chrome/Application/chrome.exe';

async function open(browser, html, width, height, dpr) {
  const ctx = await browser.newContext({ viewport: { width, height }, deviceScaleFactor: dpr });
  const page = await ctx.newPage();
  await page.goto('file:///' + path.resolve(html).replace(/\\/g, '/'), { waitUntil: 'networkidle' });
  await page.evaluate(() => document.fonts.ready);
  await page.waitForTimeout(200);
  return { ctx, page };
}

async function shot(browser, { html, out, w, h, dpr }) {
  const { ctx, page } = await open(browser, html, w, h, dpr || 2);
  fs.mkdirSync(path.dirname(out), { recursive: true });
  const full = await page.evaluate(() => document.documentElement.scrollHeight);
  await page.screenshot({ path: out, clip: { x: 0, y: 0, width: w, height: h || full }, fullPage: !h, timeout: 180000 });
  await ctx.close();
  console.log('page', path.basename(out));
}

(async () => {
  const [mode, a, b, c, d, e] = process.argv.slice(2);
  const browser = await chromium.launch({ executablePath: CHROME });
  try {
    if (mode === 'page') {
      await shot(browser, { html: a, out: b, w: Number(c), h: Number(d), dpr: Number(e || 2) });
    } else if (mode === 'pages') {
      for (const job of JSON.parse(fs.readFileSync(a, 'utf8'))) await shot(browser, job);
    } else if (mode === 'elements') {
      const scales = (c || '1,2,3').split(',').map(Number);
      const manifest = {};
      for (const s of scales) {
        const { ctx, page } = await open(browser, a, 1400, 900, s);
        const items = await page.$$('[data-export]');
        const dir = path.join(b, `@${s}x`);
        fs.mkdirSync(dir, { recursive: true });
        for (const el of items) {
          const meta = await el.evaluate(x => {
            const m = {
              name: x.dataset.export, w: x.offsetWidth, h: x.offsetHeight,
              visible: x.dataset.visible || null, pad: x.dataset.pad || null, slice: x.dataset.slice || null,
              content: x.dataset.content || null, stretch: x.dataset.stretch || null, note: x.dataset.note || null,
            };
            // v2: keep every other data-* attribute too (anchor, pivot, place, frames, group ...)
            for (const [k, v] of Object.entries(x.dataset)) if (!(k in m) && k !== 'export') m[k] = v;
            return m;
          });
          await el.screenshot({ path: path.join(dir, meta.name + '.png'), omitBackground: true, timeout: 180000 });
          manifest[meta.name] = meta;
        }
        await ctx.close();
        console.log(`elements @${s}x:`, items.length);
      }
      fs.writeFileSync(path.join(b, 'manifest.raw.json'), JSON.stringify(manifest, null, 1));
    } else {
      throw new Error('mode must be page, pages or elements');
    }
  } finally {
    await browser.close();
  }
})().catch(err => { console.error(err); process.exit(1); });
