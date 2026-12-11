# News deck app (working name pending)

A regional-first news curator for Tamil Nadu: your district, then the state, India and the world.
Trending topics sit in rings at the top; stories come as a deck of image-led cards you swipe away in any direction.
Every card is written by AI from at least two outlets, checked, and credits its sources.

- Build plan: https://claude.ai/artifact/1bqbXWamWexNTbYv6QL1vv
- Clickable prototype: https://claude.ai/artifact/6sWkpxKjTqDP6TECRYhJCL

## What's here

| Folder | What it is |
|---|---|
| `db/migrations` | Postgres 16 + pgvector schema: outlets, articles, stories, cards, rings, polls, votes, pushes |
| `server/src/jobs` | One scheduled job, `tick`, every 15 min: gather, group, write + check, heat, publish |
| `server/src/jobs/publish.ts` | Writes the feed as static JSON to Cloudflare R2; the app reads it directly (no API server) |
| `db/migrations/002_votes_rpc.sql` | `cast_vote` function: the app votes straight to Supabase |
| `app/` | Flutter app: home with rings + swipe deck, 3 card styles, opened card, ring viewer |

## Running cost: near zero

| Piece | Service | Cost |
|---|---|---|
| Pipeline job, every 15 min | Cloud Run job + Cloud Scheduler | free tier |
| Database (Postgres + pgvector) | Supabase free (500 MB); the job's own traffic keeps it from pausing | free |
| Feed files the app reads | Cloudflare R2 (10 GB, free egress) | free |
| Writing, checking, embeddings | Gemini API key, Flash-Lite, capped per tick | free tier in beta |
| AI fallback when Gemini's free quota runs out | OpenRouter, prepaid credit (`OPENROUTER_API_KEY`, model set by `OPENROUTER_MODEL`) | cents per day, from a $10 top-up |
| Push | Firebase Cloud Messaging | free |
| Votes | Supabase anonymous auth + `cast_vote` | free |

Paid only when it grows: Gemini pay-as-you-go past the free quota, Supabase Pro past 500 MB. Set a ₹100 budget alert on the Google Cloud project.

Chat subscriptions (Claude, ChatGPT, Gemini app) don't include API access, so they're used for building and design work, not for running the pipeline.

## Rules the code keeps

- Three card styles only: **photo**, **number**, **sides** (politics). Two gestures: swipe any way = next, tap = open.
- A card goes live only if every fact is in 2+ sources and quotes match. Politics and risky stories (deaths, courts, communal, breaking) wait for one editor tap.
- **One push per story, ever.** Updates replace the same notification (Android tag / APNs collapse id). Max 3 a day, quiet 10 PM-7 AM except safety. No buttons, counters or poll results in a push.
- Sides are never party colours: near government = ink, neutral = grey, near opposition = white.
- Rings expire after 24 h. No paid rings. Polls pause during election silence (`ELECTION_SILENCE=on`).

## Run it locally

```sh
# database
createdb newsdeck && psql newsdeck -f db/migrations/001_init.sql

# pipeline (needs a Gemini API key from AI Studio and an R2 bucket)
cd server && npm install
export DATABASE_URL=postgres://localhost/newsdeck GEMINI_API_KEY=... \
       R2_ACCOUNT_ID=... R2_ACCESS_KEY_ID=... R2_SECRET_ACCESS_KEY=...
npm run tick           # one full cycle: gather, write, heat, publish

# app
cd app && flutter pub get
flutter run --dart-define=FEED_BASE=https://<your-r2-public-url>
```

## Not built yet

Onboarding and district picker, OTP sign-in for votes, editor approval screen, share-as-image, Tamil audio, Plus subscription, outlet register seed data.
