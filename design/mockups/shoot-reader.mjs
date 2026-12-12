// Inshorts-style reader: three stories, opened story, back, explore sheet.
import { chromium } from 'playwright';
const url = 'https://pub-6dbafb5f5bff48f6bd3ebb4ae13164e5.r2.dev/app/index.html';
const browser = await chromium.launch();
const ctx = await browser.newContext({ viewport: { width: 390, height: 844 }, deviceScaleFactor: 2, geolocation: { latitude: 13.08, longitude: 80.27 }, permissions: ['geolocation'] });
const page = await ctx.newPage();
await page.goto(url, { waitUntil: 'networkidle' });
await page.waitForTimeout(10000);
const swipe = async (wait = 2200) => {
  await page.mouse.move(195, 640); await page.mouse.down();
  for (let k = 1; k <= 12; k++) await page.mouse.move(195, 640 - k * 45, { steps: 2 });
  await page.mouse.up(); await page.waitForTimeout(wait);
};
const shot = n => page.screenshot({ path: `shots/i-${n}.png` });
for (let i = 0; i < 3; i++) { await shot(`feed-${i}`); await swipe(); }
await page.mouse.click(195, 400); await page.waitForTimeout(3500); await shot('opened');
await page.mouse.click(32, 52); await page.waitForTimeout(1500);
await page.mouse.click(330, 26); await page.waitForTimeout(2000); await shot('explore');
await browser.close();
