#!/usr/bin/env bash
# shipkit update check.
#
# Prints one line and exits when a newer version exists:
#     SHIPKIT_UPDATE_AVAILABLE <local> <remote>
# Otherwise prints nothing.
#
# Design constraints, because this runs at the start of every invocation:
#   - Silent when up to date. Nobody wants a banner every time.
#   - Never blocks. Hard network timeout, cached between checks.
#   - Never fails the skill. Always exits 0, even offline or without curl.
#   - No auth, no telemetry. One unauthenticated GET of a public text file.
#
# Opt out permanently:  touch ~/.shipkit/no-update-check
# Skip once:            SHIPKIT_SKIP_UPDATE_CHECK=1

set -uo pipefail

SKILL_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
STATE_DIR="${SHIPKIT_STATE_DIR:-$HOME/.shipkit}"
CACHE="$STATE_DIR/last-check"
INTERVAL_SECONDS=86400   # once a day is plenty for a docs-shaped tool
RAW_URL="https://raw.githubusercontent.com/shahzaibrafiq/shipkit/main/VERSION"

# Every early exit is silent and successful. A broken update check must never
# be the reason someone's DevOps audit does not run.
[ -n "${SHIPKIT_SKIP_UPDATE_CHECK:-}" ] && exit 0
[ -f "$STATE_DIR/no-update-check" ] && exit 0
command -v curl >/dev/null 2>&1 || exit 0
[ -f "$SKILL_DIR/VERSION" ] || exit 0

LOCAL=$(tr -d '[:space:]' < "$SKILL_DIR/VERSION" 2>/dev/null)
[ -n "$LOCAL" ] || exit 0

mkdir -p "$STATE_DIR" 2>/dev/null || exit 0

# Rate limit: only hit the network once per interval.
NOW=$(date +%s)
if [ -f "$CACHE" ]; then
  LAST=$(cat "$CACHE" 2>/dev/null || echo 0)
  case "$LAST" in (*[!0-9]*|"") LAST=0 ;; esac
  [ $(( NOW - LAST )) -lt "$INTERVAL_SECONDS" ] && exit 0
fi
echo "$NOW" > "$CACHE" 2>/dev/null

REMOTE=$(curl -fsSL --max-time 3 "$RAW_URL" 2>/dev/null | tr -d '[:space:]')
[ -n "$REMOTE" ] || exit 0

# Ignore anything that is not a plain version string, so a stray HTML error
# page or a redirect body can never be reported as a release.
case "$REMOTE" in
  ''|*[!0-9.]*) exit 0 ;;
esac

[ "$LOCAL" = "$REMOTE" ] && exit 0

# Version-aware comparison so 1.10.0 beats 1.9.0. If sort -V is unavailable
# this degrades to a lexical compare, which at worst skips a notification.
NEWEST=$(printf '%s\n%s\n' "$LOCAL" "$REMOTE" | sort -V 2>/dev/null | tail -1)
[ "$NEWEST" = "$REMOTE" ] || exit 0   # local is ahead (dev checkout), stay quiet

echo "SHIPKIT_UPDATE_AVAILABLE $LOCAL $REMOTE"
exit 0
