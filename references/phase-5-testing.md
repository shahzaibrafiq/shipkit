# Phase 5: Testing

The aim is not a coverage percentage. It is that the handful of things which
would genuinely hurt if broken get checked automatically on every change.

## First: is what already exists actually working?

Before writing a single new test, run every existing suite and watch it.

Assume it is broken. On a real project, a 75-scenario browser suite had been
completely non-functional for weeks: its login step clicked a button that had
been renamed during an auth rewrite, so every scenario hung on a timeout rather
than failing. Nothing reported red because nothing ever finished. The suite
looked like an asset and was worth nothing.

Watch for:

- Suites that hang instead of failing (the worst case: looks fine, tests
  nothing)
- Tests skipped or commented out
- A suite that only passes on one machine
- Assertions so loose they cannot fail
- Suites that pass because they never actually ran (bad path filter in CI)

Fix what exists before adding more. A repaired suite is worth more than a new
one, and it is usually a much smaller job.

## Test setup that depends on the app's own UI is fragile

A common pattern: end-to-end tests log in by driving the login form. Then the
login UI changes and every test breaks at once, for a reason unrelated to what
they were testing.

Where the app's auth allows it, construct the session directly instead: mint
the same token or cookie the app itself issues, using the app's own signing
function, and inject it into the browser context. This still exercises the real
session mechanism (same encryption, same middleware, same verification) and
only skips the UI clicking, which is not what those tests are for.

**Do not weaken production auth to make tests easier.** Re-adding a bypass, a
test-only login route, or a demo account to production is a real security
regression traded for test convenience. If the only way to test is to weaken
prod, say so and let the owner decide, rather than quietly doing it.

## The three layers, and what each is for

**Unit** - individual functions, no browser, no database, milliseconds. Best
value for pure logic: money math, date handling, permission rules, parsing,
state machines. This is where boundary conditions belong (zero, negative,
empty, exactly-at-the-threshold, one-past-it).

**Integration** - several pieces together, usually with a real test database.
Catches wiring problems unit tests cannot see.

**End-to-end** - a real browser doing what a user does. Slowest, most valuable
per test, most fragile. Keep a small number covering the critical paths only:
sign up, log in, the core action, payment if there is one.

Most projects benefit most from unit tests on the domain logic plus a handful
of end-to-end tests on the money paths. Broad shallow coverage of glue code is
low value.

## What to test first

Ask: what would be worst if it silently broke? Usually money math, permissions
and access control, data integrity, and auth. Start there.

Boundaries specifically, because these are what other test layers structurally
miss. A fixture-based check that reconciles one dataset correctly says nothing
about what happens at exactly 30 days, or with a negative amount, or when a
field is missing. Real unit tests written this way immediately pinned down
threshold behavior that no other layer touched.

## Verify your own test expectations

When writing tests with hand-calculated expected values (date arithmetic,
rounding, business-day counts), run them against the implementation and
investigate every mismatch properly. Do not assume the code is right and adjust
the test, and do not assume the test is right either.

Writing tests for a real codebase this way caught two wrong-by-hand values, one
in a working-day calculation and one in an interval span. If they had been
"fixed" by copying whatever the code produced, the tests would have permanently
locked in whatever the behavior was, correct or not, and looked green forever.

Work out which is right from first principles, then fix that one.

## Wire into CI and confirm

Add to the workflow, fastest layer first. Then watch a real run and confirm the
new tests actually executed. A suite that CI silently skips is worse than no
suite, because it also provides false confidence.

## Local test data drift

If tests write to a shared local database, running them repeatedly will drift
that data away from its baseline, and unrelated data-consistency checks will
start failing. That is stale local state, not a regression.

Know the project's reset command (often deleting a local data directory and
re-seeding). Reset before judging a confusing failure, and mention this to the
owner: it is a very common few-hours-wasted trap. If the project has no reset
command, adding one is cheap and pays for itself.
