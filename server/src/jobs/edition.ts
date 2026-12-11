// Hourly (and when a story changes): write, check and publish cards for stories that need it.
import { q } from '../lib/db.js';
import { writeCard, checkCard } from '../lib/ai.js';
import { config } from '../lib/config.js';

const MIN_SOURCES = 2;

export async function edition() {
  const stories = await q<{ id: string }>(`
    select s.id from stories s
    where s.status = 'gathering'
      and (select count(distinct outlet_id) from articles where story_id = s.id) >= $1
    order by s.heat desc limit $2`, [MIN_SOURCES, config.MAX_WRITES_PER_TICK]);

  const out = { live: 0, editor: 0, rejected: 0 };
  for (const { id } of stories) {
    const reports = await q<{ article_id: string; outlet: string; title: string; body: string; image_url: string | null }>(`
      select a.id as article_id, o.name as outlet, a.title, coalesce(a.body,'') as body, a.image_url
      from articles a join outlets o on o.id = a.outlet_id
      where a.story_id = $1 order by a.published_at desc limit 8`, [id]);

    let draft, promptVersion, check;
    try {
      ({ draft, promptVersion } = await writeCard(reports));
      check = await checkCard(draft, reports);
    } catch (err) {
      console.warn(`write failed for story ${id}:`, (err as Error).message.slice(0, 200));
      continue; // try again next tick
    }
    const passed = check.facts_two_sources && check.quotes_match;
    const needsEditor = draft.risk !== null || draft.style === 'sides';
    const status = !passed ? 'rejected' : needsEditor ? 'needs_editor' : 'live';

    const [prev] = await q<{ v: number }>(`select coalesce(max(version),0) as v from cards where story_id = $1`, [id]);
    const [card] = await q<{ id: string }>(`
      insert into cards (story_id, version, style, headline_en, headline_ta, summary_en, summary_ta,
        big_number, side_govt, side_opp, record_shows, image_url, checks)
      values ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13) returning id`,
      [id, prev.v + 1, draft.style, draft.headline_en, draft.headline_ta, draft.summary_en, draft.summary_ta,
       draft.big_number, draft.side_govt, draft.side_opp, draft.record_shows,
       reports.find(r => r.image_url)?.image_url ?? null,
       JSON.stringify({ ...check, prompt_version: promptVersion })]);
    for (const r of reports) await q(`insert into card_sources values ($1,$2) on conflict do nothing`, [card.id, r.article_id]);

    await q(`update stories set status = $2, topic = $3, risk = $4, scope = $5, district = $6 where id = $1`,
      [id, status, draft.topic, draft.risk, draft.scope, draft.scope === 'local' ? draft.district : null]);
    await q(`delete from rings where story_id = $1`, [id]);
    await q(`insert into rings (story_id, label, slides) values ($1,$2,$3)`,
      [id, draft.headline_en.split(' ').slice(0, 2).join(' '), JSON.stringify(draft.ring_slides)]);

    if (status === 'live') {
      out.live++;
      if (process.env.PUSH_ENABLED === 'on') await (await import('./push.js')).maybePush(id);
    }
    else if (status === 'needs_editor') out.editor++;
    else out.rejected++;
  }
  return out;
}
