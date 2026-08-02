#!/opt/homebrew/bin/bash
set -euo pipefail
# Usage: bash parse-args.sh [<PLAN>] [--end-phase N] [--pause-before-pr]
#                           [--pause-before-merge] [--resume wf_ID]
# Outputs PLAN, PLAN_FILE, END_PHASE, PAUSE_BEFORE_PR,
#         PAUSE_BEFORE_MERGE, RESUME_RUN_ID — one per line, shell-quoted.
#
# PLAN may be omitted when exactly one open kind:plan bug exists (D5 default PLAN).
# Multiple open plans → list them and exit 2. Zero open → require explicit PLAN.
#
# No VERSION is derived here (Plan 3.8 Phase 3): the concrete release version is
# computed at LAND from the plan's declared `> **Release:** <kind>` header on top
# of origin's max tag (Plan 3.2 land-time versioning, run by gh-pr-merge /
# tag-release.sh). The old Dewey `PLAN → 0.N.M` derivation was dead under that
# model and would mis-handle a date-slug label, so it is removed.

PLAN="" END_PHASE="" PAUSE_BEFORE_PR=false PAUSE_BEFORE_MERGE=false RESUME_RUN_ID=""
REPO="$(git rev-parse --show-toplevel)"

# resolve_default_plan — print the single open kind:plan slug, or empty.
# Multiple open plans: print them to stderr and return 2.
resolve_default_plan() {
    local enum="$REPO/.claude/scripts/plan-bug-enumerate.sh"
    local line slug open_slugs=()
    [[ -f "$enum" ]] || return 1
    while IFS= read -r line; do
        [[ -n "$line" ]] || continue
        # TSV: id \t status \t labels \t title — status field open
        local status labels
        status="$(printf '%s\n' "$line" | awk -F'\t' '{print $2}')"
        [[ "$status" == "open" ]] || continue
        labels="$(printf '%s\n' "$line" | awk -F'\t' '{print $3}')"
        slug="$(printf '%s\n' "$labels" | tr ',' '\n' | sed -n 's/^slug://p' | head -n1)"
        [[ -n "$slug" ]] || continue
        open_slugs+=("$slug")
    done < <(/opt/homebrew/bin/bash "$enum" --kind plan 2>/dev/null || true)

    if [[ ${#open_slugs[@]} -eq 1 ]]; then
        printf '%s\n' "${open_slugs[0]}"
        return 0
    fi
    if [[ ${#open_slugs[@]} -eq 0 ]]; then
        echo "Error: PLAN argument required (no open kind:plan bugs to default)" >&2
        return 1
    fi
    echo "Error: PLAN argument required — multiple open kind:plan bugs:" >&2
    local s
    for s in "${open_slugs[@]}"; do
        echo "  - $s" >&2
    done
    return 2
}

if [[ -z "${1:-}" || "$1" == --* ]]; then
    if ! PLAN="$(resolve_default_plan)"; then
        exit $?
    fi
    echo "PLAN_DEFAULT=$PLAN" >&2
else
    PLAN="$1"
    shift
fi

# Resolve the plan file name through the canonical dual-form resolver so both
# Dewey (PlanN.md) and date-slug (<slug>.md, Plan 3.8) labels map correctly.
# Never hardcode a "Plan" prefix — it is invalid for date-slug plans and would
# point every downstream ledger/plan-file read at a nonexistent path.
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
