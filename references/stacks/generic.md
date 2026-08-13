# Stack: generic

Use when no dedicated stack file matches. The phases are unchanged; you are
discovering the specifics rather than reading them.

Consider writing a new stack file afterwards. `_template.md` explains how, and
it is the main way this skill improves.

## Discovering the stack

The audit script reports manifests, hosting config, and dependency groups.
Fill the remaining gaps by reading, in this order:

1. **README and contributing docs** for intended commands. Treat as claims to
   verify, not facts.
2. **The dependency manifest** for the real test/lint/migration/monitoring
   tools. What is installed beats what is documented.
3. **The script/task definitions** for the commands the author actually uses.
4. **Existing CI config**, if any, for what has been made to work before.
5. **Hosting provider config files** for how deployment is wired.

Then verify by running the commands. A documented command that errors is a
finding.

## Mapping the phases

**CI.** Every ecosystem has a standard task runner. Find the project's
equivalents of: install, lint, typecheck, test, build. Wire up what exists,
fastest first. Do not invent checks the project has no tooling for.

**Environments.** Find where configuration comes from: environment variables,
a config directory, a secrets manager. Enumerate every external resource
(database, cache, storage, queue, email, payments, third-party APIs) and
determine which environment points where. The question is always the same:
can non-production reach production data?

**Migrations.** Most frameworks and ORMs ship one. Use the project's own rather
than introducing a second. If there is genuinely none, pick the standard tool
for that ecosystem. Required properties: migrations are files in git, the tool
records what has been applied, it will not apply the same one twice.

**Testing.** Identify the ecosystem's standard runner and whether the project
uses it. Apply the layer thinking from `phase-5-testing.md`; it is
language-independent.

**Monitoring.** Sentry has SDKs for most languages. The pattern is the same
everywhere: initialize as early as possible in the process, add a top-level
error handler, verify with a deliberately triggered error, remove the trigger.

**Health endpoint.** Whatever the framework's routing looks like, the shape is
constant: unauthenticated, cheap, checks the critical dependency, distinct
status codes for healthy and unhealthy.

## Common per-ecosystem starting points

Verify against the project rather than assuming.

| Ecosystem | Test | Lint | Migrations |
|---|---|---|---|
| Node | jest, vitest, node:test | eslint, biome | prisma, drizzle, knex |
| Python | pytest | ruff, flake8 | alembic, django migrations |
| Ruby | rspec, minitest | rubocop | rails db:migrate |
| Go | go test | golangci-lint | goose, migrate |
| Rust | cargo test | clippy | sqlx, diesel |
| PHP | phpunit, pest | php-cs-fixer | doctrine, laravel |

## When something does not fit

Some apps genuinely do not need a phase. A static site has no migrations. A CLI
tool has no health endpoint. Say so and skip it rather than inventing work.

Some apps need something not covered here: mobile release pipelines, container
registries, infrastructure-as-code. Out of scope for this skill. Say that
plainly rather than improvising a half-version of it.
