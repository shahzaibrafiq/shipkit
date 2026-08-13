#!/usr/bin/env bash
# shipkit updater. Safe to run at any time; refuses rather than guesses.
#
# Usage:  bash scripts/update.sh

set -uo pipefail

SKILL_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$SKILL_DIR" || exit 1

LOCAL=$(tr -d '[:space:]' < VERSION 2>/dev/null || echo "unknown")
echo "shipkit updater"
echo "location: $SKILL_DIR"
echo "installed: $LOCAL"

if ! git rev-parse --git-dir >/dev/null 2>&1; then
  cat <<'EOF'

This copy is not a git checkout, so it cannot self-update.

Re-download the latest version:
  https://github.com/shahzaibrafiq/shipkit

Or switch to a git install, which makes future updates one command:
  git clone https://github.com/shahzaibrafiq/shipkit
  ln -sfn "$PWD/shipkit" ~/.claude/skills/shipkit
EOF
  exit 0
fi

# Local edits are almost always someone's own stack file or a tweak they care
# about. Overwriting that silently would be the single worst thing this script
# could do, so stop and let them decide.
if [ -n "$(git status --porcelain 2>/dev/null)" ]; then
  echo ""
  echo "You have uncommitted local changes:"
  git status --short
  cat <<'EOF'

Not updating, so nothing of yours gets overwritten. Pick one:

  git stash && bash scripts/update.sh && git stash pop   # keep them, update, reapply
  git commit -am "my local shipkit tweaks"               # keep them permanently
  git checkout .                                         # DISCARD them, then update

If your changes are a new or improved stack file, consider opening a pull
request instead. That is the main way this project gets better.
EOF
  exit 1
fi

BRANCH=$(git branch --show-current 2>/dev/null)
if [ "$BRANCH" != "main" ]; then
  echo ""
  echo "On branch '$BRANCH', not 'main'. Not updating automatically."
  echo "Switch with: git checkout main && bash scripts/update.sh"
  exit 1
fi

echo ""
echo "Fetching..."
git fetch --quiet origin main 2>/dev/null || { echo "Could not reach the remote. Offline?"; exit 1; }

if git diff --quiet HEAD origin/main 2>/dev/null; then
  echo "Already up to date ($LOCAL)."
  exit 0
fi

echo ""
echo "Changes since your version:"
git log --oneline --no-decorate HEAD..origin/main 2>/dev/null | sed 's/^/  /'

echo ""
git merge --ff-only origin/main 2>/dev/null || {
  echo "Cannot fast-forward (local history has diverged from main)."
  echo "Resolve by hand: git pull --rebase origin main"
  exit 1
}

NEW=$(tr -d '[:space:]' < VERSION 2>/dev/null || echo "unknown")
echo ""
echo "Updated: $LOCAL -> $NEW"
[ -f CHANGELOG.md ] && echo "See CHANGELOG.md for what changed."

# Force the next run to re-check rather than trusting a stale cache timestamp.
rm -f "${SHIPKIT_STATE_DIR:-$HOME/.shipkit}/last-check" 2>/dev/null
exit 0
