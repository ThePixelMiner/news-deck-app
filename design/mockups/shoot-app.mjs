// Screenshots the live web app at phone size, swiping through the deck. Run in GitHub Actions.
import { chromium } from 'playwright';
const url = 'https://pub-6dbafb5f5bff48f6bd3ebb4ae13164e5.r2.dev/app/index.html';
const browser = await chromium.launch();
const ctx = await browser.newContext({ viewport: { width: 390, height: 844 }, deviceScaleFactor: 2, geolocation: { latitude: 13.08, longitude: 80.27 }, permissions: ['geolocation'] });
const page = await ctx.newPage();
await page.goto(url, { waitUntil: 'networkidle' });
await page.waitForTimeout(9000);
const n = Number(process.env.SHOTS ?? 10);
for (let i = 0; i < n; i++) {
  await page.screenshot({ path: `shots/app-${String(i).padStart(2, '0')}.png` });
  await page.mouse.move(195, 700); await page.mouse.down();
  for (let k = 1; k <= 10; k++) await page.mouse.move(195, 700 - k * 30, { steps: 2 });
  await page.mouse.up();
  await page.waitForTimeout(1800);
}
await browser.close();
