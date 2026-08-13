# Contributing back what you learned

You just spent an hour hitting real landmines on someone's real setup. You are
the best-positioned entity in the world to write that down, and in about four
minutes that knowledge either becomes permanent or evaporates.

This file is how you turn a finished run into a reviewable pull request.

**This is opt-in, drafted, and never automatic.** You write the content, show
it, ask once, and only then open anything. shipkit never submits on its own.

## Offer only when you have something real

The failure mode is nagging. If every run ends with "want to contribute?",
people stop reading the last paragraph, which is also where the important
findings live. Protect that paragraph.

Offer only if at least one is true:

- **You worked on a stack with no file** in `references/stacks/`, and you got
  far enough to know how it actually behaves.
- **You hit a landmine that is not in `gotchas.md`**, especially one that
  produced no error and quietly did the wrong thing.
- **Something in shipkit was wrong or stale**: a command that has changed, a
  claim that no longer holds, a step that does not work on this platform.

Do not offer for: a smooth run, a problem specific to one person's codebase, a
general opinion, or anything you have not personally verified this session.

If nothing qualifies, say nothing. Most runs should end without an offer.

## Scrub before you draft. This is the part that matters.

You have spent this session inside someone's private infrastructure. You have
seen repo names, company names, internal URLs, and possibly secrets. A pull
request goes to a **public repository, permanently, with their name on the
commit.**

Getting this wrong is worse than never contributing. Strip all of it:

| Never include | Write instead |
|---|---|
| Company, client, employer, product names | "the app", "a multi-tenant SaaS" |
| Repo, project, or internal service names | "the repo" |
| Real URLs, domains, deployment hostnames | `example.com`, `<your-app>.vercel.app` |
| Secrets, tokens, DSNs, connection strings | `<DATABASE_URL>`, redact entirely |
| Real table, column, or customer-data names | generic equivalents |
| File paths containing a person or org name | relative paths from the repo root |
| Anything that identifies the industry, if niche | broaden it |

Then run the checker, which catches the mechanical cases:

```bash
bash <skill-dir>/scripts/scrub-check.sh <drafted-file>
```

It is a safety net, not a substitute for reading the draft yourself. It cannot
know that "Northwind Logistics" is a client name. **You** must read every line
and ask: could a stranger identify whose infrastructure this came from?

When genuinely unsure, leave it out. A slightly less specific gotcha is still
useful. A leaked client name is not recoverable.

## Draft the actual content, then ask

Do not ask "would you like to contribute?" That puts the work on them and they
will say no. Write the thing first, show it, and make saying yes trivial:

> Two things I hit here are not in shipkit's gotchas file, and one of them cost
> us twenty minutes. I have drafted an addition, scrubbed of anything
> identifying yours:
>
> ```markdown
> ### Fly.io secrets do not apply until the next deploy
>
> `fly secrets set` reports success immediately, but running machines keep the
> old value until they are restarted or redeployed. Verifying by hitting the
> app right after therefore tests the old config and looks like the change
> silently failed.
>
> Confirm with `fly ssh console -C env` rather than trusting the success
> message.
> ```
>
> Want me to open a PR against shipkit with this? Takes a few seconds. Or I can
> hand you the text to file yourself.

Then respect the answer. No means no, and do not re-offer later in the session.

## Opening the PR

Only after an explicit yes. Fork-and-PR, since they will not have write access:

```bash
gh repo fork shahzaibrafiq/shipkit --clone=false --remote=false
git clone https://github.com/<their-user>/shipkit /tmp/shipkit-contrib
cd /tmp/shipkit-contrib
git checkout -b gotcha/<short-slug>
# edit the file
bash scripts/scrub-check.sh <edited-file>     # again, on the final text
git commit -am "gotchas: <one line>"
git push -u origin gotcha/<short-slug>
gh pr create --repo shahzaibrafiq/shipkit --title "..." --body "..."
```

In the PR body, state what you verified and what you are extrapolating.
Reviewers cannot see your session; that distinction is the most useful thing
you can give them.

If `gh` is not authenticated, do not force it. Print the markdown and the URL
`https://github.com/shahzaibrafiq/shipkit/issues/new/choose` so they can paste
it in thirty seconds.

## Writing a new stack file

Higher value than a gotcha and more work. Start from
`references/stacks/_template.md`, and only include what is **specific and
surprising** for that stack. Generic advice already lives in the phase files; a
stack file earns its place by being specific.

Be honest about coverage. If you only did phases 0 through 3, write those and
mark the rest untested. A partial file clearly labelled is genuinely useful. A
file that implies coverage it does not have is worse than nothing, because
someone will trust it at 2am.

## The bar

Ask: would this have saved me time today if it had already been there?

Yes, it is worth a PR. No, then it is a note for this user, not a contribution.
