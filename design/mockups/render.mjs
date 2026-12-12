// Renders cards.html with live headlines/photos from the feed. Run in GitHub Actions (has internet).
import { chromium } from 'playwright';
import { readFileSync, writeFileSync } from 'node:fs';
const base = 'https://pub-6dbafb5f5bff48f6bd3ebb4ae13164e5.r2.dev';
const deck = await (await fetch(`${base}/feed/chennai/en/deck.json`)).json();
const pick = deck.cards.filter(c => c.image_url && !/og-image|logo|emblem/i.test(c.image_url) && !/no common|not available|unrelated/i.test(c.headline)).slice(0, 12);
const data = [];
for (const c of pick) {
  let summary = '';
  try { const f = await (await fetch(`${base}/cards/${c.id}.json`)).json(); summary = (f.card.summary_en || '').split('. ').slice(0, 2).join('. '); } catch {}
  data.push({ why: c.why_here || '', scope: c.scope, sources: c.source_count || 1, deckSummary: c.summary || '', headline: c.headline, image: c.image_url, outlet: (c.outlet || 'The Hindu').split(':')[0], summary: summary.length > 170 ? summary.slice(0, 167) + '…' : summary });
}
// prefer photo-led order: short headlines first for the big styles
data.sort((a, b) => a.headline.length - b.headline.length);
let ta = [];
try { ta = (await (await fetch(`${base}/feed/chennai/ta/deck.json`)).json()).cards.filter(c => c.image_url && !/og-image|logo|emblem/i.test(c.image_url)).slice(0, 16)
  .map(c => ({ headline: c.headline, summary: c.summary || '', why: c.why_here || '', image: c.image_url, outlet: (c.outlet || '').split(':')[0], sources: c.source_count || 1, scope: c.scope, video: c.video || null, topic: c.topic })); } catch {}
const page_ = process.env.PAGE || 'cards.html';
const html = readFileSync(new URL('./' + page_, import.meta.url), 'utf8').replace('<script>', `<script>window.DATA=${JSON.stringify(data).replace(/</g, '\\u003c')};window.TA=${JSON.stringify(ta).replace(/</g, '\\u003c')};</script><script>`);
const browser = await chromium.launch();
const page = await browser.newPage({ viewport: { width: 2280, height: 1300 }, deviceScaleFactor: 1 });
await page.setContent(html, { waitUntil: 'networkidle' });
await page.waitForTimeout(1500);
await page.screenshot({ path: 'card-styles.png', fullPage: true });
await browser.close();
writeFileSync('data.json', JSON.stringify(data, null, 1));
console.log('rendered', data.length, 'cards');
