#!/usr/bin/env bash
# shipkit Phase 0 audit - gather mechanical facts about a repo's DevOps setup.
#
# Read-only by design. Never prints a secret VALUE (only names and locations).
# Never writes, never calls a network API that mutates anything.
#
# Usage:  bash audit.sh [path-to-repo]     (defaults to current directory)

set -uo pipefail   # deliberately no -e: a missing tool must not abort the audit

REPO="${1:-.}"
cd "$REPO" 2>/dev/null || { echo "Cannot cd to $REPO"; exit 1; }

h()  { printf '\n=== %s ===\n' "$1"; }
kv() { printf '  %-28s %s\n' "$1" "$2"; }
have() { command -v "$1" >/dev/null 2>&1; }

# Build output and vendored deps. Searching these produces confident-looking
# nonsense (a compiled copy of a route reported as if it were source), so every
# find/grep below prunes them.
PRUNE=( -path ./node_modules -o -path ./.git -o -path ./vendor
        -o -path ./.next -o -path ./dist -o -path ./build -o -path ./out
        -o -path ./.output -o -path ./target -o -path ./coverage
        -o -path ./.venv -o -path ./venv -o -path ./__pycache__ )

echo "shipkit audit"
echo "repo: $(pwd)"
echo "date: $(date -u +%Y-%m-%dT%H:%M:%SZ)"

# ---------------------------------------------------------------- git ----
h "GIT"
if git rev-parse --git-dir >/dev/null 2>&1; then
  kv "is git repo" "yes"
  kv "current branch" "$(git branch --show-current 2>/dev/null || echo DETACHED)"
  kv "default branch" "$(git symbolic-ref --quiet refs/remotes/origin/HEAD 2>/dev/null | sed 's|.*/||' || echo UNKNOWN)"
  kv "remote" "$(git remote get-url origin 2>/dev/null || echo NONE)"
  kv "uncommitted files" "$(git status --porcelain 2>/dev/null | wc -l | tr -d ' ')"
  kv "local branches" "$(git branch 2>/dev/null | wc -l | tr -d ' ')"
  kv "last commit" "$(git log -1 --format='%h %ci' 2>/dev/null || echo NONE)"

  # Ahead/behind: unpushed local work is itself a finding.
  if git rev-parse --abbrev-ref '@{u}' >/dev/null 2>&1; then
    kv "vs upstream" "$(git rev-list --left-right --count '@{u}...HEAD' 2>/dev/null | awk '{print $2" ahead, "$1" behind"}')"
  else
    kv "vs upstream" "no tracking branch (plain 'git pull'/'git push' will fail here)"
  fi
else
  kv "is git repo" "NO - not version controlled"
fi

# ------------------------------------------------------------ secrets ----
h "SECRETS (names/paths only, never values)"
ENVFILES=$(find . \( "${PRUNE[@]}" \) -prune -o -maxdepth 2 -name '.env*' -print 2>/dev/null)
if [ -n "$ENVFILES" ]; then
  echo "$ENVFILES" | while read -r f; do kv "env file present" "$f"; done
else
  kv "env files" "none found at depth<=2"
fi

if [ -f .gitignore ]; then
  if grep -qE '^\s*\.env' .gitignore 2>/dev/null; then
    kv ".env in .gitignore" "yes"
  else
    kv ".env in .gitignore" "NO - CHECK THIS"
  fi
else
  kv ".gitignore" "MISSING"
fi

if git rev-parse --git-dir >/dev/null 2>&1; then
  TRACKED=$(git ls-files 2>/dev/null | grep -iE '(^|/)\.env($|\.)|\.pem$|\.p12$|id_rsa' | grep -v '\.example$' | grep -v '\.sample$')
  if [ -n "$TRACKED" ]; then
    # Do not scream on filename alone. Plenty of well-run projects commit a
    # .env holding nothing but something like COMPOSE_PROJECT_NAME. Flagging
    # that as an urgent leak is how a tool teaches people to ignore its
    # warnings, and the real leak then goes unread.
    #
    # Classify by CONTENT, never printing a value. Fails safe: anything not
    # provably boring is treated as a real secret.
    echo "$TRACKED" | while read -r f; do
      case "$f" in
        *.pem|*.p12|*id_rsa*)
          kv "!! TRACKED SECRET FILE" "$f (key material)"; continue ;;
      esac
      if [ ! -r "$f" ]; then
        kv "!! TRACKED SECRET FILE" "$f (unreadable, assume sensitive)"; continue
      fi
      # A "risky" line names a credential AND assigns something substantial.
      # grep -c prints 0 AND exits non-zero on no-match, so "|| echo 0" would
      # append a second 0 and break the numeric test. "|| true" is correct.
      RISKY=$(grep -icE '^[^#]*(SECRET|TOKEN|PASSWORD|PASSWD|API_?KEY|PRIVATE|CREDENTIAL|DSN|_KEY)[A-Z0-9_]*=.{8,}' "$f" 2>/dev/null || true)
      # Or any assignment with a long, random-looking value.
      LONGVAL=$(grep -cE '^[^#]*=[A-Za-z0-9+/_-]{24,}' "$f" 2>/dev/null || true)
      RISKY=${RISKY:-0}; LONGVAL=${LONGVAL:-0}
      if [ "${RISKY:-0}" -gt 0 ] || [ "${LONGVAL:-0}" -gt 0 ] 2>/dev/null; then
        kv "!! TRACKED SECRET FILE" "$f (contains credential-shaped values)"
      else
        kv "tracked env file" "$f (no credential-shaped values found - verify)"
      fi
    done
  else
    kv "tracked secret files" "none"
  fi

  HIST=$(git log --all --pretty=format: --name-only --diff-filter=A 2>/dev/null \
         | sort -u | grep -iE '(^|/)\.env($|\.)|\.pem$|id_rsa' | grep -vE '\.(example|sample)$')
  if [ -n "$HIST" ]; then
    # A file that is boring TODAY may still have held a secret in an earlier
    # commit, so this stays a finding either way. But it is only urgent when
    # the current content actually looks sensitive, otherwise it reads as
    # another false alarm on a well-run repo.
    echo "$HIST" | while read -r f; do
      if [ -r "$f" ] && ! grep -qiE '^[^#]*(SECRET|TOKEN|PASSWORD|PASSWD|API_?KEY|PRIVATE|CREDENTIAL|DSN|_KEY)[A-Z0-9_]*=.{8,}' "$f" 2>/dev/null; then
        kv "in git history" "$f (current version looks clean; check older commits)"
      else
        kv "!! IN GIT HISTORY" "$f"
      fi
    done
  else
    kv "secrets in history" "none detected"
  fi
fi

# ------------------------------------------------------------ ci/cd ------
h "CI / CD"
for d in .github/workflows .gitlab-ci.yml .circleci Jenkinsfile .travis.yml azure-pipelines.yml; do
  [ -e "$d" ] && kv "config found" "$d"
done
if [ -d .github/workflows ]; then
  COUNT=$(find .github/workflows -name '*.yml' -o -name '*.yaml' 2>/dev/null | wc -l | tr -d ' ')
  kv "workflow files" "$COUNT"
  find .github/workflows \( -name '*.yml' -o -name '*.yaml' \) 2>/dev/null | while read -r w; do
    kv "  workflow" "$(basename "$w")"
    grep -hoE '^\s+- ?run: .*' "$w" 2>/dev/null | sed 's/^\s*- \?run: /      runs: /' | head -12
  done
else
  kv "github actions" "NONE"
fi
[ -f .github/dependabot.yml ] && kv "dependabot config" "yes" || kv "dependabot config" "NONE"

# --------------------------------------------------------- gh / remote ---
h "GITHUB (requires gh CLI + auth)"
if have gh && gh auth status >/dev/null 2>&1; then
  SLUG=$(gh repo view --json nameWithOwner -q .nameWithOwner 2>/dev/null)
  if [ -z "$SLUG" ]; then
    kv "github repo" "NONE - no remote, or not a GitHub repo"
  fi
  if [ -n "$SLUG" ]; then
    kv "repo" "$SLUG"
    VIS=$(gh repo view --json visibility -q .visibility 2>/dev/null)
    DEFBR=$(gh repo view --json defaultBranchRef -q .defaultBranchRef.name 2>/dev/null)
    kv "visibility" "$VIS"
    kv "default branch" "$DEFBR"

    # Admin-only endpoints return the same failure whether the feature is off
    # or you simply lack permission. Reporting "DISABLED" for someone else's
    # repo is a confident wrong answer, so check admin first and say
    # "cannot determine" when that is the truth.
    ADMIN=$(gh api "repos/$SLUG" --jq '.permissions.admin' 2>/dev/null)

    if gh api "repos/$SLUG/branches/$DEFBR/protection" >/dev/null 2>&1; then
      kv "branch protection" "ENABLED"
    elif [ "$ADMIN" != "true" ]; then
      kv "branch protection" "cannot determine (needs admin on this repo)"
    elif [ "$VIS" = "PRIVATE" ]; then
      kv "branch protection" "NONE (private repos need a paid GitHub plan for this)"
    else
      kv "branch protection" "NONE (free to enable on a public repo)"
    fi

    if [ "$ADMIN" != "true" ]; then
      kv "dependabot alerts" "cannot determine (needs admin on this repo)"
    elif gh api "repos/$SLUG/vulnerability-alerts" >/dev/null 2>&1; then
      kv "dependabot alerts" "enabled"
    else
      kv "dependabot alerts" "DISABLED"
    fi
    kv "recent CI runs" "$(gh run list --limit 5 --json conclusion -q '[.[].conclusion]|join(", ")' 2>/dev/null || echo none)"
  fi
else
  kv "gh cli" "not installed or not authenticated - check GitHub settings manually"
fi

# ----------------------------------------------------------- stack -------
h "STACK"
STACKFOUND=""
detect() { [ -e "$1" ] && { kv "$2" "$1"; STACKFOUND=1; }; }
detect package.json "node"
detect requirements.txt "python"
detect pyproject.toml "python"
detect Gemfile "ruby"
detect go.mod "go"
detect Cargo.toml "rust"
detect composer.json "php"
detect pom.xml "java"
detect Dockerfile "docker"
detect docker-compose.yml "docker-compose"
detect vercel.json "vercel"
detect netlify.toml "netlify"
detect fly.toml "fly.io"
detect render.yaml "render"
detect railway.json "railway"
[ -d .vercel ] && { kv "vercel" ".vercel/ (linked project)"; STACKFOUND=1; }
[ -d supabase ] && { kv "supabase" "supabase/"; STACKFOUND=1; }

# Pre-launch detection. A repo with no manifest and almost no source is a
# planning/design repo, not a neglected app. Without this, every section below
# reports NONE and reads like six urgent problems, when the honest finding is
# "there is nothing deployed yet". Getting this wrong makes the tool feel like
# it is scolding someone who has done nothing wrong.
# Documentation and design directories are excluded: HTML mockups in docs/ are
# how a design-phase repo looks, and counting them as application code
# misreports "not built yet" as "built". A real app has source outside docs/.
SRCCOUNT=$(find . \( "${PRUNE[@]}" -o -path ./docs -o -path ./doc -o -path ./design \
                     -o -path ./mockups -o -path ./examples -o -path ./reference \) -prune -o -type f \
  \( -name '*.ts' -o -name '*.tsx' -o -name '*.js' -o -name '*.jsx' -o -name '*.py' \
     -o -name '*.rb' -o -name '*.go' -o -name '*.rs' -o -name '*.php' -o -name '*.java' \
     -o -name '*.html' -o -name '*.css' -o -name '*.scss' -o -name '*.svelte' -o -name '*.vue' \) \
  -print 2>/dev/null | wc -l | tr -d ' ')

# A static site is BUILT AND DEPLOYED, just backend-free. Counting only
# programming languages misread a live 10-page site as an empty planning repo
# and told its owner to come back once it was deployed. Static sites (Pages,
# Netlify, Cloudflare, Hugo, Jekyll, plain HTML) are a large category and need
# their own answer: CI and monitoring apply, migrations and DB isolation do not.
STATIC=""
if [ -z "$STACKFOUND" ]; then
  if [ -f index.html ] || [ -f CNAME ] || [ -f _config.yml ] || [ -f mkdocs.yml ] \
     || [ -f hugo.toml ] || [ -f config.toml ] || [ -f _headers ]; then
    STATIC=1
  fi
fi

if [ -n "$STATIC" ]; then
  PRELAUNCH=""
  kv "detected" "STATIC SITE ($SRCCOUNT html/css/asset files, no app manifest)"
  [ -f CNAME ] && kv "custom domain" "CNAME present"
  kv "reading" "deployed static site - no backend, so no DB/migrations to isolate"
elif [ "$SRCCOUNT" -lt 3 ] 2>/dev/null; then
  PRELAUNCH=1
  kv "detected" "NO APPLICATION CODE ($SRCCOUNT source files, no manifest)"
  kv "reading" "planning/design repo, not a deployed app"
else
  PRELAUNCH=""
  kv "manifest" "none recognized ($SRCCOUNT source files present)"
fi

# Python dependency groups, same idea as the Node block below. Without this a
# Python project's tooling is invisible: sentry-sdk sitting in requirements.txt
# gets reported as "no error tracker" because the source-grep never sees it.
if [ -f requirements.txt ] || [ -f pyproject.toml ]; then
  PYDEPS=$(cat requirements.txt pyproject.toml 2>/dev/null | tr 'A-Z' 'a-z')
  pygroup() {
    local label="$1"; shift
    local hits=""
    for n in "$@"; do
      printf '%s' "$PYDEPS" | grep -q "$n" 2>/dev/null && hits="$hits $n"
    done
    kv "$label" "${hits:- NONE FOUND}"
  }
  pygroup "test:" pytest nose tox hypothesis
  pygroup "lint/format:" ruff flake8 black pylint mypy
  pygroup "migrations:" alembic "django" yoyo
  pygroup "monitoring:" sentry-sdk rollbar ddtrace elastic-apm
fi

if [ -f package.json ] && have python3; then
  kv "declared scripts" "$(python3 -c 'import json;print(", ".join(json.load(open("package.json")).get("scripts",{}).keys()) or "none")' 2>/dev/null)"
  python3 - <<'PY' 2>/dev/null
import json
try: d = json.load(open("package.json"))
except Exception: raise SystemExit
deps = {**d.get("dependencies", {}), **d.get("devDependencies", {})}
groups = {
  "test": ["jest","vitest","mocha","@playwright/test","playwright","cypress","@cucumber/cucumber","ava"],
  "lint/format": ["eslint","prettier","biome","standard","oxlint"],
  "migrations": ["prisma","drizzle-kit","knex","typeorm","sequelize","node-pg-migrate","atlas"],
  "monitoring": ["@sentry/node","@sentry/nextjs","@sentry/react","rollbar","bugsnag","datadog"],
}
for label, names in groups.items():
    hits = [n for n in names if n in deps]
    print(f"  {label+':':<28} {', '.join(hits) if hits else 'NONE FOUND'}")
PY
fi

# ------------------------------------------------------- migrations ------
h "MIGRATIONS"
# Search by NAME at depth, not by a fixed list of top-level paths. Django puts
# migrations at <app>/migrations/, which a top-level-only check misses entirely
# and then wrongly reports as "applied by hand" - sending a Django user off to
# install a tool they already have.
MIGDIRS=$(find . \( "${PRUNE[@]}" \) -prune -o -maxdepth 4 -type d \
  \( -name migrations -o -name migrate -o -name alembic -o -name drizzle \) \
  -print 2>/dev/null | sort)
if [ -n "$MIGDIRS" ]; then
  echo "$MIGDIRS" | while read -r d; do
    NFILES=$(find "$d" -type f ! -name '__init__.py' ! -name '.keep' 2>/dev/null | wc -l | tr -d ' ')
    kv "directory" "${d#./} ($NFILES migration files)"
  done
else
  kv "migration dir" "NONE FOUND - schema may be applied by hand"
fi

# ----------------------------------------------------------- tests -------
h "TESTS"
TESTFILES=$(find . \( "${PRUNE[@]}" \) -prune -o \
  -type f \( -name '*.test.*' -o -name '*.spec.*' -o -name '*_test.go' -o -name 'test_*.py' -o -name '*.feature' \) \
  -print 2>/dev/null | wc -l | tr -d ' ')
kv "test-ish files" "$TESTFILES"
for d in test tests spec __tests__ features e2e; do
  [ -d "$d" ] && kv "test dir" "$d"
done
[ "$TESTFILES" = "0" ] && kv "note" "no test files found"

# ------------------------------------------------------- monitoring ------
h "MONITORING"
if grep -rqE 'sentry|rollbar|bugsnag|datadog|new relic|honeybadger' \
   --include='*.ts' --include='*.tsx' --include='*.js' --include='*.jsx' \
   --include='*.py' --include='*.rb' --include='*.go' \
   --exclude-dir=node_modules --exclude-dir=.git --exclude-dir=.next \
   --exclude-dir=dist --exclude-dir=build --exclude-dir=vendor \
   . 2>/dev/null; then
  kv "error tracker" "referenced in source"
else
  kv "error tracker" "NONE FOUND"
fi
HEALTH=$(find . \( "${PRUNE[@]}" \) -prune -o \
  -type f \( -path '*health*' -o -path '*healthz*' -o -path '*/status/*' \) \
  \( -name 'route.*' -o -name '*.py' -o -name '*.rb' -o -name '*.js' -o -name '*.ts' -o -name '*.go' \) \
  -print 2>/dev/null | head -3)
[ -n "$HEALTH" ] && echo "$HEALTH" | while read -r f; do kv "possible health route" "$f"; done \
                 || kv "health endpoint" "NONE FOUND"

# ------------------------------------------------------------ docs -------
h "DOCS"
DOCFOUND=""
for f in README.md CONTRIBUTING.md CLAUDE.md AGENTS.md docs; do
  [ -e "$f" ] && { kv "present" "$f"; DOCFOUND=1; }
done
[ -z "$DOCFOUND" ] && kv "docs" "NONE - no README, no agent instructions"

h "SUMMARY"
if [ -n "${STATIC:-}" ]; then
  echo "  Deployed static site. Several sections above do not apply and are not"
  echo "  problems: no database means no migrations and no environment-isolation"
  echo "  risk, and unit tests on static HTML are rarely worth it."
  echo ""
  echo "  What DOES still apply:"
  echo "    - CI: catch a broken build or dead internal link before it is live"
  echo "    - uptime monitoring: a static site can still 404 or lose its DNS"
  echo "    - branch protection, so a bad push cannot go straight to the domain"
  echo "    - dependency scanning, if there is any build tooling at all"
elif [ -n "$PRELAUNCH" ]; then
  echo "  This looks like a planning or design repo, not a deployed application."
  echo "  The NONE results above for CI, tests, migrations, and monitoring are"
  echo "  EXPECTED at this stage and are not problems to fix. There is nothing"
  echo "  running for them to protect yet."
  echo ""
  echo "  Worth doing now (cheap, and awkward to retrofit):"
  [ ! -f .gitignore ] && echo "    - add a .gitignore before any code or secrets exist"
  git rev-parse --git-dir >/dev/null 2>&1 && \
    [ -z "$(git remote 2>/dev/null)" ] && echo "    - push to a remote so the work is backed up"
  echo "    - come back and run a full audit once the app is deployed"
else
  echo "  Investigate anything marked NONE / MISSING / UNKNOWN / !! above."
  echo "  Anything marked !! is urgent: a secret may be exposed."
  echo "  Verify hosting-provider settings by hand; this script cannot see them."
fi

h "END"
echo "Read-only audit complete. Nothing was modified."
