/**
 * Builds the Persian tab-by-tab guide (HTML + PDF) for a released version.
 *
 * Screenshots are real captures of the running app (see capture.mjs), taken
 * against a disposable seeded database — never mockups. The auto-release
 * workflow runs this after publishing a version so the website guide always
 * matches the latest release; it can also be run by hand:
 *
 *   GUIDE_VERSION=1.2.5 GUIDE_SHOTS_DIR=/path/to/shots \
 *     node scripts/guide/generate-guide.mjs
 *
 * Env:
 *   GUIDE_VERSION    released version, e.g. 1.2.5 (required)
 *   GUIDE_SHOTS_DIR  folder with <key>.jpg captures from capture.mjs
 *   GUIDE_OUT_DIR    where guide HTML/PDF are written (default: cwd)
 *   GUIDE_CAPTURE    "1" to capture screenshots first (needs the app running
 *                    and seeded; see capture.mjs env)
 */
import { readFileSync, writeFileSync, mkdirSync, existsSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { execFileSync } from 'node:child_process';

const here = dirname(fileURLToPath(import.meta.url));
const version = process.env.GUIDE_VERSION;
if (!version || !/^\d+\.\d+\.\d+$/.test(version)) {
  console.error('GUIDE_VERSION must be set, e.g. GUIDE_VERSION=1.2.5');
  process.exit(1);
}
const shotsDir = process.env.GUIDE_SHOTS_DIR || join(here, 'shots');
const outDir = process.env.GUIDE_OUT_DIR || process.cwd();
mkdirSync(outDir, { recursive: true });

if (process.env.GUIDE_CAPTURE === '1') {
  execFileSync(process.execPath, [join(here, 'capture.mjs')], {
    stdio: 'inherit',
    env: { ...process.env, GUIDE_SHOTS_DIR: shotsDir },
  });
}

const fa = version.replace(/\d/g, (d) => '۰۱۲۳۴۵۶۷۸۹'[Number(d)]);
let html = readFileSync(join(here, 'guide-template.html'), 'utf8');
html = html.replaceAll('{{VERSION_FA}}', fa).replaceAll('{{VERSION}}', version);

const missing = [];
html = html.replace(/src="shot:([a-z0-9-]+)"/g, (whole, key) => {
  const file = join(shotsDir, `${key}.jpg`);
  if (!existsSync(file)) { missing.push(key); return whole; }
  return `src="data:image/jpeg;base64,${readFileSync(file).toString('base64')}"`;
});
if (missing.length) {
  console.error('Missing screenshots:', [...new Set(missing)].join(', '));
  process.exit(1);
}
if (html.includes('{{')) { console.error('Unreplaced placeholder left in guide'); process.exit(1); }

const htmlPath = join(outDir, 'molido-restaurant-guide-fa.html');
writeFileSync(htmlPath, html);
console.log('wrote', htmlPath, html.length, 'bytes, version', version);

// PDF from the same HTML so the two can never drift apart.
const { chromium } = await import('playwright');
const browser = await chromium.launch({ args: ['--no-sandbox', '--disable-dev-shm-usage'] });
const page = await browser.newPage();
await page.goto('file://' + htmlPath, { waitUntil: 'load' });
await page.waitForTimeout(1500);
const pdfPath = join(outDir, 'molido-restaurant-guide-fa.pdf');
await page.pdf({ path: pdfPath, format: 'A4', printBackground: true, margin: { top: '10mm', bottom: '10mm', left: '10mm', right: '10mm' } });
await browser.close();
console.log('wrote', pdfPath);
