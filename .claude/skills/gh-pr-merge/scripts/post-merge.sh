#!/opt/homebrew/bin/bash
# when: the maintainer said "merged" and you must decide whether this PR is a
#   plan-final land (run tag-after-merge) or an ordinary merge (no version tag).
# usage: post-merge.sh --pr <n|url> [--plan <label> --prospective <X.Y.Z>]
# approved: yes
# post-merge.sh — single entry for "merged" (session audit P0).
#
# Classifies the PR, then either:
#   PLAN_FINAL → tag-after-merge.sh --plan … --prospective … --pr …
#   NON_PLAN   → print NO_TAG=true + reason and exit 0 (do not invent a version)
#
# Classification (first match wins):
#   1. Explicit --plan + --prospective (recovery / land-prep skipped path).
#   2. PR title matches land-prep form:
#        Plan <label> · Phase <N> — land <X.Y.Z>
#   3. Otherwise NON_PLAN (e.g. skill/script PR #118-class).
#
# Never merges. Never pushes master. Never free-hands gh auth switch.
set -euo pipefail

REPO="$(git rev-parse --show-toplevel)"
TAG_AFTER="$REPO/.claude/skills/gh-pr-merge/scripts/tag-after-merge.sh"

# Land-prep squash / plan-final PR title (em-dash). Same form as plan-land-prep.sh.
LAND_TITLE_RE='^Plan (.+) · Phase ([^ ]+) — land ([0-9]+\.[0-9]+\.[0-9]+)$'

usage() {
    echo "Usage: post-merge.sh --pr <n|url> [--plan <label> --prospective <X.Y.Z>]" >&2
    exit 2
}

PR_REF=""
PLAN=""
PROSPECTIVE=""

while [[ $# -gt 0 ]]; do
    case "$1" in
        --pr)
            PR_REF="${2:-}"
            shift 2
            ;;
        --plan)
            PLAN="${2:-}"
            shift 2
            ;;
        --prospective)
            PROSPECTIVE="${2:-}"
            shift 2
            ;;
        -h | --help)
            usage
            ;;
        *)
            echo "Unknown arg: $1" >&2
            usage
            ;;
    esac
done

[[ -n "$PR_REF" ]] || usage
# Recovery path requires both or neither.
if [[ -n "$PLAN" || -n "$PROSPECTIVE" ]]; then
    [[ -n "$PLAN" && -n "$PROSPECTIVE" ]] || {
        echo "Error: --plan and --prospective must be passed together" >&2
        exit 2
    }
    [[ "$PROSPECTIVE" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || {
        echo "Error: --prospective must be X.Y.Z (got '$PROSPECTIVE')" >&2
        exit 2
    }
fi

command -v gh >/dev/null 2>&1 || {
    echo "Error: gh is not installed" >&2
    exit 1
}

pr_n="$PR_REF"
pr_n="${pr_n##*/}"
pr_n="${pr_n#pull/}"

pr_json="$(gh pr view "$pr_n" --json state,title,mergeCommit,url 2>/dev/null)" || {
    echo "Error: could not read PR $pr_n via gh" >&2
    exit 1
}
state="$(printf '%s' "$pr_json" | jq -r '.state // ""')"
title="$(printf '%s' "$pr_json" | jq -r '.title // ""')"
merge_oid="$(printf '%s' "$pr_json" | jq -r '.mergeCommit.oid // ""')"
url="$(printf '%s' "$pr_json" | jq -r '.url // ""')"

echo "PR=$pr_n"
echo "PR_URL=$url"
echo "PR_STATE=$state"
echo "PR_TITLE=$title"
echo "MERGE_COMMIT=${merge_oid:-}"

if [[ "$state" != "MERGED" ]]; then
    echo "Error: PR $pr_n is not MERGED (state=$state) — wait for the maintainer merge" >&2
    exit 1
fi

CLASS=""
REASON=""

if [[ -n "$PLAN" && -n "$PROSPECTIVE" ]]; then
    CLASS="PLAN_FINAL"
    REASON="explicit --plan/--prospective (recovery or pre-known land-prep values)"
elif [[ "$title" =~ $LAND_TITLE_RE ]]; then
    PLAN="${BASH_REMATCH[1]}"
    # FINAL_PHASE="${BASH_REMATCH[2]}"  # not required by tag-after-merge
    PROSPECTIVE="${BASH_REMATCH[3]}"
    CLASS="PLAN_FINAL"
    REASON="PR title matches plan-land-prep form"
else
    CLASS="NON_PLAN"
    REASON="PR title is not plan-final land form and no --plan/--prospective override"
fi

echo "CLASS=$CLASS"
echo "REASON=$REASON"

if [[ "$CLASS" == "NON_PLAN" ]]; then
    echo "NO_TAG=true"
    echo "STATUS=no-tag-ordinary-merge"
    echo "HINT=Nothing to tag. Latest release tag unchanged. If this was meant to be a plan-final land, re-land via plan-land-prep on a branch, or re-run: post-merge.sh --pr $pr_n --plan <label> --prospective <X.Y.Z>"
    exit 0
fi

echo "PLAN_LABEL=$PLAN"
echo "PROSPECTIVE_VERSION=$PROSPECTIVE"
echo "NO_TAG=false"

# Test hook: classification only (no tag / no network beyond gh pr view).
if [[ "${POST_MERGE_CLASSIFY_ONLY:-}" == "1" ]]; then
    echo "STATUS=classify-only"
    exit 0
fi

[[ -f "$TAG_AFTER" ]] || {
    echo "Error: missing $TAG_AFTER" >&2
    exit 1
}

# Delegate full bot identity + tag + store + index-fill path.
exec /opt/homebrew/bin/bash "$TAG_AFTER" \
    --plan "$PLAN" \
    --prospective "$PROSPECTIVE" \
    --pr "$pr_n"
