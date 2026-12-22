/**
 * Captures real screenshots of every screen for the Persian guide.
 *
 * Needs the API (3001) and POS (3010) running against a disposable seeded
 * database (packages/db/prisma/seed.ts). Env: GUIDE_BASE_URL (default
 * http://127.0.0.1:3010), GUIDE_EMAIL, GUIDE_PASSWORD (seed owner),
 * GUIDE_SHOTS_DIR. The ready-menu import step mutates that disposable
 * database on purpose — never point this at a customer's system.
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
  await page.screenshot({ path: `${OUT}/${name}.jpg`, type: 'jpeg', quality: 62 });
  console.log('shot', name);
}
await page.goto(BASE + '/', { waitUntil: 'networkidle' });
await shot('login');
await page.fill('#email', process.env.GUIDE_EMAIL || 'owner@molido.local');
await page.fill('#password', process.env.GUIDE_PASSWORD);
await page.click('#submit');
await page.waitForURL(/pos\.html/, { timeout: 20000 });
await page.waitForTimeout(1500);
await shot('pos');
// add first menu tile to cart to show upsell/cart if possible
try {
  const tile = page.locator('.tile, .menu-tile, [data-item-id]').first();
  if (await tile.count()) { await tile.click(); await page.waitForTimeout(800); }
} catch {}
await shot('pos-cart');
await page.goto(BASE + '/kds.html', { waitUntil: 'networkidle' });
await shot('kds');
const sections = ['menu','floor','reservations','deliveries','phone','inventory','food-cost','procurement','drawer','bills','books','ledger','settlement','tax','reports','performance','foresight','customers','coupons','review','risk','audit','control','staff','support','inbox','integrations','wave-b','wave-c','wave-d','wave-e','wave-f','wave-h','store','remote-support','appearance'];
for (const id of sections) {
  await page.goto(`${BASE}/admin.html#${id}`, { waitUntil: 'networkidle' }).catch(()=>{});
  await page.waitForTimeout(700);
  const active = await page.evaluate(() => document.querySelector('#nav .nav-item.active')?.textContent?.trim() || '');
  console.log(id, '->', active);
  await shot(id);
  if (id === 'menu') await shot('admin');
}
// ready Iranian menu import (disposable DB) then capture menu + pos with photos
try {
  await page.goto(`${BASE}/admin.html#menu`, { waitUntil: 'networkidle' });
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
  await page.goto(BASE + '/pos.html', { waitUntil: 'networkidle' });
  await page.waitForTimeout(1500);
  await shot('pos-ready');
} catch (e) { console.log('ready-menu step:', String(e).slice(0,200)); }
console.log('console errors:', errors.length, errors.slice(0,5));
await browser.close();
