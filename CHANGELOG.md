# Changelog

Notable changes per release. Newest first.

Versioning is loose semver:
- **patch** (1.0.x) - fixes, clarifications, small additions
- **minor** (1.x.0) - new phase content, new stack file, new script
- **major** (x.0.0) - the workflow itself changes shape

## 1.3.2

- New gotcha: **an embedded database must be marked external or the bundler
  breaks it.** Hit while building a throwaway app to test the environment
  isolation guidance. PGlite bundled by Next fails every query with
  `TypeError: The "path" argument must be of type string... Received an
  instance of URL`, which names neither PGlite nor its wasm binary and reads
  like a query bug. `serverExternalPackages` is the fix. Directly relevant to
  phase 3: falling back to an embedded DB is the cleanest isolation fix, but
  only if the fallback actually runs.

## 1.3.1

Static sites were misread as empty planning repos. Found by running the audit
against a live static site on a custom domain.

- The source-file counter only counted programming languages, never HTML or
  CSS, so a deployed 10-page site with a CNAME was reported as "NO APPLICATION
  CODE, planning/design repo" and told to come back once it was deployed. It
  was already deployed and serving traffic.
- Static sites are now their own category, which is the honest answer: no
  backend means migrations and environment isolation genuinely do not apply,
  while CI, uptime monitoring, branch protection and dependency scanning still
  do. Saying "not applicable" is different from saying "missing".
- Documentation and design directories (`docs/`, `design/`, `mockups/`,
  `examples/`) are excluded from the count, so HTML mockups in a design-phase
  repo are not mistaken for an application.

## 1.3.0

First contribution produced by the contribute-back flow itself, plus three
false positives it exposed. Found by auditing a real, well-maintained
open-source Django app rather than a fixture.

New gotchas, both verified in the audited repo's actual workflow files:
- **`continue-on-error` silently neuters an aggregate gate job.** A repo can
  correctly close the skipped-job-passes-as-required-check hole with an
  `if: always()` gate, and still have that gate be unreachable because every
  step in the watched job carries `continue-on-error: true`. Green forever.
- **A release that waits on another job by literal name** breaks silently when
  that job is renamed: it polls until a 30-minute timeout, then reports
  "check not found", which reads like flaky CI.
- Plus: a green check on a bot PR may mean nothing ran.

Audit fixes, all false positives that would have cost the tool credibility:
- **Committed `.env` files are no longer flagged as urgent on filename alone.**
  Plenty of well-run projects commit a `.env` holding nothing but something
  like `COMPOSE_PROJECT_NAME`. Now classified by content, never printing a
  value, and failing safe: anything not provably boring stays urgent.
- **Admin-only GitHub endpoints no longer report "DISABLED" when the real
  answer is "you lack permission".** Branch protection and Dependabot alerts
  now say "cannot determine" on a repo you do not own, and the branch-protection
  message distinguishes public (free) from private (paid).
- Fixed `grep -c` returning "0" and exiting non-zero, which produced a
  malformed integer test.

## 1.2.1

Two false negatives found by running the audit against a Django + Fly.io
fixture, a stack with no file yet.

- **Django migrations were reported as missing.** The migration check only
  looked at a fixed list of top-level paths, but Django puts them at
  `<app>/migrations/`. Every Django user would have been told their schema was
  applied by hand and sent off to install a tool they already had. Now searches
  by directory name at depth.
- **Python tooling was invisible.** Dependency groups were parsed for Node only,
  so `sentry-sdk` sitting in `requirements.txt` was reported as "no error
  tracker". Python projects now get the same test/lint/migrations/monitoring
  breakdown.

## 1.2.0

Closed the improvement loop. shipkit still does not learn by itself, and never
will, but the agent that just did the work can now draft the next version.

- At the end of a run, if the agent worked on an uncovered stack or hit a
  landmine not already documented, it drafts the addition and offers to open a
  pull request. Opt-in, shown before asking, never automatic. It stays quiet
  when there is nothing genuinely new, because a nagging final paragraph is what
  stops people reading the findings above it.
- `references/contributing-back.md`: when to offer, how to scrub, how to open
  the PR, and the bar for what is worth contributing.
- `scripts/scrub-check.sh`: scans a draft for Sentry DSNs, connection strings,
  Stripe/GitHub/AWS/Google keys, JWTs, private keys, absolute home paths, real
  deployment hostnames, and emails. Biased toward false positives on purpose.
  A run happens inside private infrastructure and a pull request is public and
  permanent, so this is the part that had to be right first.
- Issue templates for landmine reports, stack requests, and corrections.
- README is explicit that there is no telemetry and no automatic learning.

## 1.1.0

Added self-updating.

- `scripts/update-check.sh` notifies when a newer version exists. Silent when
  up to date, cached to once per day, hard 3-second network timeout, and it
  cannot fail the session. Opt out with `touch ~/.shipkit/no-update-check`.
- `scripts/update.sh` performs the update. Refuses rather than guesses: it will
  not overwrite uncommitted local changes (someone's customized stack file is
  exactly the thing you must not silently discard) and it will not update from
  a non-`main` branch.
- `VERSION` file and this changelog.
- SKILL.md runs the check as step 0 and mentions an available update in one
  line without interrupting the task. Someone mid-incident does not want a
  version bump.

## 1.0.1

- Pre-launch repos no longer get scolded. Running the audit against a real
  design-phase repo reported six "missing" items (CI, tests, migrations,
  monitoring) as if they were problems, when the honest finding is that nothing
  is deployed yet. It now detects the case and offers only the two things worth
  doing early: a `.gitignore` before there are secrets to catch, and a remote so
  the work is backed up.
- Fixed the `STACK` section printing nothing when no manifest was recognized.

## 1.0.0

Initial release.

- Seven phases: audit, git safety, CI, environment isolation, migrations,
  testing, monitoring. Phase 0 is read-only and always runs first.
- `scripts/audit.sh`, a deterministic read-only audit. Never prints a secret's
  value, degrades gracefully when `gh` or a provider CLI is missing.
- `references/gotchas.md`, failures that produce no error at all and so cannot
  be reasoned out from the outside.
- Stack files: Next.js + Vercel + Postgres (verified end to end), a generic
  fallback, and a contribution template.
