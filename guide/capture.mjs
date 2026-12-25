/**
 * Captures real screenshots of every screen for the Persian guide.
 *
 * Needs the API (3001) and POS (3010) running against a disposable seeded
 * database (packages/db/prisma/seed.ts). Env: GUIDE_BASE_URL (default
 * http://127.0.0.1:3010), GUIDE_EMAIL, GUIDE_PASSWORD (seed owner),
 * GUIDE_SHOTS_DIR. The ready-menu import step mutates that disposable
 * database on purpose — never point this at a customer's system.
 *
 * IMPORTANT: the Auto release workflow copies guide/capture.mjs from the
 * public releases repo OVER this file before running it. Keep both copies
 * identical, or a fix here alone never reaches the release.
 */
import { chromium } from 'playwright';
import { mkdirSync } from 'node:fs';
const BASE = process.env.GUIDE_BASE_URL || 'http://127.0.0.1:3010';
const OUT = process.env.GUIDE_SHOTS_DIR || '/tmp/molido-guide/shots';
mkdirSync(OUT, { recursive: true });
const browser = await chromium.launch({args:['--no-sandbox','--disable-dev-shm-usage','--disable-gpu']});
const page = await browser.newPage({ viewport: { width: 1280, height: 800 }, locale: 'fa-IR' });
const errors = [];
page.on('console', m => { if (m.type() === 'error') errors.push(m.text()); });
page.on('pageerror', e => errors.push(String(e)));
async function shot(name) {
  await page.waitForTimeout(900);
  await page.screenshot({ path: `${OUT}/${name}.jpg`, type: 'jpeg', quality: 62, animations: 'disabled', timeout: 30000 });
  console.log('shot', name);
}
await page.goto(BASE + '/', { waitUntil: 'domcontentloaded', timeout: 30000 });
await page.waitForSelector('#email', { timeout: 20000 });
await shot('login');
// Manager lands on home (admin.html#wave-j) after sign-in; cashier on pos.html.
// Wait only for the navigation to commit, never for the full load event:
// the home page carries many scripts and food photos, and on a busy
// release runner its load event can pass any fixed timeout even though
// sign-in already succeeded. Retry once for a slow first API answer and
// handle the branch chooser, then fail with the real on-screen reason.
async function signIn() {
  for (let attempt = 1; attempt <= 3; attempt++) {
    await page.fill('#email', process.env.GUIDE_EMAIL || 'owner@molido.local');
    await page.fill('#password', process.env.GUIDE_PASSWORD);
    // noWaitAfter: a plain click waits for the triggered navigation to
    // finish loading, and the home page load event is exactly what timed
    // out on the release runner. We poll the URL ourselves below.
    await page.click('#submit', { noWaitAfter: true });
    try {
      await page.waitForURL(/admin\.html|pos\.html|kds\.html/, { timeout: 30000, waitUntil: 'commit' });
      return;
    } catch {
      const branchVisible = await page.locator('#branchField').isVisible().catch(() => false);
      if (branchVisible) {
        await page.click('#submit', { noWaitAfter: true });
        await page.waitForURL(/admin\.html|pos\.html|kds\.html/, { timeout: 30000, waitUntil: 'commit' });
        return;
      }
      const reason = await page.evaluate(() => document.querySelector('.toast, [role="alert"]')?.textContent?.trim() || '').catch(() => '');
      console.log(`sign-in attempt ${attempt} stayed on ${page.url()} ${reason}`);
      // Session saved but navigation stalled: go straight to the till.
      const hasSession = await page.evaluate(() => Boolean(localStorage.getItem('molido.token'))).catch(() => false);
      if (hasSession) {
        await page.goto(BASE + '/pos.html', { waitUntil: 'domcontentloaded', timeout: 30000 });
        return;
      }
      await page.waitForTimeout(3000);
    }
  }
  throw new Error(`guide sign-in did not leave the login page: ${page.url()}`);
}
await signIn();
if (!/pos\.html/.test(page.url())) await page.goto(BASE + '/pos.html', { waitUntil: 'domcontentloaded', timeout: 30000 });
await page.waitForTimeout(1500);
await shot('pos');
// add first menu tile to cart to show upsell/cart if possible
try {
  const tile = page.locator('.tile, .menu-tile, [data-item-id]').first();
  if (await tile.count()) { await tile.click(); await page.waitForTimeout(800); }
} catch {}
await shot('pos-cart');
await page.goto(BASE + '/kds.html', { waitUntil: 'domcontentloaded', timeout: 30000 });
await shot('kds');
const sections = ['menu','floor','reservations','deliveries','phone','inventory','food-cost','procurement','drawer','bills','books','ledger','settlement','tax','reports','performance','foresight','customers','coupons','review','risk','audit','control','staff','support','inbox','integrations','wave-b','wave-c','wave-d','wave-e','wave-f','wave-h','store','remote-support','appearance'];
for (const id of sections) {
  await page.goto(`${BASE}/admin.html#${id}`, { waitUntil: 'domcontentloaded', timeout: 30000 }).catch(()=>{});
  await page.waitForTimeout(700);
  const active = await page.evaluate(() => document.querySelector('#nav .nav-item.active')?.textContent?.trim() || '');
  console.log(id, '->', active);
  await shot(id);
  if (id === 'menu') await shot('admin');
}
// ready Iranian menu import (disposable DB) then capture menu + pos with photos
try {
  await page.goto(`${BASE}/admin.html#menu`, { waitUntil: 'domcontentloaded', timeout: 30000 });
  await page.waitForTimeout(800);
  const btn = page.getByRole('button', { name: /منوی آماده/ }).first();
  if (await btn.count()) {
    page.once('dialog', d => d.accept());
    await btn.click();
    await page.waitForTimeout(2500);
    // possible in-page confirm
    const confirm = page.getByRole('button', { name: /اضافه کن|تأیید|بله/ }).last();
    if (await confirm.count() && await confirm.isVisible().catch(()=>false)) { await confirm.click().catch(()=>{}); await page.waitForTimeout(2500); }
  }
  await shot('menu-ready');
  await page.goto(BASE + '/pos.html', { waitUntil: 'domcontentloaded', timeout: 30000 });
  await page.waitForTimeout(1500);
  await shot('pos-ready');
} catch (e) { console.log('ready-menu step:', String(e).slice(0,200)); }
console.log('console errors:', errors.length, errors.slice(0,5));
await browser.close();
