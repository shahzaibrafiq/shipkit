# Stack: <name>

Copy this file to `<stack-name>.md` when you have run shipkit end to end on a
stack that has no file yet. Contributions welcome, see CONTRIBUTING.md.

The value of a stack file is **specificity**. Generic advice already lives in
the phase files. Only write down what is true for this stack and surprising
somewhere else. If a section has nothing stack-specific, delete it rather than
restating the generic guidance.

Mark clearly what you actually verified versus what you are extrapolating.
Someone will trust this.

---

## Free-tier shape

Table of concern / service / notes. Flag anything that is free now but has a
cliff (usage limits, commercial-use restrictions in the terms, trials that
expire).

## CLI setup

Exact install and auth commands. Note which useful commands are free and which
need a paid plan, so nobody debugs a permissions error that is really a billing
one.

## Environment isolation

The highest-value section. How does this platform scope configuration between
environments? What is the default, and is that default dangerous? Give the
exact command to inspect it.

Call out any command whose scoping behavior is not what its name implies.

## CI

A working workflow file, not a sketch. Note anything that must be set at job
level rather than per-step.

## Migrations

The project's standard tool. How to baseline an existing production database,
with the exact table/schema/hash details. How to make migration files available
at runtime if the bundler might drop them.

## Monitoring

Which SDK, where it initializes, and how many runtimes need separate setup.
Anything about how the SDK detects "production" that could misfire.

## Platform specifics

Free-tier quirks: idle pausing, connection pooling, cold starts, request
timeouts, filesystem ephemerality. These are what actually bite people, and
they are rarely in the getting-started guide.

## Health endpoint

Framework-specific route shape and how to exempt it from auth middleware.

---

## Before submitting

- Every command tested, not remembered
- No secrets, tokens, DSNs, project names, or real URLs anywhere
- Nothing specific to your employer or client
- Verified and extrapolated content clearly distinguished
- Plain ASCII (no smart quotes, no em dashes)
