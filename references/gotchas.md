# Landmines

Specific, non-obvious failures that cost real debugging time on real projects.
The common thread: **most of these produce no error at all.** They quietly do
the wrong thing, which is why reasoning about them from the outside does not
work and why they are worth writing down.

## Config that silently disagrees with code

### A dashboard saying "connected" is not proof the app agrees

A storage provider's "Connect Project" flow was switched to short-lived tokens
(OIDC) instead of a long-lived static token. The dashboard showed connected.
The app's code still checked for the *old* static token's environment variable
to decide whether cloud storage was available. That check now returned false
forever, so the app silently fell back to writing uploads to ephemeral local
disk, where they vanish on the next deploy.

No error. Uploads appeared to work. The files were just gone later.

**Check the code path, not the dashboard.** Find what variable the app actually
reads and confirm the provider actually sets *that* one.

### An SDK's idea of "production" is probably wrong

Many SDKs decide they are in production from a generic environment variable
that build tools set in far more situations than intended: local production
builds, CI, any self-hosted run. One analytics SDK used this to decide whether
to load a script served only by its own hosting platform. Outside that platform
it 404'd on **every page**, because the component lived in the root layout.

Gate on a variable the platform itself sets, not on a generic build flag.

### Deleting a scoped environment variable may delete all of them

`vercel env rm KEY preview` reads as "remove KEY from the preview environment."
It removes KEY from every environment. Un-scoping four variables from preview
silently broke production storage on the first command.

**Run it on one target, re-query the full state, confirm, then batch.** Applies
to any provider, and to any delete, rotate, or overwrite command.

### Environment variable changes do not apply retroactively

Changing a variable does not affect already-built deployments. It takes effect
on the next build. Either trigger a deployment or tell the owner the change is
pending. Do not report it as live.

## Build tooling

### File tracing can drop files read through a dynamic path

Build tools that trace dependencies to decide what to bundle follow static
imports well. They can miss a file read via a path constructed at runtime
inside a dependency, especially across the package boundary.

A migration library read its SQL files through a path built inside its own
module. The bundler did not trace them. Locally: fine. Deployed: every request
in that environment would have 500'd, with a clean build and no warning.

If anything is read from disk at runtime, confirm it is in the deployment
bundle. Most frameworks have an explicit "always include these files" option
and a build manifest you can inspect to verify.

### An embedded database must be marked external or the bundler breaks it

Embedded databases (PGlite, better-sqlite3, and friends) ship a native or wasm
binary and load it from disk at runtime. A JavaScript bundler that traces
imports will happily bundle the JS wrapper and leave the binary behind, or
rewrite the path resolution underneath it.

The symptom names neither the database nor the binary:

```
TypeError: The "path" argument must be of type string or an instance of
Buffer or URL. Received an instance of URL
```

That fires on an ordinary `SELECT`, so it reads like a query bug or a driver
version mismatch. It is neither. Every query fails, in production only, while
local development works fine because dev servers usually do not bundle server
code the same way.

In Next.js the fix is one line:

```js
// next.config.mjs
export default { serverExternalPackages: ["@electric-sql/pglite"] };
```

Other bundlers have an equivalent externals list. The rule generalizes: **if a
dependency reads a file at runtime, tell the bundler to leave it alone.** This
is the same root cause as the migration-files gotcha above, seen from the other
side: one drops the data files, the other mangles the loader.

This matters for environment isolation specifically. Falling back to an
embedded database when no connection string is set is the cleanest way to keep
preview deployments off production data, but only if that fallback actually
runs. Verify it end to end before unscoping the variable, or every preview 500s
with an error that points at your query.

### A formatter will reformat things it should not touch

Running a code formatter across a repo for the first time will also hit
documentation, hand-aligned config, and design tokens, unless told otherwise.

Two real cases from one run:

- Markdown files, including a file used as live instructions for an AI agent:
  emphasis syntax rewritten (`*text*` became `_text_`) and blank lines inserted
  after headings. Harmless-looking, but it is editing a file that is read as
  instructions.
- A stylesheet where hex colors were deliberately uppercase to match adjacent
  comments citing their source (`#1A2E44` next to `/* Excel 1A2E44 */`). The
  formatter lowercased every one, breaking the correspondence the author had
  built on purpose.

**Review what the first formatting run actually changed** before committing,
and exclude anything hand-crafted. Do this as a separate commit from real
changes so it can be skimmed rather than read.

### Framework routing conventions can silently 404

Some frameworks treat directories with particular prefixes as private and
exclude them from routing. A test route in a folder starting with an underscore
returned 404 with no explanation. Not a bug, a convention, and easy to lose
twenty minutes to.

## Continuous integration

These two came from auditing a repo that had done the sophisticated things
correctly (every action SHA-pinned, minimal token permissions, three separate
security scanners) and still had a check that could not fail. Maturity elsewhere
is not evidence that a specific gate works.

### `continue-on-error` silently neuters an aggregate gate job

The good pattern, increasingly common: split CI into conditional jobs
(`if: needs.changes.outputs.x == 'true'`) and add a final gate job with
`if: always()` that inspects `needs.<job>.result` and fails the build itself.
That correctly closes the well-known hole where a *skipped* job counts as a
passing required status check.

The hole it does not close: if every fallible step inside a job carries
`continue-on-error: true`, that job's `result` is `success` no matter what the
steps actually found. The gate reads `success`, the branch meant to catch
regressions can never execute, and the check is green forever.

Seen on a real project where both typecheck steps carried
`continue-on-error: true`. The gate job dutifully tested
`needs.typing.result != 'success'` and was unreachable. That project also
maintained a several-thousand-line type-error baseline intended as a ratchet,
so new errors could pile up indefinitely with nothing objecting.

`continue-on-error` at step level is usually added to land a new tool without
blocking contributors, then never removed. Grep before trusting any gate, and
check whether the job it sits in is one the gate claims to enforce:

```bash
grep -rn "continue-on-error" .github/workflows/
```

A quieter variant of the same masking: a checker piped into a filter
(`typechecker src/ | baseline-filter`) reports the *filter's* exit code, not the
checker's. Deliberate with a ratchet tool, accidental with `| tee` or `| grep`.

### A release that waits on another job by name breaks silently when renamed

A release workflow that blocks on another workflow's job via a literal string
(`check-name: 'Build And Publish Image'`, using a wait-for-check action) has an
invisible dependency on that job's `name:` field in a different file.

Rename the job and the release does not fail fast. It polls until the discovery
timeout expires, often 20 to 30 minutes, then errors with "check not found",
which reads like flaky CI rather than a one-word rename three files away.
Releases are also the least-exercised workflow in most repos, so this surfaces
at the worst possible moment.

Nothing links the two strings, and workflow linters do not catch it. Put a
comment on both sides naming the other file, or convert the upstream workflow
into a reusable one invoked with `uses:` so the coupling becomes a real
reference instead of a string.

### A green check on a bot PR may mean nothing ran

Workflows gated on `pull_request` from forks, or awaiting maintainer approval,
sit at `action_required` rather than failing. The absence of a red X is not a
pass. Same for a `branches-ignore` filter that no longer matches anything after
a branch-naming change: it looks like an active exclusion and excludes nothing.

## Testing

### A hanging test suite looks like a slow one

A browser suite whose login step waits for an element that no longer exists
does not fail. Every scenario burns its full timeout. On a real project this
turned a 23-second suite into a 20-minute red run, and for weeks before that,
into a suite nobody realized was dead.

If a suite is unexpectedly slow, check whether it is hanging rather than
working. Compare against its own documented runtime if it has one.

### A secret mismatch between two processes looks like a timeout

In CI, if the app server and the test runner sign or verify a session token
with different secrets, no clean error appears. Every test just fails to
authenticate and times out. The symptom (timeouts) points at performance; the
cause is configuration.

Set shared values at **job level**, not per-step, when more than one step needs
to agree.

### Local test data drifts

Tests that write to a shared local database move it away from its seeded
baseline. Data-consistency checks then fail for reasons unrelated to any code
change. Reset local data before investigating a confusing failure.

### Green tests that never ran in CI prove nothing

Verify by watching a run and confirming the step executed. A wrong path filter
can make CI skip a suite entirely while reporting success.

## Platform limits worth knowing before you debug

- **Branch protection on private repos is usually a paid feature.** Check the
  plan before debugging 403s from the API.
- **Free hosting tiers often prohibit commercial use** in their terms, which
  is a licensing constraint rather than a technical one, and matters the moment
  there is a paying customer. Read the terms rather than assuming usage limits
  are the only consideration.
- **Free database tiers may pause after inactivity.** A scheduled job that
  performs a trivial query keeps it warm. Confirm the job itself is not blocked
  by the app's own auth middleware, which is easy to miss and makes the job
  silently do nothing.
- **Detailed platform metrics are often a paid add-on**, while raw request logs
  stay free. The free logs are usually enough for a small project.

## The general lesson

Every item here is a case of something *looking* correct. A green dashboard, a
successful build, a passing suite, a variable that appears set.

When verifying, prefer evidence from the side that actually consumes the thing:
read the code path, hit the endpoint, watch the run, query the resulting state.
Configuration describes intent. Only behavior describes behavior.
