#!/opt/homebrew/bin/bash
# enumerate-compliance-queue.sh — list open bugs needing a compliance check.
# Output: one full bug ID per line.
# Usage: enumerate-compliance-queue.sh [--all]
#   --all  include all open bugs (even pre-labeled); default = untagged only.
# Project-bound: resolves plan-bug-enumerate.sh via repo root.

set -euo pipefail

ALL=false
while [[ $# -gt 0 ]]; do
  case "$1" in
    --all) ALL=true; shift ;;
    *) echo "enumerate-compliance-queue.sh: unknown arg: $1" >&2; exit 1 ;;
  esac
done

REPO=$(git rev-parse --show-toplevel)

if [[ "$ALL" == "true" ]]; then
  /opt/homebrew/bin/bash "$REPO/.claude/scripts/plan-bug-enumerate.sh" --kind bug \
    | awk -F'\t' '$3 !~ /needs-actionability/ && $3 !~ /compliance-ok/ { print $1 }'
else
  /opt/homebrew/bin/bash "$REPO/.claude/scripts/plan-bug-enumerate.sh" --kind bug \
    | awk -F'\t' '$3 !~ /priority:P[0-3]/ && $3 !~ /needs-actionability/ && $3 !~ /compliance-ok/ { print $1 }'
fi
