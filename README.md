# Signal — anonymous stranger chat

A free, two-person random-chat app: `index.html` (frontend) + Supabase (free
backend for matching and live messages). Deploys to Vercel.

## 1. Create a free Supabase project
1. Go to supabase.com → New project (free tier is enough for this).
2. Open **SQL Editor** → paste the contents of `setup.sql` → Run.
   This creates the tables, the matching function, and turns on Realtime.
3. Open **Settings → API**. Copy:
   - **Project URL**
   - **anon public** key (NOT the `service_role` key — never expose that one)

## 2. Connect the frontend
Open `index.html`, find these two lines near the top of the `<script>` block,
and paste in your values:

```js
const SUPABASE_URL = "https://YOUR-PROJECT.supabase.co";
const SUPABASE_ANON_KEY = "YOUR-ANON-PUBLIC-KEY";
```

## 3. Deploy to Vercel (free)
Easiest path, no CLI:
1. Push this folder to a GitHub repo (just `index.html` is enough — it's a
   static site, no build step).
2. vercel.com → **Add New Project** → import that repo → Deploy.
3. Framework preset: "Other" / static — Vercel will serve `index.html` as-is.

Or with the CLI, from this folder:
```bash
npm i -g vercel
vercel --prod
```

You'll get a free `yourapp.vercel.app` URL immediately. A custom domain
(like `.bd`) is optional and not free, but not required to test this.

## How matching works
- Each visitor gets a random id for that browser tab only (`crypto.randomUUID()`) — no accounts.
- `find_or_create_match` is a single Postgres function: it atomically either
  pairs you with someone already waiting, or puts you in the queue. This
  avoids two people both thinking they matched a third person.
- Once paired, both sides get a `room` row and subscribe to Supabase Realtime
  for new `messages` in that room — that's the live chat.
- Leaving/closing the tab marks the room `ended` so the other person sees
  "they left."

## What's intentionally left out (add if you need it)
- **Reports** are inserted into a `reports` table but nobody reviews them —
  hook up an email/Slack webhook or a small admin page to read that table.
- **Bot/age checks**: the original site's "quick check" and age gate aren't
  implemented here — add a simple confirm screen if you want one.
- **Saved chats / friends list**: not included; this is the minimal
  "match → chat → leave" loop.
- **Cleanup job**: old `rooms`/`messages`/`waiting_queue` rows aren't
  auto-deleted. For a real launch, add a scheduled Supabase Edge Function
  (or pg_cron) that deletes ended rooms and their messages after a few
  minutes, so nothing lingers.
- Supabase's free tier pauses a project after a week of no traffic — the
  first visit after a pause takes a few extra seconds to wake it up.

## Design
Different from twostrangers.bd's mint/cream look on purpose: dark slate
background, an ember-orange accent, and a "tuning in" dial motif instead of
a green brand mark — searching for a stranger is framed like finding a
signal rather than a plain loading spinner.
