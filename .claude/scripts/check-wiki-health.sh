#!/opt/homebrew/bin/bash
# when: verifying wiki worktree health before a wiki-dependent operation, or as part of verify skill pre-flight
# usage: check-wiki-health.sh
# approved: yes
set -euo pipefail
ROOT=$(git rev-parse --show-toplevel)
WIKI_PATH="$ROOT/.worktrees/wiki"

if [[ ! -d "$WIKI_PATH" ]]; then
  echo "check-wiki-health: .worktrees/wiki absent — skipping (not an error)" >&2
  exit 0
fi

BRANCH=$(git -C "$WIKI_PATH" branch --show-current 2>/dev/null || echo "unknown")
if [[ "$BRANCH" != "wt/wiki" ]]; then
  echo "ERROR: wiki worktree is on branch '$BRANCH', expected 'wt/wiki'" >&2
  exit 1
fi

MD_COUNT=$(find "$WIKI_PATH" -maxdepth 3 -name "*.md" | wc -l | tr -d ' ')
if [[ "$MD_COUNT" -eq 0 ]]; then
  echo "ERROR: no .md files found in wiki worktree" >&2
  exit 1
fi

echo "check-wiki-health: OK (branch=wt/wiki, ${MD_COUNT} .md files found)"
