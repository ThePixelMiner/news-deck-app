// Every minute: read each outlet's feed, store new articles, attach each to a story.
import { XMLParser } from 'fast-xml-parser';
import { q, toVector } from '../lib/db.js';
import { embed } from '../lib/ai.js';

type Outlet = { id: string; feed_url: string; scope: string; district: string | null };
type Item = { title?: string; link?: string; description?: string; pubDate?: string; enclosure?: { '@_url'?: string } };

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
        const body = stripHtml(it.description ?? '');
        const vec = await embed(`${it.title}\n${body}`);
        await new Promise(r => setTimeout(r, 250)); // stay under the free tier's per-minute limit
        const [a] = await q<{ id: string }>(
          `insert into articles (outlet_id, url, title, body, image_url, published_at, embedding)
           values ($1,$2,$3,$4,$5,$6,$7) returning id`,
          [o.id, it.link, it.title, body, it.enclosure?.['@_url'] ?? null, it.pubDate ? new Date(it.pubDate) : new Date(), toVector(vec)],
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
