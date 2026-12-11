// Feed API for the app. Read-only except votes. Runs on Cloud Run, Mumbai.
import Fastify from 'fastify';
import { z } from 'zod';
import { q } from '../lib/db.js';
import { config } from '../lib/config.js';

const app = Fastify({ logger: true });

const DeckQuery = z.object({
  district: z.string().min(2),
  lang: z.enum(['ta', 'en']).default('ta'),
  after: z.string().datetime().optional(),   // cursor: created_at of the last card seen
});

// The deck: local first, then Tamil Nadu, India, World, newest within each, styles mixed by the app.
app.get('/v1/deck', async (req) => {
  const { district, lang, after } = DeckQuery.parse(req.query);
  const rows = await q(`
    select distinct on (c.story_id)
      c.id, c.story_id, c.style, s.scope, s.district,
      case when $2 = 'ta' then c.headline_ta else c.headline_en end as headline,
      c.big_number, c.side_govt, c.side_opp, c.record_shows, c.image_url, c.created_at,
      (select count(*) from card_sources cs where cs.card_id = c.id)::int as source_count
    from cards c join stories s on s.id = c.story_id
    where s.status = 'live' and (s.scope <> 'local' or s.district = $1)
      and ($3::timestamptz is null or c.created_at < $3)
    order by c.story_id, c.version desc`, [district, lang, after ?? null]);
  const rank = { local: 0, tn: 1, india: 2, world: 3 } as Record<string, number>;
  rows.sort((a, b) => rank[a.scope] - rank[b.scope] || +b.created_at - +a.created_at);
  return { cards: rows.slice(0, 30) };
});

app.get('/v1/rings', async (req) => {
  const { district, lang } = DeckQuery.pick({ district: true, lang: true }).parse(req.query);
  return { rings: await q(`
    select r.id, r.story_id, r.label, r.slides, s.scope, s.topic
    from rings r join stories s on s.id = r.story_id
    where r.expires_at > now() and s.status = 'live' and (s.scope <> 'local' or s.district = $1)
    order by (s.scope = 'local') desc, s.heat desc limit 8`, [district]), lang };
});

// The opened card: summary, who's covering it, sources, poll, how it was made.
app.get('/v1/cards/:id', async (req, reply) => {
  const { id } = z.object({ id: z.string().uuid() }).parse(req.params);
  const [card] = await q(`select c.*, s.scope, s.topic from cards c join stories s on s.id = c.story_id where c.id = $1`, [id]);
  if (!card) return reply.code(404).send({ error: 'not found' });
  const sources = await q(`
    select o.name, o.kind, o.lean, a.url, a.published_at
    from card_sources cs join articles a on a.id = cs.article_id join outlets o on o.id = a.outlet_id
    where cs.card_id = $1 order by a.published_at`, [id]);
  const coverage = { govt: 0, neutral: 0, opposition: 0 } as Record<string, number>;
  for (const s of sources) coverage[s.lean]++;
  const [poll] = config.ELECTION_SILENCE === 'on' ? [] : await q(`
    select id, question_en, question_ta, options from polls
    where story_id = $1 and not paused and now() between opens_at and closes_at`, [card.story_id]);
  return { card, sources, coverage, poll: poll ?? null };
});

// One vote per verified reader; results come back split by their district and the whole state.
app.post('/v1/polls/:id/vote', async (req, reply) => {
  const { id } = z.object({ id: z.string().uuid() }).parse(req.params);
  const { readerId, option } = z.object({ readerId: z.string().uuid(), option: z.number().int().min(0) }).parse(req.body);
  const [reader] = await q<{ district: string; phone_hash: string | null }>(`select district, phone_hash from readers where id = $1`, [readerId]);
  if (!reader?.phone_hash) return reply.code(403).send({ error: 'verify your phone to vote' });
  await q(`insert into votes (poll_id, reader_id, option_index, district) values ($1,$2,$3,$4) on conflict do nothing`,
    [id, readerId, option, reader.district]);
  const results = await q(`
    select option_index, count(*)::int as all_votes,
           count(*) filter (where district = $2)::int as district_votes
    from votes where poll_id = $1 group by option_index order by option_index`, [id, reader.district]);
  return { results };
});

app.get('/healthz', async () => ({ ok: true }));

app.listen({ port: config.PORT, host: '0.0.0.0' });
