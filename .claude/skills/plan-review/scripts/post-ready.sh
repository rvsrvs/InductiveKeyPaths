#!/opt/homebrew/bin/bash
# when: plan-review has committed a plan at Ready to implement and must import it into
#   the git-bug DAG (idempotent) and fail-closed re-assert SOURCE=gitbug for date-slugs
#   (hard-gate plan D1/D3; second gate after plan-create).
# usage: post-ready.sh --file plans/<slug>.md | --plan <slug>
# approved: yes
#
# Does NOT commit (that is /git-commit). Only:
#   1) plan-import.sh import --file … (idempotent)
#   2) date-slug: plan-assert-gitbug.sh (required, fail-closed)
#      Dewey / intentional SOURCE=file: skip hard assert (legacy fallback)
#
# Exit 0 on success; 1 usage / resolve / assert exit 1; 2 import / hard-gate (assert exit 2).

set -euo pipefail

REPO="$(git rev-parse --show-toplevel)"
PLAN_FILE_REL=""
PLAN_LABEL=""

usage() {
    echo "Usage: post-ready.sh --file plans/<slug>.md | --plan <slug>" >&2
    exit 1
}

# True when label is a schedulable date-slug YYYY-MM-DD-kebab.
is_date_slug() {
    local s="$1"
    [[ "$s" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}-[a-z0-9]+(-[a-z0-9]+)*$ ]]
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
    eval "$(/opt/homebrew/bin/bash "$REPO/.claude/scripts/parse-plan-id.sh" "$PLAN_LABEL")"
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
if ! /opt/homebrew/bin/bash "$REPO/.claude/scripts/plan-import.sh" import --file "$PLAN_FILE_REL"; then
    echo "Error: plan-import failed for $PLAN_FILE_REL" >&2
    exit 2
fi

# Dewey / non-date-slug: keep reversible SOURCE=file fallback; do not hard-fail.
if ! is_date_slug "$label"; then
    eval "$(/opt/homebrew/bin/bash "$REPO/.claude/scripts/plan-resolve.sh" "$label")" || true
    echo "post-ready: non-date-slug label — skip hard assert (SOURCE=${SOURCE:-?} PLAN_BUG_ID=${PLAN_BUG_ID:-})"
    echo "post-ready: ok PLAN=$label (legacy/Dewey path)"
    exit 0
fi

ASSERT="$REPO/.claude/scripts/plan-assert-gitbug.sh"
if [[ ! -x "$ASSERT" ]]; then
    echo "Error: plan-assert-gitbug.sh missing or not executable — hard-gate required for date-slug Ready" >&2
    exit 1
fi

assert_rc=0
/opt/homebrew/bin/bash "$ASSERT" "$label" || assert_rc=$?
case "$assert_rc" in
    0)
        eval "$(/opt/homebrew/bin/bash "$REPO/.claude/scripts/plan-resolve.sh" "$label")"
        echo "post-ready: plan-assert-gitbug.sh ok SOURCE=$SOURCE PLAN_BUG_ID=$PLAN_BUG_ID"
        echo "post-ready: ok PLAN=$label PLAN_BUG_ID=$PLAN_BUG_ID"
        exit 0
        ;;
    1)
        echo "Error: Ready re-assert exit 1 (malformed label / resolve failure). Fix label or environment; not Ready." >&2
        exit 1
        ;;
    2)
        echo "Error: Ready re-assert exit 2 (SOURCE=file or empty PLAN_BUG_ID). Retry import / store lock; not Ready. Do not soft-continue on SOURCE=file for a new date-slug." >&2
        exit 2
        ;;
    *)
        echo "Error: Ready re-assert unexpected exit $assert_rc; not Ready." >&2
        exit 2
        ;;
esac
