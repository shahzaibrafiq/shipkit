# Phase 1: Git safety

Cheapest phase, highest immediate payoff. Do it before CI, because CI is
pointless if broken code can bypass it.

## If secrets are in git history, stop and handle that first

Nothing else in this skill matters if the keys are already public. In order:

1. **Rotate the credential.** Generate a new one at the provider and update
   every environment that uses it. Do this first, before any git surgery.
   Rewriting history does not un-leak a key that has already been cloned,
   scraped, or indexed.
2. **Then** remove it from history if the repo is public or shared, using
   `git filter-repo` (preferred) or the BFG tool. This rewrites every commit
   hash, so coordinate with anyone else who has a clone.
3. Add the file to `.gitignore` and commit a `.example` version with the keys
   blanked, so the next person knows which variables exist.

For a private solo repo, rotation alone is often a reasonable stopping point.
Say that plainly rather than pushing a history rewrite they do not need.

## .gitignore

Confirm it covers, at minimum: environment files, dependency directories, build
output, local database files, editor and OS cruft, and any local cache.

Check what is already tracked that should not be. Adding a pattern to
`.gitignore` does nothing to a file git is already tracking:

```bash
git ls-files | grep -iE '\.env|\.log$|node_modules|\.DS_Store'
git rm --cached <file>   # untrack, keep on disk
```

Commit a `.env.example` listing every variable name with blank or placeholder
values, plus a one-line comment on where to get each one. This is the single
highest-value piece of documentation in most small projects, and it costs
nothing to maintain.

## Branch protection

The goal: the default branch cannot receive a direct push, and cannot merge a
pull request whose checks are failing.

**On GitHub, this is a paid feature for private repositories.** Public repos get
it free. Private repos need a paid plan. Do not spend twenty minutes debugging
403 responses from the API before checking which plan they are on. Say so
directly and let them decide:

- Public repo: enable it, free.
- Private and willing to pay: point them at the plan page.
- Private and not paying: CI still runs and still shows red on a bad PR. It
  just does not physically block the merge. For a solo developer this is
  usually acceptable. Frame it as "discipline by visibility" and be honest
  that it relies on them not clicking merge on red.

When you can enable it, require: pull request before merging, status checks
passing, and branch up to date before merge. Skip required reviewers on a solo
project; they cannot approve their own PR and you will lock them out of their
own repository.

## Cheap wins worth catching while you are here

These are not DevOps as such, but they cost seconds to fix and they break CI or
onboarding later. Check them during this phase rather than filing a separate
task:

- **No lockfile committed.** Dependency versions then differ between the
  author's machine, CI, and production, producing bugs that reproduce in only
  one place. It also blocks the deterministic install command CI should use.
  Generate one and commit it before writing any CI.
- **Manifest disagrees with reality.** A declared framework with none of its
  required structure present, or a required peer dependency missing. If the
  owner says "it runs fine" and the repo says otherwise, what is deployed is
  probably not what is committed. That is worth chasing down, and it is a
  bigger finding than anything else on this list.
- **No `start`/run script**, so there is no defined way to run the built app.
- **Missing `private: true`** on a Node app, which guards against an accidental
  publish to the public registry.
- **No README.** Even three lines (what it is, how to run it, what variables it
  needs) is worth more than it looks in six months.
- **No LICENSE on a public repo**, which technically means nobody may use it.

## Branch naming and workflow

Establish the loop and keep it boring:

```
main            # always deployable, always green
  feat/...      # new work
  fix/...       # bug fixes
  chore/...     # tooling, dependencies, config
```

Every change: branch, commit, push, open a PR, wait for CI, merge. Even solo.
Even for one-line changes. The value is not code review, it is that CI gets a
chance to run before the change reaches production, and that any single change
can be reverted cleanly.

Turn on "automatically delete head branches" after merge so the branch list
does not become archaeology.

## A note on working in a shared checkout

If the person has another AI session, another terminal, or a colleague working
in the same directory, be careful with any command that touches shared state:
`git checkout`, `git add -A`, `git stash` with no paths, `git reset`.

If `git status` shows changes you do not recognize, stop and ask before doing
anything. Then stage only your own files by exact name. If you need a clean
base without disturbing their working tree, use `git worktree add` to get a
separate directory rather than switching branches underneath them.

## Verify before moving on

- A test push directly to the default branch is rejected (if protection is on)
- `.env` and equivalents are ignored and untracked
- `.env.example` exists and lists every required variable
- `git log --all --diff-filter=A --name-only | grep -i env` returns nothing
  unexpected
