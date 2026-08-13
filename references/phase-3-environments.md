# Phase 3: Environment isolation

Usually the most dangerous finding in the whole audit, and almost never the one
they were worried about. Take it seriously even if they shrug.

The question is simple: **can a non-production environment reach production
data?** If yes, every preview deployment, every test run, and every local
experiment is one bad line away from touching real user records.

## Why this happens so often

Hosting platforms make it easy. You add a database URL, the UI offers
checkboxes for Production / Preview / Development, and ticking all three is the
path of least resistance. It works immediately, nothing warns you, and the
consequence is invisible until the day it is not.

Real case: a live app had carefully-built row-level security enforcing tenant
isolation. Every preview deployment connected to the production database using
the *admin* credential. Admin and table-owner roles bypass row-level security
entirely, so the app's main safety mechanism did nothing on any preview URL.
Both halves were individually sensible. Together they cancelled out.

That is the shape to look for: two reasonable decisions that combine into a
hole.

## What to check, per environment

For local, preview/staging, and production, establish:

| Resource | Question |
|---|---|
| Database | Same instance as prod? Which credential? Admin or restricted? |
| File/blob storage | Same bucket? Can it overwrite real uploads? |
| Auth | Same user pool? Same session secret? |
| Email | Does non-prod send to real addresses? |
| Payments | Test keys or live keys? |
| Background jobs | Shared queue? Could a test job process a real item? |
| Third-party APIs | Sandbox or live? Rate limits shared? |

Email and payments are worth explicit attention. A staging environment that
sends real emails to real customers is a support incident, not a technical
one, and it is common.

## Fixing it

Preference order:

1. **Separate instance per environment.** Cleanest. Many providers offer a free
   second database. Costs nothing, no ambiguity.
2. **Embedded/local database for non-production.** If the app can run on
   SQLite, an in-process Postgres, or similar when no connection string is
   present, then simply *not setting* the variable in preview is the whole fix:
   zero cost, zero new infrastructure, and impossible to get wrong later.
3. **Same instance, restricted credential.** Last resort. Better than admin
   access, still one mistake from trouble.

Whichever you pick, the app needs a sensible fallback when the variable is
absent. Check that path actually works before removing anything; if it crashes
on a missing variable you will take every preview deployment down.

## Removing variables safely

**Verify the command's real behavior on ONE variable before batching.**

Concrete example that caused a real incident: `vercel env rm KEY preview`
reads as "remove KEY from preview." It deletes KEY from *every* environment,
including production. Four variables were being un-scoped from preview; the
first command silently broke production file storage. It was caught only
because the next step happened to check.

So: remove one, immediately re-query the full list (`vercel env ls`, or the
equivalent), confirm production still has what it should, and only then do the
rest. This applies to any provider and any delete/rotate/overwrite command.

Also know that on most platforms **environment variable changes do not apply to
already-built deployments.** They take effect on the next build. So after
changing anything, either trigger a fresh deployment or tell them plainly that
the change is pending. Do not report it as live when it is not.

## Verify

- Preview deployment loads and works
- Preview is provably not reading production data. Prove it, do not assume:
  create a record in preview and confirm it does not appear in production, or
  confirm from the app side which connection string is actually in use.
- Production still works. Check it explicitly after every env change; this is
  exactly where a mistake lands silently.
- Any storage/email/payment separation behaves as intended

Write down which variable belongs in which environment, and why. Six months
later this is unrecoverable from memory, and the person most likely to get it
wrong is the one who set it up.
