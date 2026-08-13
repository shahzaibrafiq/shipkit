# shipkit

**DevOps for vibe coders. Zero-cost, agent-driven.**

You built an app with AI help. It works. It's deployed. And you have a quiet
suspicion that the professional-grade safety net everyone talks about (CI,
staging, monitoring, migrations) is entirely missing, and you're not even sure
what you don't have.

shipkit is a skill for AI coding agents that audits your setup, tells you what's
actually wrong in plain English, and then fixes it with you. Everything it sets
up runs on free tiers.

It does not assume you know what any of those words mean.

---

## What it actually does

**Phase 0 first, always: a read-only audit.** No changes, no surprises. It
reports what exists, what's missing, and what's dangerous right now, ordered by
what would hurt soonest. You decide what to fix from there.

Then, one pull request per phase, each verified before it merges:

| Phase | What you get |
|---|---|
| 1. Git safety | Secrets out of your repo, bad code can't reach your main branch |
| 2. CI | A robot runs your checks on every change |
| 3. Environments | Test deployments can't touch real user data |
| 4. Migrations | Database changes are versioned and reversible |
| 5. Testing | Regressions caught before users see them |
| 6. Monitoring | You find out about breakage before your users tell you |

Phase 3 is the one that surprises people. It found a live app where every
preview deployment was connected to the production database with an admin
credential that bypassed all of its security rules. Nobody knew.

---

## Prerequisites

**Create these accounts before you start.** An agent can't sign up for you
(that's the one bit that genuinely needs a human), but once you're signed in it
will read the keys and configuration out of the dashboards itself rather than
making you hunt around and paste things.

All free. None need a credit card.

| # | Account | Why | Link |
|---|---|---|---|
| 1 | **GitHub** | Code hosting + CI. You almost certainly have this. | github.com |
| 2 | **Sentry** | Error monitoring. Sign in with GitHub, create one project, pick your framework, stay on the free Developer plan. | sentry.io/signup |
| 3 | **Your hosting provider** | Wherever the app already runs (Vercel, Netlify, Railway, Fly, Render). | n/a |
| 4 | **Your database provider** | Wherever your data already lives, if you have a database. | n/a |
| 5 | **Uptime monitor** *(optional)* | Pings your app, emails you if it's down. Any free tier works. | n/a |

### Command-line tools

The agent needs these to do the work rather than reading you instructions:

```bash
gh auth login            # GitHub CLI  -> brew install gh
                         # required: repo settings, CI, Dependabot

vercel login             # only if you're on Vercel -> npm i -g vercel
                         # equivalents exist for netlify, fly, railway
```

Whatever your stack already needs (node/npm, python, go...) should already be
installed, since your app runs.

### One thing to decide up front

**Is your repo public or private?** Branch protection (the setting that
physically blocks broken code from merging) is free on public repos and a paid
feature on private ones. shipkit works either way and will tell you honestly
where you land, but it's worth knowing before you're surprised by it.

---

## Usage

Install as a skill for your agent, then just describe the situation:

> my app is live but I don't think I have any of the devops stuff set up, can
> you check?

> I keep pushing straight to main and it makes me nervous

> set up CI and error monitoring for this project

The agent runs the audit, walks you through the findings, and asks what you
want to tackle. It explains as it goes and checks in before anything that
changes your setup.

### Manual audit

The audit is a plain shell script. You can run it yourself, no agent involved:

```bash
bash scripts/audit.sh /path/to/your/repo
```

Read-only. Never prints a secret's value, only its name and location.

---

## Supported stacks

The seven phases are stack-agnostic. Every deployed app needs its changes
checked, its environments separated, its schema versioned, and its errors
visible. Only the commands differ.

| Stack | Status |
|---|---|
| Next.js + Vercel + Supabase/Postgres | **Verified end to end** on a live production app |
| Everything else | Generic framework + live discovery |

`references/stacks/generic.md` handles anything without a dedicated file, and
it works. A dedicated file just means someone has already hit the landmines for
you. Adding one is the main way this project improves, see CONTRIBUTING.md.

---

## Cost

Everything shipkit sets up is free at small scale. Two things eventually cost
money, and it tells you before you hit them:

- **Branch protection on a private repo** needs a paid GitHub plan (a few
  dollars a month). Optional, and shipkit explains the tradeoff.
- **Free hosting tiers often prohibit commercial use** in their terms. This
  bites the moment you have a paying customer, and it's a licensing limit
  rather than a technical one, so no usage graph will warn you.

Nothing here requires a credit card to get started.

---

## Design principles

**Audit before acting.** Every assumption about an existing setup is wrong in
at least one important way.

**Verify from the consuming side.** A dashboard saying "connected" is intent.
Only the code path is behavior.

**One phase, one PR.** Independently reviewable, independently revertible.

**Nothing is done until it was observed passing.** Not "the code is written."
Watched, in CI, going green.

**Report failures immediately, including the agent's own.** The gap between
what was promised and what happened is the most useful thing to say.

---

## Where this came from

Distilled from hardening a real, live, revenue-track application in one long
session: a multi-tenant SaaS with real users, running entirely on free tiers.
Every landmine in `references/gotchas.md` is one that actually cost debugging
time on that project, not a hypothetical.

All identifying details have been removed. The scars are generic on purpose.

## How it improves (it does not learn by itself)

Worth being blunt, because the opposite is a reasonable assumption: **shipkit
does not get smarter on its own.** It is static markdown in a git repo. It
collects nothing, phones nothing home, and has no shared memory between users.
The update check is a one-way download of a version number.

It improves in exactly one way: someone hits a problem, that gets written down,
and a maintainer merges it.

What makes that realistic is that the agent doing the work is the best-placed
thing to write it up. It just hit the landmines firsthand. So at the end of a
run, if it worked on an uncovered stack or hit something not in the gotchas
file, it drafts the addition, scrubs anything identifying, and offers to open a
pull request. You approve or you do not. Nothing is ever submitted
automatically, and nothing leaves your machine unless you say so.

The scrubbing is taken seriously, since a run happens inside private
infrastructure and a PR is public and permanent. There is a checker
(`scripts/scrub-check.sh`) for secrets, tokens, connection strings, real
hostnames and home paths, plus explicit instructions to strip company and
project names that no regex can catch.

If you would rather just report something, the issue templates take about a
minute: https://github.com/shahzaibrafiq/shipkit/issues/new/choose

## Contributing

New stack files are the most valuable contribution. See CONTRIBUTING.md and
`references/stacks/_template.md`.

Especially wanted: landmines that produced **no error** and quietly did the
wrong thing. Those cannot be worked out from the outside, so they only ever get
documented because someone hit them and said so.

## License

MIT. See LICENSE.
