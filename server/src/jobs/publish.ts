// Writes the whole feed as static JSON to Cloudflare R2. The app reads these files directly:
// no API server to pay for, and R2 does not charge for egress.
//   feed/<district>/<lang>/deck.json   up to 100 cards, newest first with nearer news boosted
//   feed/<district>/<lang>/rings.json  up to 8 trending rings
//   cards/<id>.json                    the opened card: summary, sources, coverage, poll
import { S3Client, PutObjectCommand } from '@aws-sdk/client-s3';
import { q } from '../lib/db.js';
import { config } from '../lib/config.js';

const r2 = new S3Client({
  region: 'auto',
  endpoint: `https://${config.R2_ACCOUNT_ID}.r2.cloudflarestorage.com`,
  credentials: { accessKeyId: config.R2_ACCESS_KEY_ID, secretAccessKey: config.R2_SECRET_ACCESS_KEY },
});

const put = (key: string, body: unknown, maxAge = 300) =>
  r2.send(new PutObjectCommand({
    Bucket: config.R2_BUCKET, Key: key, Body: JSON.stringify(body),
    ContentType: 'application/json', CacheControl: `public, max-age=${maxAge}`,
  }));

const slug = (d: string) => d.toLowerCase().replace(/[^a-z0-9]+/g, '-');

export async function publish() {
  const live = await q(`
    select distinct on (c.story_id) c.*, s.scope, s.district, s.topic, s.heat,
      (select count(*) from card_sources cs where cs.card_id = c.id)::int as source_count
    from cards c join stories s on s.id = c.story_id
    where s.status = 'live'
    order by c.story_id, c.version desc`);
  const rings = await q(`
    select r.id, r.story_id, r.label, r.slides, s.scope, s.district, s.topic, s.heat,
      (select c.image_url from cards c where c.story_id = r.story_id order by c.version desc limit 1) as image_url
    from rings r join stories s on s.id = r.story_id
    where r.expires_at > now() and s.status = 'live'`);

  // Newest first, with a head start for nearer news: local +6h, Tamil Nadu +3h.
  const boost: Record<string, number> = { local: 6, tn: 3, india: 0, world: 0 };
  const fresh = (c: { created_at: Date; scope: string }) => +c.created_at / 3.6e6 + (boost[c.scope] ?? 0);
  let files = 0;
  for (const district of config.DISTRICTS.split(',').map(d => d.trim())) {
    const mine = live.filter(c => c.scope !== 'local' || c.district === district)
      .sort((a, b) => fresh(b) - fresh(a)).slice(0, 100);
    const myRings = rings.filter(r => r.scope !== 'local' || r.district === district)
      .sort((a, b) => Number(b.scope === 'local') - Number(a.scope === 'local') || b.heat - a.heat).slice(0, 8);
    for (const lang of ['ta', 'en'] as const) {
      await put(`feed/${slug(district)}/${lang}/deck.json`, {
        updated: new Date().toISOString(),
        cards: mine.map(c => ({
          id: c.id, story_id: c.story_id, style: c.style, scope: c.scope, topic: c.topic,
          headline: lang === 'ta' ? c.headline_ta : c.headline_en,
          big_number: c.big_number, side_govt: c.side_govt, side_opp: c.side_opp, record_shows: c.record_shows,
          image_url: c.image_url, source_count: c.source_count, created_at: c.created_at,
        })),
      });
      await put(`feed/${slug(district)}/${lang}/rings.json`, { rings: myRings.map(({ heat, ...r }) => r) });
      files += 2;
    }
  }

  // One file per live card (a few dozen at most), rewritten each tick so sources and polls stay current.
  for (const c of live) {
    const sources = await q(`
      select o.name, o.kind, o.lean, a.url, a.published_at
      from card_sources cs join articles a on a.id = cs.article_id join outlets o on o.id = a.outlet_id
      where cs.card_id = $1 order by a.published_at`, [c.id]);
    const coverage = { govt: 0, neutral: 0, opposition: 0 } as Record<string, number>;
    for (const s of sources) coverage[s.lean]++;
    const [poll] = await q(`
      select id, question_en, question_ta, options from polls
      where story_id = $1 and not paused and now() between opens_at and closes_at`, [c.story_id]);
    await put(`cards/${c.id}.json`, { card: c, sources, coverage, poll: poll ?? null }, 600);
    files++;
  }
  return { files };
}
