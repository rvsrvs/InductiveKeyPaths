#!/usr/bin/env bash
# when: you need to check whether a specific plan+phase commit exists on the current branch —
#   the deterministic gate phase-review uses to distinguish a committed phase from a missing one,
#   replacing the LLM-as-checker anti-pattern with a git-grep truth test.
# usage: phase-commit-gate.sh <plan-label> <phase-id>
# portability: any
# approved: yes
# Re-exec under bash 5+ if PATH resolved an older bash (hooks/MCP can carry a stripped PATH).
if ((BASH_VERSINFO[0] < 5)); then
    # shellcheck disable=SC2016  # ${BASH_VERSINFO[0]} expands in the probed shell, not here.
    for _b in $(command -v -a bash 2>/dev/null) /opt/homebrew/bin/bash /usr/local/bin/bash; do
        [ -x "$_b" ] || continue
        _v=$("$_b" -c 'echo ${BASH_VERSINFO[0]}' 2>/dev/null) || continue
        [ "${_v:-0}" -ge 5 ] && exec "$_b" "$0" "$@"
    done
    echo "requires bash 5+ (found $BASH_VERSION; none on PATH or either Homebrew prefix)" >&2
    exit 78
fi
set -euo pipefail
# phase-commit-gate.sh — exit 0 when a phase commit exists on HEAD; exit 1 when it does not.
#
# Searches git log for a commit whose subject matches the canonical format:
#   "Plan <plan-label> · Phase <phase-id>"
# and emits structured key=value output:
#   COMMIT=<sha>   (if found)  or  COMMIT=MISSING  (if not found)
#   CLEAN=yes|no                   (only when exit 0 — found)
#
# The `|| true` on the git log | grep pipeline guards against `set -o pipefail`
# treating a grep-no-match as an abort (2026-07-27 learning: pipefail + grep +
# empty result → exit 1 from grep, propagated by set -e).
#
# Args:
#   $1 — plan-label  (e.g. 2026-08-09-phase-review-deterministic-gates)
#   $2 — phase-id    (e.g. 1  or  1.2)
#
# Exit codes:
#   0 — commit found on HEAD
#   1 — commit not found, or wrong number of args

usage() {
    echo "usage: phase-commit-gate.sh <plan-label> <phase-id>" >&2
    exit 1
}

[[ $# -eq 2 ]] || usage

PLAN_LABEL="$1"
PHASE_ID="$2"

[[ -n "$PLAN_LABEL" ]] || usage
[[ -n "$PHASE_ID" ]] || usage

PATTERN="Plan ${PLAN_LABEL} · Phase ${PHASE_ID}"

# Resolve the subject-repo root so git calls work from any cwd.
# $0 lives at <repo>/.claude/scripts/phase-commit-gate.sh; two dirname calls reach <repo>.
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
WORKTREE="$(cd "$SCRIPT_DIR/../.." && pwd)"

# Search the log; || true prevents pipefail from aborting on a grep no-match.
MATCHED_LINE="$(git -C "$WORKTREE" log --oneline --grep="$PATTERN" HEAD 2>/dev/null | head -1 || true)"

if [[ -z "$MATCHED_LINE" ]]; then
    echo "COMMIT=MISSING"
    exit 1
fi

# Extract the short SHA (first whitespace-delimited token).
SHA="${MATCHED_LINE%% *}"
echo "COMMIT=${SHA}"

# Report whether the working tree is clean.
if [[ -z "$(git -C "$WORKTREE" status --porcelain)" ]]; then
    echo "CLEAN=yes"
else
    echo "CLEAN=no"
fi

exit 0
