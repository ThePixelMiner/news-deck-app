# Setup log

What has been set up for the news deck app, in order, and how to check it. Keys live only in
GitHub repo secrets (Settings > Secrets and variables > Actions); never in code or chat.

## Services

| # | Service | What it holds | Secret names | Status (11 Dec 2026) |
|---|---|---|---|---|
| 1 | Gemini API (AI Studio) | Writes and checks cards, makes embeddings. Model `gemini-3.5-flash-lite`, embeddings `gemini-embedding-001` (768) | `GEMINI_API_KEY` | Working |
| 2 | Supabase project `news-deck`, Mumbai, free plan | Postgres + pgvector 0.8.2: outlets, articles, stories, cards, rings, polls, votes | `DATABASE_URL` (Session pooler link; password letters and numbers only) | Working, tables created |
| 3 | Cloudflare R2 bucket `news-feed`, Asia-Pacific | Static feed JSON the app reads. Public link: `https://pub-6dbafb5f5bff48f6bd3ebb4ae13164e5.r2.dev` (rate-limited; add a custom domain before launch) | `R2_ACCOUNT_ID`, `R2_ACCESS_KEY_ID`, `R2_SECRET_ACCESS_KEY` (token `news-deck-pipeline`, read/write on this bucket only) | Working |
| 4 | Scheduler | GitHub Actions workflow **Tick**, hourly at :07 (free, no card). A tick takes 3-4 min; private repos get 2,000 free minutes a month, so hourly fits and every 30 min does not. For faster updates: make the repo public (unlimited minutes) or move to Cloud Run + Scheduler (needs billing on, stays in free tier) | uses the secrets above | Working |
| - | OpenRouter (optional) | Fallback writer when Gemini's free quota runs out | `OPENROUTER_API_KEY` | Not set |
| - | Firebase (later) | Push notifications | service account, later | Not started |

## Workflows (Actions tab > pick one > Run workflow)

- **Check services**: tests each key and prints only OK / FAIL / NOT SET.
- **Migrate database**: applies new files in `db/migrations/` once each, in order.
- **Probe feeds**: checks whether feed URLs respond with fresh items.
- **Tick**: one full cycle (gather, write + check, heat, publish). Logs end with a line like
  `{"job":"tick","added":8,"live":2,"editor":2,"rejected":3,"files":26}`.

## Where to see the output

- Deck for a district: `https://pub-6dbafb5f5bff48f6bd3ebb4ae13164e5.r2.dev/feed/<district>/<en|ta>/deck.json`
  (districts: chennai, madurai, coimbatore, tiruchirappalli, tirunelveli, salem)
- Rings: same folder, `rings.json`. Opened card: `/cards/<card id>.json`.

## Stories waiting for an editor

Politics (two-sides) cards and risky stories (deaths, courts, communal, breaking) wait with status
`needs_editor`. Until the editor screen is built, approve one in Supabase: Table Editor > `stories` >
set `status` to `live`. It goes out on the next tick.

## AI models

Writer tries `gemini-3.5-flash-lite`, then `gemini-3.1-flash-lite`, then `gemini-3.5-flash`; a busy model
(503) is retried 3 times, a used-up or missing model is skipped, and OpenRouter is the last resort if its
key is set. The writer is given the exact JSON shape it must return.

## News sources

Checked 11 Dec 2026, all returning fresh items: The Hindu (Tamil Nadu, Chennai, Madurai, Coimbatore,
Tiruchi, India, World), Times of India (Chennai, India, World), Oneindia Tamil, BBC Tamil, BBC World,
PIB Chennai. See `db/seed/outlets.sql`.

Not usable yet (no working public feed found): DT Next, Dinamani, Hindu Tamil Thisai, Indian Express
(blocks bots), New Indian Express, News18 Tamil, Puthiya Thalaimurai, Daily Thanthi, Vikatan.

Gaps: no Tamil-language district feeds yet, and every outlet starts as `neutral` on the coverage bar
until a person reviews the list.

## First run (11 Dec 2026)

202 reports gathered from 14 feeds; 2 cards live, 2 waiting for an editor, 3 rejected by the check.
Early cards had the wrong scope (an Israel story tagged Tamil Nadu) because scope came from the first
outlet; the writer now decides scope, district and topic.

## Lessons

- A `@` or brackets in the database password break the link for `psql`. Use letters and numbers only.
- Gemini model names change: `gemini-flash-lite-latest` and `gemini-2.5-flash-lite` were not available on this key. The **Check services** log lists the models the key can use.
- Feed checks run from GitHub, not from Claude's sandbox, because some sites block cloud IPs.
