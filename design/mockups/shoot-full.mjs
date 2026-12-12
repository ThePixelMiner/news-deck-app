// Full-screen feed: the cover, a few stories, then a tap to show the controls.
import { chromium } from 'playwright';
const url = 'https://pub-6dbafb5f5bff48f6bd3ebb4ae13164e5.r2.dev/app/index.html';
const browser = await chromium.launch();
const ctx = await browser.newContext({ viewport: { width: 390, height: 844 }, deviceScaleFactor: 2, geolocation: { latitude: 13.08, longitude: 80.27 }, permissions: ['geolocation'] });
const page = await ctx.newPage();
await page.goto(url, { waitUntil: 'networkidle' });
await page.waitForTimeout(9000);
const swipe = async () => {
  await page.mouse.move(195, 760); await page.mouse.down();
  for (let k = 1; k <= 10; k++) await page.mouse.move(195, 760 - k * 35, { steps: 2 });
  await page.mouse.up(); await page.waitForTimeout(2200);
};
const n = Number(process.env.SHOTS ?? 8);
for (let i = 0; i < n; i++) {
  await page.screenshot({ path: `shots/full-${String(i).padStart(2, '0')}.png` });
  await swipe();
}
await page.mouse.click(195, 560); await page.waitForTimeout(900);
await page.screenshot({ path: 'shots/full-controls.png' });
await browser.close();
