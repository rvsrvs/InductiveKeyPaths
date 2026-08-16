#!/usr/bin/env bash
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
# Usage: bash parse-args.sh <PLAN> [--end-phase N] [--pause-before-pr]
#                           [--pause-before-merge] [--resume wf_ID]
# Outputs PLAN, PLAN_FILE, END_PHASE, PAUSE_BEFORE_PR,
#         PAUSE_BEFORE_MERGE, RESUME_RUN_ID — one per line, shell-quoted.
#
# No VERSION is derived here (Plan 3.8 Phase 3): the concrete release version is
# computed at LAND from the plan's declared `> **Release:** <kind>` header on top
# of origin's max tag (Plan 3.2 land-time versioning, run by gh-pr-merge /
# tag-release.sh). The old Dewey `PLAN → 0.N.M` derivation was dead under that
# model and would mis-handle a date-slug label, so it is removed.

PLAN="" END_PHASE="" PAUSE_BEFORE_PR=false PAUSE_BEFORE_MERGE=false RESUME_RUN_ID=""

if [[ -z "${1:-}" || "$1" == --* ]]; then
    echo "Error: PLAN argument required" >&2
    exit 1
fi
PLAN="$1"
shift
# Resolve the plan file name through the canonical dual-form resolver so both
# Dewey (PlanN.md) and date-slug (<slug>.md, Plan 3.8) labels map correctly.
# Never hardcode a "Plan" prefix — it is invalid for date-slug plans and would
# point every downstream ledger/plan-file read at a nonexistent path.
REPO="$(git rev-parse --show-toplevel)"
PLAN_FILE="$(/opt/homebrew/bin/bash "$REPO/.claude/scripts/parse-plan-id.sh" "$PLAN" | sed -n 's/^PLAN_FILE=//p')"

while [[ $# -gt 0 ]]; do
    case "$1" in
        --end-phase)
            END_PHASE="${2:-}"
            shift 2
            ;;
        --pause-before-pr)
            PAUSE_BEFORE_PR=true
            shift
            ;;
        --pause-before-merge)
            PAUSE_BEFORE_MERGE=true
            shift
            ;;
        --resume)
            RESUME_RUN_ID="${2:-}"
            shift 2
            ;;
        *)
            echo "Unknown arg: $1" >&2
            exit 1
            ;;
    esac
done

printf 'PLAN=%q\nPLAN_FILE=%q\nEND_PHASE=%q\n' \
    "$PLAN" "$PLAN_FILE" "$END_PHASE"
printf 'PAUSE_BEFORE_PR=%q\nPAUSE_BEFORE_MERGE=%q\nRESUME_RUN_ID=%q\n' \
    "$PAUSE_BEFORE_PR" "$PAUSE_BEFORE_MERGE" "$RESUME_RUN_ID"
