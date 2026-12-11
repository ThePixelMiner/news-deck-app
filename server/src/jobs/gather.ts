// Every minute: read each outlet's feed, store new articles, attach each to a story.
import { XMLParser } from 'fast-xml-parser';
import { q, toVector } from '../lib/db.js';
import { embed } from '../lib/ai.js';

type Outlet = { id: string; feed_url: string; scope: string; district: string | null };
type Item = { title?: string; link?: string; description?: string; pubDate?: string; [k: string]: unknown };

const parser = new XMLParser({ ignoreAttributes: false });
const SAME_STORY = 0.18; // cosine distance; tune on real data

export async function gather() {
  const outlets = await q<Outlet>(`select id, feed_url, scope, district from outlets where active`);
  let added = 0;
  for (const o of outlets) {
    try {
      const xml = await (await fetch(o.feed_url, { signal: AbortSignal.timeout(10_000), headers: { 'User-Agent': 'Mozilla/5.0 (news-deck)' } })).text();
      const items: Item[] = [parser.parse(xml)?.rss?.channel?.item ?? []].flat();
      for (const it of items.slice(0, Number(process.env.ITEMS_PER_FEED ?? 15))) {
        if (!it.link || !it.title) continue;
        const exists = await q(`select 1 from articles where url = $1`, [it.link]);
        if (exists.length) continue;
        const body = stripHtml(String(it.description ?? ''));
        const image = feedImage(it) ?? await pageImage(it.link);
        const vec = await embed(`${it.title}\n${body}`);
        await new Promise(r => setTimeout(r, 250)); // stay under the free tier's per-minute limit
        const [a] = await q<{ id: string }>(
          `insert into articles (outlet_id, url, title, body, image_url, published_at, embedding)
           values ($1,$2,$3,$4,$5,$6,$7) returning id`,
          [o.id, it.link, it.title, body, image, it.pubDate ? new Date(it.pubDate) : new Date(), toVector(vec)],
        );
        await attachToStory(a.id, vec, o);
        added++;
      }
      await q(`update outlets set last_polled = now() where id = $1`, [o.id]);
    } catch (err) {
      console.warn(`gather failed for ${o.feed_url}:`, (err as Error).message);
    }
  }
  return { added };
}

// The outlet's own preview photo: from the feed item if it carries one, else the article page's og:image.
function feedImage(it: Item): string | null {
  for (const k of ['media:content', 'media:thumbnail', 'enclosure', 'image']) {
    for (const v of [it[k]].flat()) {
      const url = typeof v === 'string' ? v : (v as Record<string, unknown> | undefined)?.['@_url'];
      if (typeof url === 'string' && /^https?:/.test(url)) return url;
    }
  }
  const m = String(it.description ?? '').match(/<img[^>]+src=["']([^"']+)/i);
  return m?.[1]?.startsWith('http') ? m[1] : null;
}

async function pageImage(url: string): Promise<string | null> {
  try {
    const res = await fetch(url, { signal: AbortSignal.timeout(5_000), headers: { 'User-Agent': 'Mozilla/5.0 (news-deck)' } });
    const html = (await res.text()).slice(0, 200_000);
    const m = html.match(/<meta[^>]+property=["']og:image["'][^>]+content=["']([^"']+)/i)
      ?? html.match(/<meta[^>]+content=["']([^"']+)["'][^>]+property=["']og:image["']/i);
    return m?.[1]?.startsWith('http') ? m[1].replace(/&amp;/g, '&') : null;
  } catch { return null; }
}

async function attachToStory(articleId: string, vec: number[], o: Outlet) {
  const v = toVector(vec);
  const [near] = await q<{ id: string; d: number }>(
    `select id, centroid <=> $1 as d from stories
     where status not in ('rejected','expired') and last_update > now() - interval '48 hours'
     order by centroid <=> $1 limit 1`,
    [v],
  );
  let storyId = near && near.d < SAME_STORY ? near.id : null;
  if (!storyId) {
    const [s] = await q<{ id: string }>(
      `insert into stories (scope, district, centroid) values ($1,$2,$3) returning id`,
      [o.scope, o.district, v],
    );
    storyId = s.id;
  }
  await q(`update articles set story_id = $1 where id = $2`, [storyId, articleId]);
  // Keep the centroid as the mean of its articles, and mark for a re-write.
  await q(
    `update stories set last_update = now(),
       centroid = (select avg(embedding) from articles where story_id = $1),
       status = case when status = 'live' then 'gathering' else status end
     where id = $1`,
    [storyId],
  );
}

const stripHtml = (s: string) => s.replace(/<[^>]+>/g, ' ').replace(/\s+/g, ' ').trim();

// Live cards without a photo: try the source articles' preview photos (a few per tick).
export async function backfillImages() {
  // An image an outlet reuses on 3+ articles is its stock placeholder (logo, emblem), not a news photo: drop it.
  await q(`update articles set image_url = null where image_url in (
    select image_url from articles where image_url is not null group by image_url having count(*) >= 3)`);
  await q(`update cards set image_url = null where image_url is not null and image_url not in (
    select image_url from articles where image_url is not null)`);
  const cards = await q<{ id: string }>(`
    select c.id from cards c join stories s on s.id = c.story_id
    where s.status = 'live' and c.image_url is null order by c.created_at desc limit 40`);
  let images = 0;
  for (const c of cards) {
    const srcs = await q<{ id: string; url: string; image_url: string | null }>(`
      select a.id, a.url, a.image_url from card_sources cs join articles a on a.id = cs.article_id
      where cs.card_id = $1 order by a.published_at desc limit 3`, [c.id]);
    let img = srcs.find(s => s.image_url)?.image_url ?? null;
    for (const s of srcs) {
      if (img) break;
      img = await pageImage(s.url);
      if (img) await q(`update articles set image_url = $2 where id = $1`, [s.id, img]);
    }
    if (img) { await q(`update cards set image_url = $2 where id = $1`, [c.id, img]); images++; }
  }
  return { images };
}
