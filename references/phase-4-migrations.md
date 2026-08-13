# Phase 4: Database migrations

The goal: schema changes are versioned files in git, applied the same way
everywhere, with a record of what ran and when. Not "whatever someone typed
into a SQL console in March."

Skip this phase entirely if the app has no database. Say so and move on.

## The two failure shapes

**Two sources of truth.** An ORM schema file *and* a separate hand-written
DDL script, both describing the same tables, kept in sync by hand. They have
drifted. Find out how before changing anything:

```bash
# List tables/columns/indexes from each, sort, diff
```

Real example: an app's schema definition and its hand-written DDL agreed on all
13 tables and every column, but the schema file declared **none** of the 15
indexes the DDL created, including a unique index that prevented duplicate
account links. Generating migrations from the schema file alone would have
silently produced a database with no indexes and one missing uniqueness
guarantee. The tables would all be there. It would have looked fine.

So: diff them properly, column by column and index by index, before you trust
either one.

**No history at all.** Schema is applied by hand. No record, no rollback, no
way to reproduce the database. Common and survivable on a solo project right
up until it is not.

## Picking a tool

Use whatever the project's ORM or framework already provides. Do not introduce
a second migration system alongside an existing one.

If there is genuinely nothing, pick the standard tool for the stack. The
important properties are: migrations are plain files in git, the tool records
which have been applied, and it refuses to apply the same one twice.

## Baselining an existing production database

The step people get wrong. Production already has tables. The first generated
migration would try to create them again.

Every migration tool has a way to mark a migration as already-applied without
running it. Find the exact mechanism for the tool in question by reading its
source or docs, not by guessing at a table name.

Get the details exactly right: the table name, the schema it lives in, the hash
format, and the timestamp field. A real case required inserting a row into
`drizzle.__drizzle_migrations` (a dedicated schema, not `public`) with a
sha256 of the migration file and a millisecond timestamp matching the journal
file exactly. An earlier attempt got the schema wrong and would have silently
caused the migrator to re-run the baseline.

Verify by reading the tool's own code for what it queries. Then have the owner
run it, and confirm afterwards.

**Do not run migrations against production yourself unless explicitly asked to,
for that specific run.** Prepare the exact SQL or command, explain what it does,
hand it over. This is someone's live data.

## Wiring it in

- Local and CI: apply migrations automatically on startup or test setup, so
  everyone gets the same schema for free.
- Production: an explicit, deliberate step. Not on every cold start, which
  takes table locks and can stall live traffic.

If migration files are read at runtime, confirm they are actually included in
the deployment bundle. Build tools that trace dependencies can miss files read
through a dynamically-constructed path, and the failure mode is every request
failing at runtime with nothing wrong at build time. See `gotchas.md`.

## Verify

- A fresh database can be built from migrations alone, from zero
- The app runs against that fresh database
- Production is baselined and the tool reports no pending migrations
- CI applies migrations and passes
- Rolling back is understood, even if the answer is "restore from backup"

## Backups

While here, establish: does the provider take automatic backups, how far back
do they go, and has a restore ever been tested? "The provider handles it" is
not an answer until they know the retention window and the restore procedure.
Finding out during an incident is the expensive way.
