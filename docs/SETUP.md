# Setup log

What has been set up for the news deck app, in order, and how to check it. Keys live only in
GitHub repo secrets (Settings > Secrets and variables > Actions); never in code or chat.

> **12 Dec 2026: the pipeline moved.** It now lives in the public repo
> [ThePixelMiner/news-deck-pipeline](https://github.com/ThePixelMiner/news-deck-pipeline) (free unlimited run
> time) and runs every 15 minutes there, with its own copy of the 5 secrets. The `server/` and `db/` folders
> and the Tick/Migrate workflows in this private repo are an old copy, kept manual-only; change the pipeline
> in the public repo. Story matching (embeddings) now runs on the runner with LaBSE: Gemini's free tier
> allows only 1,000 embeddings a day. Writing stays on Gemini, 12 stories per run.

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
- **Build web app**: builds the Flutter app for the web and uploads it to the bucket under `app/`.
  Runs by itself on every push that changes `app/`, or by hand.

## Where to see the output

- Deck for a district: `https://pub-6dbafb5f5bff48f6bd3ebb4ae13164e5.r2.dev/feed/<district>/<en|ta>/deck.json`
  (districts: chennai, madurai, coimbatore, tiruchirappalli, tirunelveli, salem)
- Rings: same folder, `rings.json`. Opened card: `/cards/<card id>.json`.

## Web app

- Open on any phone or computer: https://pub-6dbafb5f5bff48f6bd3ebb4ae13164e5.r2.dev/app/index.html
- It reads the feed from the same bucket, so new cards show up after each hourly Tick.
- On a wide screen it sits in a phone-width frame.
- The r2.dev link is rate-limited by Cloudflare and meant for testing. For launch, put a custom domain on the bucket.
- Checked 11 Dec 2026: rings, Tamil number card, opened card (summary, coverage bar, sources, how it was made).

## Stories waiting for an editor

Politics (two-sides) cards and risky stories (deaths, courts, communal, breaking) wait with status
`needs_editor`. Until the editor screen is built, approve one in Supabase: Table Editor > `stories` >
set `status` to `live`. It goes out on the next tick.

## AI models

Writer tries `gemini-3.5-flash-lite`, then `gemini-3.1-flash-lite`, then `gemini-3.5-flash`; a busy model
(503) is retried 3 times, a used-up or missing model is skipped, and OpenRouter is the last resort if its
key is set. The writer is given the exact JSON shape it must return.

## News sources

21 feeds. Checked 11 Dec 2026, all returning fresh items:
- English: The Hindu (Tamil Nadu, Chennai, Madurai, Coimbatore, Tiruchi, India, World), Times of India
  (Chennai, India, World), New Indian Express (TN), NDTV (Top stories, South), Hindustan Times (India, World),
  BBC World, PIB Chennai.
- Tamil: Dinamani (Tamil Nadu), Vikatan, Oneindia Tamil, BBC Tamil.
See `db/migrations/003_seed_outlets.sql` and `004_more_outlets.sql`.

Not usable yet: DT Next, Daily Thanthi, News18 Tamil, Puthiya Thalaimurai (no public feed found, 404),
Indian Express (403, blocks bots), Hindu Tamil Thisai. Google News search feeds work per district but
link through Google and carry no story text; not used for now.

Single-source cards are allowed (Balaji, 11 Dec): labelled "1 source only" in the app, rewritten as a
2-source card when a second outlet reports the story. Single-source politics goes to an editor.
Turn off with the `MIN_SOURCES=2` env on the Tick workflow.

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
