# Contributing

The most valuable contribution is a **new stack file**. The phases already
generalize; what does not generalize is the specific way each platform will
bite you, and that only comes from someone running it for real.

## Adding a stack

1. Run shipkit end to end on that stack, on a real project.
2. Copy `references/stacks/_template.md` to `references/stacks/<stack>.md`.
3. Write down what was **surprising**. Generic advice already lives in the
   phase files; a stack file earns its place by being specific.
4. Add a row to the README's supported-stacks table, honestly labelled.

### What makes a good stack file

Concrete over general. Not "configure environment variables carefully" but
"this command's `--env` flag does not scope the deletion the way its name
implies, and here is what to run instead."

The best entries are things that produce **no error** and quietly do the wrong
thing. Those are impossible to reason out from the outside and are exactly what
someone needs to be warned about.

Mark clearly what you verified versus what you are extrapolating. Someone will
trust this at 2am.

## Adding a gotcha

`references/gotchas.md` takes entries that meet all of:

- It actually happened, on a real project
- It produced no error, or an error pointing somewhere unrelated
- It is not obvious from the official documentation
- Someone else will plausibly hit it

Include the symptom, the cause, and how to check. The symptom matters most:
that is what someone will be searching for at the time.

## Style

- **Plain ASCII.** No em dashes, no smart quotes, no arrows or unicode
  decoration. Hyphens and standard punctuation.
- **Explain the why.** These files are read by AI agents, which follow
  reasoning better than they follow rules. A rule with a reason survives
  situations its author did not anticipate; a bare rule does not.
- Imperative voice. "Check the code path", not "one should check the code path."
- No hedging. If something is dangerous, say it is dangerous.

## Absolutely no secrets or client details

Every contribution must be scrubbed of: tokens, DSNs, connection strings, real
URLs, employer or client names, internal project names, real customer data.

The scars should be generic. That is the point.

## Testing changes

The audit script is the only executable part:

```bash
bash -n scripts/audit.sh                    # syntax
bash scripts/audit.sh /path/to/some/repo    # against a real repo
bash scripts/audit.sh /tmp/empty-repo       # against a bare one
```

Test both a fully-configured repo and a nearly-empty one. Degrading gracefully
on an empty repo matters more, because that is the actual target user.

The script must stay read-only, must never print a secret's value, and must
never fail hard because a tool is missing. Someone without `gh` installed
should still get a useful audit.
