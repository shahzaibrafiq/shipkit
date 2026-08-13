# Phase 0: Audit

Read-only. Nothing in this phase changes anything. Run it in full before
proposing any work.

The point is not to produce a tidy checklist. It is to find the one or two
things that are genuinely dangerous right now, which are almost never the
things the person is worried about. They will ask about test coverage. You will
find that their preview environment writes to the production database.

## Run the script first

`scripts/audit.sh` gathers the mechanical facts in one pass. Run it from the
repo root:

```bash
bash /path/to/shipkit/scripts/audit.sh
```

It is safe: read-only, no network writes, no secret values printed. It reports
what exists, not what it thinks. Use its output as the skeleton, then
investigate anything it flags as UNKNOWN or MISSING.

The script cannot judge severity or read a hosting dashboard. That is your job.

## If there is no app yet, say so and stop

If the repo is a planning, design, or spec repo with no application code, the
audit script flags it and so should you. Every phase below will report
"missing" because nothing has been built, and presenting that as a list of
problems is both wrong and discouraging to someone who has done nothing wrong.

Say plainly that CI, tests, migrations, and monitoring are not applicable yet,
because there is nothing running for them to protect. Then offer only the two
or three things that are genuinely cheap now and annoying to retrofit later:

- A `.gitignore`, before any code or secrets exist to catch
- A remote, so the work is backed up somewhere other than one laptop
- A note to run the full audit once it is actually deployed

That is the whole engagement. Do not manufacture work.

## What to establish

### Deployment reality

Where does it actually run, and what triggers a deploy? Push to main? Manual?
A CI job? Find out which branch is production, whether preview or staging
deployments exist, and whether anyone can deploy or just the owner.

Check the last few deployments and whether they succeeded. A string of failures
nobody noticed is itself a finding.

### The gap between claimed and real

Do not trust documentation, README claims, or the person's own summary. All
three drift. Verify against the running system:

- The README says there are tests. Do they run? Do they pass? When did they
  last run in CI, as opposed to on someone's laptop in March?
- The dashboard says a service is connected. Does the app's code actually read
  that connection, using the variable name the service actually sets?
- A memory or a note says a fix shipped. Is it on the default branch? Is the
  default branch deployed? `git log origin/main` beats anyone's recollection,
  including your own from earlier in the same session.

This gap is where the real findings live. Budget most of your time here.

### Secrets

Check whether secrets are committed, now or ever:

```bash
git log --all --pretty=format: --name-only --diff-filter=A | sort -u | grep -iE '^\.env|\.pem$|credentials|secret'
```

Also grep history for live-looking key patterns. If you find something, treat
it as urgent and say so immediately: rotation comes before any other work in
this skill, because everything else is pointless if the keys are already public.

Never print a secret's value into the conversation, even to prove it exists.
Report the variable name and where it lives. This matters more than it sounds:
transcripts get shared, pasted into issues, and fed to other tools.

### Environment isolation (usually the big one)

For each environment (local, preview/staging, production), determine what data
store it points at, and with which credential. You are looking for any case
where a non-production environment can read or write production data.

The specific thing to check is not just "is a database URL set" but "is it the
*same* database URL, and is the credential an admin one." An admin or
table-owner credential typically bypasses row-level security entirely, so a
carefully-secured multi-tenant app can still be wide open through this path.

Also check file/blob storage, background job queues, email sending (does staging
send real emails to real users?), and payment keys (test mode vs live mode).

### Schema management

How do database changes get applied? Look for a migrations directory, a
migration tool in the dependency list, or a hand-run script. Two specific
failure shapes to look for:

- Two sources of truth: a schema definition file *and* a separate hand-written
  DDL script that has to be kept in sync manually. They will have drifted. Diff
  them and report exactly how.
- No history: schema is whatever someone last ran by hand. No rollback, no
  record of what changed when.

### Test layers

Distinguish what actually exists, and be precise about what each layer does and
does not cover:

- Unit tests: individual functions, no browser or database
- Integration tests: multiple pieces together
- End-to-end tests: a real browser driving the real app
- Data/consistency checks: domain-specific correctness gates

Then check the thing that matters more than existence: **are they wired into
CI, and did they pass on the most recent run?** A suite that only runs when
someone remembers is decoration.

Run the suites yourself if you can do it safely. A suite that hangs rather than
failing looks fine in a status badge and is completely worthless.

### Monitoring

If production threw a 500 right now, how would they find out? Acceptable
answers involve an alert reaching a channel they check. "I would notice the
error in the hosting dashboard" is not monitoring, because it requires them to
already suspect a problem.

Check for an error tracker, uptime monitoring, a health endpoint, and log
retention (how far back can they actually look).

### Dependencies and supply chain

Run the ecosystem's audit command. Check whether automated dependency updates
are enabled. Distinguish reachable vulnerabilities from unreachable ones rather
than reporting a raw count, which is mostly noise and trains people to ignore
it. A high-severity CVE in a code path the app never calls is genuinely less
urgent than a moderate one in the request handler.

## Writing up findings

Order by "what would hurt, and how soon", not by phase number.

For each finding, give:

- **What is true right now**, stated plainly and specifically
- **What it means in consequences** ("a bad test could delete real customer
  records"), not category names
- **Cost to fix**: free, or roughly what per month
- **Effort**: minutes, hours, or a real project

Separate confirmed findings from suspicions. If you could not verify something,
say "could not verify" and explain what access you would need. Do not pad the
list with theoretical best practices nobody asked about, and do not soften a
real finding to be polite.

Close by asking what they want to tackle and in what order. Recommend one thing
to do first and say why.

## Common findings, roughly by severity

Not a checklist to read out loud. This is a prior for where to look hardest.

**Usually urgent**
- Non-production environments connected to production data
- Secrets committed to git history
- No error monitoring at all
- Live payment keys in a non-production environment

**Usually important**
- No CI, or CI that does not actually gate anything
- No branch protection on the default branch
- Test suite that is broken, skipped, or never runs in CI
- Schema changes applied by hand with no history or rollback

**Usually worth doing**
- No dependency scanning
- No health endpoint
- No linter or formatter
- Stale dependencies with known vulnerabilities

**Often fine to leave**
- Low coverage on a genuinely small project
- No staging environment when preview deployments already exist
- Manual deploys, if that is deliberate and the owner prefers the control
