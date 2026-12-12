// Rypple flow: feed stories, opened story, framing sheet, caught-up.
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
const shot = n => page.screenshot({ path: `shots/r-${n}.png` });
for (let i = 0; i < 5; i++) { await shot(`feed-${i}`); await swipe(); }
// open the story on screen
await page.mouse.click(195, 400); await page.waitForTimeout(3500); await shot('opened');
await page.mouse.wheel(0, 700); await page.waitForTimeout(1200); await shot('opened-2');
await page.mouse.click(30, 30); await page.keyboard.press('Escape'); await page.goBack().catch(() => {}); await page.waitForTimeout(1500);
// framing sheet from the feed bar (just above the pill bar)
await page.mouse.click(200, 735); await page.waitForTimeout(3000); await shot('framing');
await page.keyboard.press('Escape'); await page.mouse.click(195, 100); await page.waitForTimeout(1200);
for (let i = 0; i < 110; i++) await swipe(450);
await page.waitForTimeout(1500); await shot('caughtup');
await browser.close();
