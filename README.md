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
| `server/src/jobs` | Pipeline jobs for Cloud Run: `gather` (every minute), `heat` (every 10 min), `edition` (hourly) |
| `server/src/api` | Feed API (Fastify): `/v1/deck`, `/v1/rings`, `/v1/cards/:id`, `/v1/polls/:id/vote` |
| `app/` | Flutter app: home with rings + swipe deck, 3 card styles, opened card, ring viewer |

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

# server (needs a GCP project with Vertex AI enabled)
cd server && npm install
export DATABASE_URL=postgres://localhost/newsdeck GCP_PROJECT=your-project
npm run job:gather && npm run job:edition && npm run job:heat
npm run dev            # API on :8080

# app
cd app && flutter pub get
flutter run --dart-define=API_BASE=http://10.0.2.2:8080
```

## Not built yet

Onboarding and district picker, OTP sign-in for votes, editor approval screen, share-as-image, Tamil audio, Plus subscription, outlet register seed data.
