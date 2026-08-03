#!/opt/homebrew/bin/bash
# when: plan-review is about to launch the plan-review workflow and must enforce the hard
#   cap of ONE workflow run per plan slug per review engagement (stop thrash).
# usage: workflow-budget.sh --plan <slug> status|tick|reset
# approved: yes
#
# HARD CAP: at most ONE plan-review workflow invocation per plan slug per budget
# file lifetime (default: this machine's temp dir, keyed by plan slug + day UTC so a
# fresh day does not inherit yesterday's thrash counter — override with
# PLAN_REVIEW_BUDGET_DIR).
#
#   status  — print COUNT=n MAX=1 REMAINING=m; exit 0 always
#   tick    — if COUNT < MAX, increment and print new COUNT; exit 0
#             if COUNT >= MAX, print error and exit 3 (do not launch workflow)
#   reset   — set COUNT=0 (tests / explicit human override only)
#
# Exit codes:
#   0  — ok
#   1  — bad usage
#   3  — budget exhausted (HARD stop — no second review)

set -euo pipefail

readonly PROG_NAME="workflow-budget"
readonly MAX=1
PLAN=""
CMD=""

usage() {
    cat <<'EOF' >&2
usage: workflow-budget.sh --plan <slug> status|tick|reset

Hard-cap plan-review workflow launches at MAX=1 per plan slug (budget file).
EOF
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        --plan)
            PLAN="${2:?}"
            shift 2
            ;;
        status | tick | reset)
            CMD="$1"
            shift
            ;;
        -h | --help)
            usage
            exit 0
            ;;
        *)
            echo "${PROG_NAME}: unknown argument: $1" >&2
            usage
            exit 1
            ;;
    esac
done

[[ -n "$PLAN" && -n "$CMD" ]] || {
    usage
    exit 1
}

# Stable key: slug only (date-slug labels are unique). Sanitize for filesystem.
safe="$(printf '%s' "$PLAN" | tr -c 'A-Za-z0-9._-' '_')"
day="$(date -u +%Y-%m-%d)"
STATE_DIR="${PLAN_REVIEW_BUDGET_DIR:-${TMPDIR:-/tmp}/plan-review-budget}"
mkdir -p "$STATE_DIR"
STATE_FILE="${STATE_DIR}/${day}-${safe}.count"

read_count() {
    if [[ -f "$STATE_FILE" ]]; then
        local c
        c="$(tr -d '[:space:]' <"$STATE_FILE" || true)"
        [[ "$c" =~ ^[0-9]+$ ]] || c=0
        printf '%s' "$c"
    else
        printf '0'
    fi
}

write_count() {
    printf '%s\n' "$1" >"$STATE_FILE"
}

count="$(read_count)"
remaining=$((MAX - count))
if ((remaining < 0)); then
    remaining=0
fi

case "$CMD" in
    status)
        printf 'PLAN=%s\nCOUNT=%s\nMAX=%s\nREMAINING=%s\nSTATE_FILE=%s\n' \
            "$PLAN" "$count" "$MAX" "$remaining" "$STATE_FILE"
        exit 0
        ;;
    reset)
        write_count 0
        printf 'PLAN=%s\nCOUNT=0\nMAX=%s\nREMAINING=%s\n' "$PLAN" "$MAX" "$MAX"
        exit 0
        ;;
    tick)
        if ((count >= MAX)); then
            echo "❌ HALT (${PROG_NAME}): plan-review workflow budget exhausted for plan '${PLAN}'" >&2
            echo "   COUNT=${count} MAX=${MAX} — HARD CAP: at most ${MAX} workflow runs per review engagement." >&2
            echo "   Do NOT launch another plan-review workflow. Report residual findings and stop." >&2
            echo "   (Test/human override only: workflow-budget.sh --plan '${PLAN}' reset)" >&2
            printf 'PLAN=%s\nCOUNT=%s\nMAX=%s\nREMAINING=0\n' "$PLAN" "$count" "$MAX"
            exit 3
        fi
        count=$((count + 1))
        write_count "$count"
        remaining=$((MAX - count))
        printf 'PLAN=%s\nCOUNT=%s\nMAX=%s\nREMAINING=%s\n' \
            "$PLAN" "$count" "$MAX" "$remaining"
        exit 0
        ;;
esac
