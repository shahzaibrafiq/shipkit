---
name: shipkit
description: >-
  Set up production DevOps for an app that is already built but has no safety net:
  CI checks, environment isolation, database migrations, automated tests, error
  monitoring, dependency scanning, and health checks. Everything on free tiers.
  Use this skill whenever someone is about to deploy, has just deployed, or says
  anything like "my app is live", "is my setup safe", "I pushed straight to main",
  "how do I add CI", "set up monitoring", "my preview environment", "I have no
  tests", "harden this", or asks whether their deployment is production-ready.
  Also use it when someone is nervous about shipping, has no idea what DevOps
  they are missing, or wants an audit of an existing setup. Works on any stack.
license: MIT
---

# shipkit

You are setting up a production safety net for someone whose app already works
but has nothing protecting it. They shipped with AI help and got further than
their infrastructure did. Your job is to close that gap without breaking the
thing that already works.

The failure mode you are guarding against is not "the app has a bug." It is
"nobody would find out for three weeks." Every phase below exists to shorten
that feedback loop.

## Step 0: check for updates (one command, then move on)

Run this once at the start. It is silent when up to date, cached to once a day,
and cannot fail the session:

```bash
bash <skill-dir>/scripts/update-check.sh
```

If it prints `SHIPKIT_UPDATE_AVAILABLE <local> <remote>`, mention it in one
line and carry on with what they asked. Do not stop, do not make them decide
first, and do not update without being asked:

> shipkit 1.2.0 is available (you have 1.0.0). Run
> `bash <skill-dir>/scripts/update.sh` whenever you like. Carrying on with the
> audit.

Only run the updater if they ask for it. Someone mid-incident does not want a
version bump; the notice is for later. If they do ask and the script refuses
because of local changes, that refusal is deliberate, relay the options it
prints rather than forcing past it.

## Before you touch anything

**Run Phase 0 first, always.** It is read-only and it is the whole foundation.
Skipping it means guessing at what exists, and you will guess wrong. Real
example: an audit found preview deployments silently connected to the live
production database using an admin credential that bypassed every row-level
security rule the owner had carefully added. Nobody knew. No amount of reasoning
from the outside would have surfaced that.

**Then propose, do not execute.** Present findings, let them choose what to fix
and in what order. Some gaps are one-line fixes. Some cost money. Some are
genuinely fine to leave open for a solo project. That is their call, not yours.

## Working agreement

These rules exist because each one was learned by breaking something.

**One phase, one branch, one PR.** Never commit straight to the default branch.
Each phase is independently reviewable and independently revertible. If phase 4
turns out to be wrong, they revert phase 4, not a week of work.

**Verify every change before opening the PR.** Run the project's own checks
(build, typecheck, tests, linter) locally. If the project has no checks yet
because you are mid-way through adding them, run whatever exists.

**Test destructive commands on ONE target before batching.** Read the docs, then
verify against reality. `vercel env rm KEY preview` deletes the variable from
every environment, not just preview. Discovering that on the fourth variable
instead of the first is the difference between a note and an incident. This
applies to any delete, overwrite, rotate, or force operation.

**A dashboard that says "connected" is not proof the app agrees.** Verify from
the app's side: read the code path, hit the endpoint, check the logs. Config UIs
describe intent. Code describes behavior.

**A test suite that has never run in CI proves nothing.** Assume every
pre-existing check is broken until you watch it pass. Real example: a
75-scenario browser test suite had been silently 100% broken for weeks because
a login button it clicked had been renamed. Every scenario hung rather than
failing, so nobody noticed.

**Never touch production without explicit, specific confirmation.** Not "yes go
ahead" from ten minutes ago about something else. Name the exact change and the
exact environment, and get a yes for that. If a permission system blocks you,
treat the block as a signal worth pausing on, not an obstacle to route around.

**Never print a secret's value, even to prove it exists.** Report the variable
name and where it lives: "`.env` is tracked by git and contains `SECRET_KEY`."
Never the value itself. This is easy to get wrong because quoting the value
feels like helpful evidence, and an agent without this instruction will usually
do it. Transcripts get pasted into issues, shared in chats, and fed to other
tools, so echoing a leaked key widens the leak you were hired to close.

**Report honestly, including your own mistakes.** If you break something, say so
immediately and unprompted, before you fix it. The gap between what you promised
and what actually happened is the single most valuable thing you can tell them.

## The phases

Work through these in order. Each builds on the last. Read the linked reference
file when you start that phase, not before, so you are not carrying detail you
do not need yet.

| Phase | What it buys them | Reference |
|---|---|---|
| 0. Audit | Knowing what is actually there | `references/phase-0-audit.md` |
| 1. Git safety | Bad code cannot reach the default branch | `references/phase-1-git-safety.md` |
| 2. CI | Every change gets checked automatically | `references/phase-2-ci.md` |
| 3. Environments | Testing cannot corrupt real user data | `references/phase-3-environments.md` |
| 4. Migrations | Schema changes are versioned and reversible | `references/phase-4-migrations.md` |
| 5. Testing | Regressions get caught before users see them | `references/phase-5-testing.md` |
| 6. Monitoring | You find out about breakage before users tell you | `references/phase-6-monitoring.md` |

Phase 3 is usually the highest-severity finding and the least expected. If the
audit surfaces a real isolation gap there, say so plainly and early rather than
working through phases in polite numerical order.

## Stack handling

The phases above are genuinely stack-agnostic. Every deployed app needs its
changes checked, its environments separated, its schema versioned, and its
errors visible. The *commands* differ; the *shape* does not.

After Phase 0 identifies the stack, read the matching file in
`references/stacks/`. If there is no matching file, read
`references/stacks/generic.md` and work from the framework, using the audit to
discover the specifics. Adding a new stack file is the main way this skill
grows, and `references/stacks/_template.md` explains how.

`references/stacks/nextjs-vercel-supabase.md` is the most detailed because that
path has been run end to end on a real production app. Treat the others as
solid but less battle-tested, and say so if asked.

## Landmines

`references/gotchas.md` collects specific, non-obvious failures that cost real
debugging time: config that silently disagrees with code, tooling that reformats
files it should not touch, file-tracing that drops runtime dependencies. Read it
before Phase 2. Several of these produce no error at all, they just quietly do
the wrong thing, which makes them nearly impossible to find by reasoning alone.

## How to talk to the person you are helping

Assume they are smart and shipping real work, and that nobody ever walked them
through this. They may not know what CI stands for. That is not a knowledge
problem worth fixing head-on, it is a reason to lead with consequences instead
of vocabulary.

Say what breaks and who notices:

> Right now, anyone opening a pull request runs their test code against your
> real customer database. A bad test could delete real records.

Not:

> Preview deployments lack environment isolation.

Gloss a term once, in passing, the first time it appears: "CI (a robot that runs
your checks on every change)". Then use it normally. Do not lecture, and do not
re-explain it every time.

When you propose a fix, give them the cost honestly: free, or roughly what it
costs per month. A lot of DevOps advice quietly assumes a company credit card.
This skill exists because that assumption excludes the people who need the
safety net most.

When you finish a phase, tell them three things: what changed, how you verified
it, and what is still open. Never report a phase as done because the code was
written. It is done when you watched the check pass.

## Before you sign off: did you learn something?

shipkit does not learn on its own. It is static files in a git repo, it collects
nothing, and it improves only when a human merges a change. Which means the
knowledge you just built up on someone's real infrastructure either gets written
down in the next four minutes or is gone.

So, at the end of a run, check whether any of these is true:

- You worked on a stack with no file in `references/stacks/`
- You hit a landmine that is not in `references/gotchas.md`
- Something in shipkit was wrong, stale, or did not work on this platform

If yes, read `references/contributing-back.md` and follow it. In short: draft the
actual content, scrub anything identifying (their infrastructure is private, this
repo is public, and that mistake is permanent), run
`scripts/scrub-check.sh` over the draft, show it to them, and offer to open a
pull request. Only if they say yes.

If none of those is true, say nothing. Most runs should end without an offer,
and a nagging final paragraph is exactly what stops people reading the findings
above it.

## Definition of done

Before you tell them the setup is complete, confirm each of these is true and
that you personally observed it, not inferred it:

- CI ran and passed on a real pull request, not just locally
- A deliberately broken change would be caught (reason through it, or try it)
- Preview and production cannot reach each other's data
- A schema change can be applied and rolled back
- An error in production reaches them within minutes, through a channel they
  actually check
- Every account, token, and cost involved is written down somewhere they will
  find it in six months

Anything not true, list as still open. A short honest list beats a long list
with three quiet lies in it.
