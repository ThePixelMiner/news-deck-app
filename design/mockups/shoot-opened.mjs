// Opens a story in the live web app and scrolls through it (trust screens). Run in GitHub Actions.
import { chromium } from 'playwright';
const url = 'https://pub-6dbafb5f5bff48f6bd3ebb4ae13164e5.r2.dev/app/index.html';
const browser = await chromium.launch();
const ctx = await browser.newContext({ viewport: { width: 390, height: 844 }, deviceScaleFactor: 2, locale: 'en-IN', geolocation: { latitude: 13.08, longitude: 80.27 }, permissions: ['geolocation'] });
const page = await ctx.newPage();
await page.goto(url, { waitUntil: 'networkidle' });
await page.waitForTimeout(9000);
const skip = Number(process.env.SKIP ?? 0);
for (let i = 0; i < skip; i++) {
  await page.mouse.move(195, 700); await page.mouse.down();
  for (let k = 1; k <= 10; k++) await page.mouse.move(195, 700 - k * 30, { steps: 2 });
  await page.mouse.up(); await page.waitForTimeout(1500);
}
await page.screenshot({ path: 'shots/o-00.png' });
await page.mouse.click(120, 560); await page.waitForTimeout(3500);
for (let i = 1; i <= 5; i++) {
  await page.screenshot({ path: `shots/o-0${i}.png` });
  await page.mouse.wheel(0, 600); await page.waitForTimeout(1200);
}
await browser.close();
