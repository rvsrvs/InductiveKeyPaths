#!/usr/bin/env bash
# when: plan-review surfaced a design concern that must be tracked as a kind:bug entry — file it
#   with the standard title, body and label, under the git-bug store lock.
# usage: plan-review-file-design-bug.sh --plan <label> --item <text> --rationale <text>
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
# plan-review-file-design-bug.sh — the filing half of plan-review-complete's File phase (A5).
#
# WHAT IT REPLACES. One agent per concern, each handed a prose recipe: the exact
# `git bug bug new --non-interactive` invocation, the title template with a JavaScript
# `dc.item.slice(0, 60)` truncation baked into it, the body template, and a follow-up
# `git bug bug label new <id> kind:bug`. A truncation, two templates and a two-step write —
# none of it a judgement, and the store lock was missing from the recipe entirely.
#
# TITLE_MAX is 60 because that is what the JavaScript did; keeping the number rather than
# rounding it keeps existing titles and new ones the same shape.
#
# Output — one JSON object: { "bugId", "title", "filed" }
#
# Exit codes:
#   0 — the object was printed; `filed` is false when git-bug refused
#   1 — bad arguments

readonly TITLE_MAX=60

PLAN=""
ITEM=""
RATIONALE=""
while [[ $# -gt 0 ]]; do
    case "$1" in
        --plan)
            PLAN="${2:?--plan requires a value}"
            shift 2
            ;;
        --item)
            ITEM="${2:?--item requires a value}"
            shift 2
            ;;
        --rationale)
            RATIONALE="${2:-}"
            shift 2
            ;;
        *)
            echo "plan-review-file-design-bug: unknown argument: $1" >&2
            exit 1
            ;;
    esac
done
[[ -n "$PLAN" && -n "$ITEM" ]] || {
    echo "plan-review-file-design-bug: --plan and --item are required" >&2
    exit 1
}
command -v yq >/dev/null 2>&1 || {
    echo "plan-review-file-design-bug: yq is not installed (brew install yq)" >&2
    exit 1
}

# shellcheck disable=SC1090
source "${HARNESS_LIB_GITBUG_STORE_LOCK:=$(harness exec --path lib/gitbug-store-lock.sh)}"
export HARNESS_LIB_GITBUG_STORE_LOCK

title="design concern (${PLAN}): ${ITEM:0:TITLE_MAX}"
body="Design concern surfaced during plan-review of ${PLAN}.

Item: ${ITEM}

Rationale: ${RATIONALE}"

bug_id=""
filed=false
if bug_id="$(with_store_lock git bug bug new --non-interactive --title "$title" --message "$body" 2>/dev/null)"; then
    # `git bug bug new` prints the new id on stdout, sometimes with a trailing note line.
    bug_id="${bug_id%%$'\n'*}"
    bug_id="${bug_id##* }"
    if with_store_lock git bug bug label new "$bug_id" kind:bug >/dev/null 2>&1; then
        filed=true
    fi
fi

PD_ID="$bug_id" PD_TITLE="$title" PD_FILED="$filed" \
    yq -n -o=json \
    '.bugId = strenv(PD_ID) | .title = strenv(PD_TITLE) | .filed = (strenv(PD_FILED) == "true")'
