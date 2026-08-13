#!/usr/bin/env bash
# Scan a drafted contribution for content that must not reach a public repo.
#
# Usage:  bash scrub-check.sh <file> [file...]
# Exit:   0 = nothing flagged   1 = review needed   2 = usage error
#
# This is a SAFETY NET, not a substitute for reading the draft. It catches
# mechanical patterns (secrets, URLs, absolute home paths). It cannot know that
# "Northwind Logistics" is a client name. A human must still read every line.
#
# Biased toward false positives on purpose. A noisy warning costs ten seconds;
# a leaked client name in public git history is permanent.

set -uo pipefail

[ $# -ge 1 ] || { echo "usage: scrub-check.sh <file> [file...]"; exit 2; }

HITS=$(mktemp) || exit 2
trap 'rm -f "$HITS"' EXIT

# scan <label> <extended-regex> <description> [exclude-regex]
# Matches are appended to $HITS. Kept as a function so each rule is one line
# and the subshell-swallows-variables problem never arises.
scan() {
  local label="$1" re="$2" desc="$3" excl="${4:-}"
  local out
  out=$(grep -nEo "$re" "$FILE" 2>/dev/null) || return 0
  [ -n "$out" ] || return 0
  [ -n "$excl" ] && out=$(printf '%s\n' "$out" | grep -vEi "$excl") || true
  [ -n "$out" ] || return 0
  printf '%s\n' "$out" | while IFS=: read -r n match; do
    printf '  [%s] line %s: %s -- %s\n' "$label" "$n" "$desc" "$match"
  done >> "$HITS"
}

for FILE in "$@"; do
  [ -f "$FILE" ] || { echo "skip (not a file): $FILE"; continue; }

  # --- Secrets and credentials -------------------------------------------
  scan SECRET 'sentry\.io/[0-9]{5,}|@o[0-9]{6,}\.ingest[^ ]*' "real Sentry DSN"
  scan SECRET '(postgres|postgresql|mysql|mongodb\+?s?r?v?)://[^ ]*:[^ ]*@[^ ]*' "connection string with credentials"
  scan SECRET '\b(sk|pk|rk)_(live|test)_[A-Za-z0-9]{10,}' "Stripe-style key"
  scan SECRET '\b(gh[pousr]_[A-Za-z0-9]{20,}|github_pat_[A-Za-z0-9_]{20,})' "GitHub token"
  scan SECRET '\bAKIA[0-9A-Z]{12,}' "AWS access key"
  scan SECRET '\bAIza[0-9A-Za-z_-]{30,}' "Google API key"
  scan SECRET '\beyJ[A-Za-z0-9_-]{10,}\.[A-Za-z0-9_-]{10,}\.[A-Za-z0-9_-]*' "JWT"
  scan SECRET 'BEGIN (RSA |EC |OPENSSH |PGP )?PRIVATE KEY' "private key block"

  # --- Identifying paths and hosts ---------------------------------------
  scan PATH '/(Users|home)/[A-Za-z0-9._-]+/' "absolute home path (has a username)" \
       '/(Users|home)/(you|user|me|your-name|username)/'

  scan HOST '[A-Za-z0-9][A-Za-z0-9._-]*\.(vercel\.app|netlify\.app|fly\.dev|onrender\.com|herokuapp\.com|supabase\.co|railway\.app)' \
       "real-looking deployment hostname" \
       '(your-app|my-app|example|placeholder|app-name|<)'

  scan URL 'https?://[A-Za-z0-9._-]+\.[A-Za-z]{2,}[^ )]*' "check this URL is not identifying" \
       '(example\.(com|org|net)|localhost|127\.0\.0\.1|github\.com|raw\.githubusercontent\.com|nextjs\.org|vercel\.com|supabase\.com|sentry\.io/(signup|welcome)|npmjs\.com|nodejs\.org|python\.org|rust-lang\.org|golang\.org|docs\.|developer\.)'

  scan EMAIL '[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}' "email address" \
       '(example\.com|noreply|user@|you@|@your)'
done

COUNT=$(wc -l < "$HITS" | tr -d ' ')

if [ "${COUNT:-0}" -gt 0 ] 2>/dev/null; then
  echo "scrub-check: $COUNT item(s) flagged"
  echo ""
  cat "$HITS"
  echo ""
  echo "Review each before opening a pull request."
  echo ""
  echo "This only catches mechanical patterns. It cannot recognize a client or"
  echo "company name. Read the draft yourself and ask whether a stranger could"
  echo "work out whose infrastructure this came from."
  exit 1
fi

echo "scrub-check: nothing mechanical flagged."
echo ""
echo "Still read it yourself. This cannot spot a client name, an internal"
echo "project codename, or a niche industry detail that identifies the source."
exit 0
