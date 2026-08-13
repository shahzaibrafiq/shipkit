# Stack: Next.js + Vercel + Postgres (Supabase)

The most detailed file here, because this exact path has been run end to end on
a live production app. Where something is verified, it says so. Where it is
extrapolated, it says that too.

Applies with light adaptation to: Next.js on Vercel with any Postgres, and
mostly to other React frameworks on Vercel.

## Free-tier shape

| Concern | Service | Notes |
|---|---|---|
| Hosting | Vercel Hobby | Free. Check current terms on commercial use. |
| Database | Supabase free | Pauses after inactivity. Keep-alive job needed. |
| CI | GitHub Actions | Free public, monthly allowance private. |
| Errors | Sentry Developer | Free tier, no card. |
| Deps | Dependabot | Free, often off by default. |
| Analytics | Vercel Web Analytics | Free, opt-in per project. |

**Read Vercel's current terms on commercial use before recommending Hobby for
anything with a paying customer.** This is a licensing question, not a usage
one, and it is the constraint that actually forces an upgrade.

## CLI setup

```bash
npm i -g vercel && vercel login     # browser device flow
gh auth status                       # GitHub CLI, for repo settings + CI
```

Useful and free: `vercel logs` (real request logs), `vercel env ls`,
`vercel ls`, `vercel inspect <url>`, `vercel api <endpoint>` for raw project
JSON. Note `vercel metrics` requires a paid observability add-on; the free logs
cover most needs.

## Environment isolation (do this first)

Vercel has Production / Preview / Development scopes per variable. The default
of ticking everything is what creates the problem.

Check what preview actually has:

```bash
vercel env ls
```

If `DATABASE_URL` is scoped to Preview and points at the production database,
that is the headline finding. Worse if the credential is the admin/owner role,
because that bypasses row-level security entirely.

**The clean fix, when the app supports it:** many Next.js apps can fall back to
an embedded database (PGlite, SQLite) when no connection string is present. If
so, simply removing `DATABASE_URL` from Preview is the entire fix. Free,
nothing to maintain, and impossible to misconfigure later. Verify the fallback
path works before removing anything.

Do the same audit for blob storage, and create a **separate store for preview**
rather than sharing production's:

```bash
vercel blob create-store my-app-preview --access private --environment preview --yes
```

**Removing variables:** `vercel env rm KEY preview` deletes KEY from *all*
environments, not just preview. Remove one, run `vercel env ls`, confirm
production is intact, then continue. This caused a real production incident.

## CI workflow

Job-level env for anything two steps must agree on (a mismatched auth secret
between the server and the test runner shows up as timeouts, not config errors):

```yaml
name: CI
on:
  pull_request: { branches: [main] }
  push:         { branches: [main] }

jobs:
  checks:
    runs-on: ubuntu-latest
    env:
      # Only ever signs sessions against this run's throwaway database.
      AUTH_SECRET: <generated-value>
    steps:
      - uses: actions/checkout@v4
      - uses: actions/setup-node@v4
        with: { node-version: 22, cache: npm }
      - run: npm ci
      - run: npm run lint
      - run: npm run format:check
      - run: npm run typecheck
      - run: npm run test:unit
      - run: npm run build
      - name: Start server
        run: npx next start -p 3101 &
      - name: Wait for server
        run: |
          for i in $(seq 1 30); do
            curl -sf http://localhost:3101 > /dev/null && exit 0
            sleep 1
          done
          echo "server did not start" >&2; exit 1
      - run: npm run test:e2e
```

## Migrations

If the project has both an ORM schema file and a hand-written DDL string, they
have drifted. Diff tables, columns, **and indexes** before generating anything.
Index drift is the common one and the easy one to miss.

Baselining an existing production database with drizzle-kit specifically: the
tracking table is `drizzle.__drizzle_migrations` (its own schema, not `public`),
keyed by a sha256 of the migration file with a millisecond timestamp matching
`drizzle/meta/_journal.json`. Read the tool's own dialect source to confirm
rather than trusting any snippet, including this one.

If migrations are applied at runtime in any environment, add the migrations
directory to `outputFileTracingIncludes` in `next.config.mjs`. The bundler will
otherwise miss files read through a dynamically-built path, and every request
in that environment 500s. Verify in `.next/**/*.nft.json` that the files are
listed.

## Sentry

Three runtimes need initializing: `instrumentation.ts` (node + edge),
`instrumentation-client.ts` (browser), and `app/global-error.tsx` for crashes
in the root layout. Wrap `next.config.mjs` with `withSentryConfig`.

Source map upload needs `SENTRY_AUTH_TOKEN`; without it error capture still
works fully, traces are just minified. Fine to defer.

## Vercel Analytics

Gate the component on `process.env.VERCEL`, not on `NODE_ENV`. `next start`
sets `NODE_ENV=production` everywhere including local and CI, so the SDK tries
to load a Vercel-only script and 404s on every page off-platform. Since the
component sits in the root layout, this affects the entire app.

```tsx
{process.env.VERCEL ? <Analytics /> : null}
```

## Supabase specifics

- **Free tier pauses after inactivity.** Add a scheduled job (`vercel.json`
  cron) hitting a route that runs `SELECT 1`. Add that route to the auth
  middleware's public list, or the cron gets redirected to the login page and
  silently does nothing.
- **Connection pooling.** Serverless plus a transaction pooler needs
  `prepare: false`. If a page fires many concurrent queries, the pool max must
  exceed that fan-out or requests queue and eventually time out. A page issuing
  8 parallel queries against a pool of 3 will hang, and it will look like a
  database problem rather than a config one.
- **Row-level security does not apply to owner/superuser roles.** If the app
  connects as the owner, RLS policies do nothing. A separate restricted role is
  required for them to have any effect.
- Run migration/baseline SQL in the Supabase dashboard SQL Editor. It may warn
  about creating a table without RLS; for a migration-tracking table that
  contains no user data and is not exposed through the API, that warning is
  safe to accept.

## Health endpoint

`app/api/health/route.ts`, `export const dynamic = "force-dynamic"`, one
`SELECT 1`, return 200 with a small JSON body or 503 on failure. Add the path
to the middleware's public list so an uptime monitor can reach it without a
session.
