#!/opt/homebrew/bin/bash
# when: plan-review has committed a plan at Ready to implement and must import it into
#   the git-bug DAG (idempotent) and prove SOURCE=gitbug — the skill's post-commit import step.
# usage: post-ready.sh --file plans/<slug>.md | --plan <slug>
# approved: yes
#
# Does NOT commit (that is /git-commit). Only:
#   1) plan-import.sh import --file …
#   2) plan-resolve.sh → require SOURCE=gitbug and non-empty PLAN_BUG_ID
#   3) if plan-assert-gitbug.sh exists, run it (fail-closed)
#
# Exit 0 on success; 1 usage; 2 import/assert failure.

set -euo pipefail

REPO="$(git rev-parse --show-toplevel)"
PLAN_FILE_REL=""
PLAN_LABEL=""

usage() {
    echo "Usage: post-ready.sh --file plans/<slug>.md | --plan <slug>" >&2
    exit 1
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        --file)
            PLAN_FILE_REL="${2:-}"
            shift 2
            ;;
        --plan)
            PLAN_LABEL="${2:-}"
            shift 2
            ;;
        -h | --help) usage ;;
        *)
            echo "Error: unknown arg: $1" >&2
            usage
            ;;
    esac
done

if [[ -n "$PLAN_FILE_REL" ]]; then
    :
elif [[ -n "$PLAN_LABEL" ]]; then
    eval "$(bash "$REPO/.claude/scripts/parse-plan-id.sh" "$PLAN_LABEL")"
    PLAN_FILE_REL="plans/$PLAN_FILE"
else
    usage
fi

# Normalize: allow absolute path
if [[ "$PLAN_FILE_REL" = /* ]]; then
    if [[ "$PLAN_FILE_REL" == "$REPO/"* ]]; then
        PLAN_FILE_REL="${PLAN_FILE_REL#"$REPO"/}"
    else
        echo "Error: --file must be under repo: $PLAN_FILE_REL" >&2
        exit 1
    fi
fi

if [[ ! -f "$REPO/$PLAN_FILE_REL" ]]; then
    echo "Error: plan file not found: $REPO/$PLAN_FILE_REL" >&2
    exit 2
fi

# Derive label for resolve/assert
base="$(basename "$PLAN_FILE_REL")"
label="${base%.md}"
if [[ "$label" =~ ^Plan([0-9]+(\.[0-9]+)*)$ ]]; then
    label="${BASH_REMATCH[1]}"
fi

echo "post-ready: importing $PLAN_FILE_REL (label=$label)"
bash "$REPO/.claude/scripts/plan-import.sh" import --file "$PLAN_FILE_REL"

eval "$(bash "$REPO/.claude/scripts/plan-resolve.sh" "$label")"
echo "post-ready: SOURCE=$SOURCE PLAN_BUG_ID=${PLAN_BUG_ID:-}"

if [[ "${SOURCE:-}" != "gitbug" || -z "${PLAN_BUG_ID:-}" ]]; then
    echo "Error: after import, expected SOURCE=gitbug and non-empty PLAN_BUG_ID" >&2
    exit 2
fi

ASSERT="$REPO/.claude/scripts/plan-assert-gitbug.sh"
if [[ -x "$ASSERT" ]]; then
    bash "$ASSERT" "$label"
    echo "post-ready: plan-assert-gitbug.sh ok"
else
    echo "post-ready: plan-assert-gitbug.sh not present yet — resolve check only"
fi

echo "post-ready: ok PLAN=$label PLAN_BUG_ID=$PLAN_BUG_ID"
