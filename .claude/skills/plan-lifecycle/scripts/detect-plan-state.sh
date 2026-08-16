#!/usr/bin/env bash
# Usage: detect-plan-state.sh <PLAN_ID>
# Outputs: MISSING | UNREVIEWED | IN_PROGRESS | COMPLETE
#
# <PLAN_ID> is dual-form (Plan 3.8): a Dewey-decimal label (e.g. 2.16 → Plan2.16.md)
# or a date-slug (e.g. 2026-07-27-affine-traversal → 2026-07-27-affine-traversal.md).
#
# Post-cutover (Plan 2026-07-28-plans-as-a-git-bug-backed-crdt-dag, Phase 5) this
# routes through .claude/scripts/plan-resolve.sh: when a `kind:plan` bug exists
# for the label, the git-bug graph is authoritative and state is derived from the
# phase/<slug>:<state> labels the projector reads; otherwise the reversible
# file-based path (checklist markers in plans/*.md) runs unchanged (D9).
#
# State rules (identical in both paths — a phase is a checklist item):
#   MISSING     — no plan-bug AND the resolved plans/*.md does not exist
#   UNREVIEWED  — plan exists; no phase is complete ([x])
#   IN_PROGRESS — at least one complete but at least one not-complete
#   COMPLETE    — every phase is complete (none [ ] / [~] / [!])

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

if [[ $# -ne 1 ]]; then
    echo "Usage: detect-plan-state.sh <PLAN_ID>" >&2
    exit 1
fi

PLAN_ID="$1"
REPO=$(git rev-parse --show-toplevel)

# Route: git-bug graph when a plan-bug exists, else the file path (D9 fallback).
RESOLVE="$(/opt/homebrew/bin/bash "$REPO/.claude/scripts/plan-resolve.sh" "$PLAN_ID")"
SOURCE="$(sed -n 's/^SOURCE=//p' <<<"$RESOLVE")"
PLAN_BUG_ID="$(sed -n 's/^PLAN_BUG_ID=//p' <<<"$RESOLVE")"
PLAN_FILE_NAME="$(sed -n 's/^PLAN_FILE=//p' <<<"$RESOLVE")"

# derive_state <checked-count> <unchecked-count> — the shared classification both
# paths feed. A phase (a checklist item, or a projected phase state) is either
# complete or not; the two counts alone decide the state.
derive_state() {
    local checked="$1" unchecked="$2"
    if [[ "$checked" -eq 0 ]]; then
        echo "UNREVIEWED"
    elif [[ "$unchecked" -gt 0 ]]; then
        echo "IN_PROGRESS"
    else
        echo "COMPLETE"
    fi
}

if [[ "$SOURCE" == "gitbug" ]]; then
    # git-bug path: derive from the projected Phases-at-a-glance markers, which
    # the projector renders from the phase/<slug>:<state> labels ([x] complete,
    # [ ]/[~]/[!] otherwise). One read of the projection, no second grammar.
    MD="$(/opt/homebrew/bin/bash "$REPO/.claude/scripts/plan-project.sh" plan "$PLAN_BUG_ID" --stdout)"
    CHECKED=$(grep -cE '^\| .* \| \[x\] ' <<<"$MD" || true)
    UNCHECKED=$(grep -cE '^\| .* \| \[( |~|!)\] ' <<<"$MD" || true)
    derive_state "$CHECKED" "$UNCHECKED"
    exit 0
fi

# File fallback (no plan-bug): the resolved plans/*.md checklist markers.
PLAN_FILE="$REPO/plans/${PLAN_FILE_NAME}"
if [[ ! -f "$PLAN_FILE" ]]; then
    echo "MISSING"
    exit 0
fi

CHECKED=$(grep -cE '^\- \[x\]' "$PLAN_FILE" 2>/dev/null || true)
UNCHECKED=$(grep -cE '^\- \[ \]|^\- \[~\]|^\- \[!\]' "$PLAN_FILE" 2>/dev/null || true)
derive_state "$CHECKED" "$UNCHECKED"
