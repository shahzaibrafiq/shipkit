# Phase 2: Continuous integration

CI is a robot that runs the project's checks on every proposed change. The
payoff is not catching exotic bugs, it is that a change which does not even
build can never reach production while someone is distracted.

Read `references/gotchas.md` before writing the workflow. Several failures in
this phase produce no error message, they just quietly do the wrong thing.

## Start from what exists, not from a template

Run the audit's list of available scripts. Wire up the checks the project
already has before adding new ones. A workflow that runs three real checks the
author already trusts beats a copy-pasted one that runs eight irrelevant ones
and gets ignored within a week.

Order steps fastest-first, so a trivial mistake fails in twenty seconds rather
than four minutes:

```
install -> lint -> format check -> types -> unit tests -> build -> integration/e2e
```

## Every check must pass locally before you write the workflow

Run each one yourself first. If the linter has never been run, it will have
hundreds of pre-existing violations and CI will be red from the first commit,
which teaches everyone to ignore it immediately.

Two honest options when a check fails on legacy code:

1. Fix the violations first, as their own separate commit, then add the check.
2. Add the tool with a baseline that ignores existing issues and enforces only
   on new code.

Option 1 is better if the count is manageable (dozens, not thousands). Actually
count before recommending. On a real project a first-ever lint run found 41
problems across ~150 files, all fixable in under an hour, which made option 1
obviously right. That number is not knowable without running it.

## Adding a linter or formatter to an existing codebase

Split into two commits, always:

1. **Config + genuine fixes.** Real changes, reviewable.
2. **Mechanical reformat.** Whitespace and quotes only, no logic. Often
   hundreds of files.

Mixing them produces a diff nobody can review, which means real bugs hide in
the noise. Separating them means commit 2 can be trusted at a glance and
commit 1 can be read properly.

Before accepting a mass reformat, check what it did to files a code formatter
has no business touching: documentation, hand-aligned config, design tokens,
generated files. Exclude those explicitly. See `gotchas.md` for concrete cases
where this caused real damage.

## Secrets in CI

If a check needs credentials, use the CI provider's secret store, never the
workflow file.

Set variables at **job level** when more than one step needs them. A value set
on only one step, where two steps need to agree, produces failures that look
like timeouts rather than config errors. This costs a lot of debugging time
because the symptom points somewhere else entirely.

Test credentials that only ever touch a throwaway database are not real secrets
and can live in the workflow file. Say so in a comment so the next reader does
not panic, and so nobody "helpfully" moves it into the secret store and breaks
the run.

## Verify the workflow actually works

Do not report CI as done because the file was committed. Watch a real run:

```bash
gh run watch <run-id> --exit-status
gh run view --log-failed <run-id>    # if it fails
```

Then confirm two things:

1. **It passes on a good change.** Green on a real PR.
2. **It would fail on a bad one.** Either reason it through concretely, or
   push a deliberately broken commit to a scratch branch and watch it go red.
   A workflow with a subtly wrong path filter can pass forever without ever
   running anything.

If a run takes longer than expected, check it is not silently retrying or
hanging. A suite that hangs and hits the job timeout looks different from one
that fails, and means something is wrong with the setup rather than the code.

## Cost

GitHub Actions is free for public repos, and includes a monthly minute
allowance for private ones that a small project will not exhaust. Check the
current allowance rather than quoting a number from memory. Most other
providers have a similar free tier.

Keep runs short anyway. A four-minute pipeline gets watched; a twenty-minute
one gets bypassed.
