#!/opt/homebrew/bin/bash
# when: the maintainer has squash-merged a plan-final PR and the bot must tag,
#   run land cutover best-effort, and report INDEX-fill / open-bug summary.
# usage: tag-after-merge.sh --plan <label> --prospective <X.Y.Z> [--pr <n|url>]
# approved: yes
# tag-after-merge.sh — single entry for gh-pr-merge Step 4 ("merged").
#
# Wraps bot identity + plan-tag-on-merge + tag confirm + open-bug count so the
# agent does not free-hand gh auth switch / multi-step prose.
set -euo pipefail

REPO="$(git rev-parse --show-toplevel)"
SCRIPTS="$REPO/.claude/scripts"
TAG_ON_MERGE="$SCRIPTS/plan-tag-on-merge.sh"
WITH_BOT="$SCRIPTS/with-bot-identity.sh"
ENUM="$SCRIPTS/plan-bug-enumerate.sh"

usage() {
    echo "Usage: tag-after-merge.sh --plan <label> --prospective <X.Y.Z> [--pr <n|url>]" >&2
    exit 2
}

PLAN=""
PROSPECTIVE=""
PR_REF=""

while [[ $# -gt 0 ]]; do
    case "$1" in
        --plan)
            PLAN="${2:-}"
            shift 2
            ;;
        --prospective)
            PROSPECTIVE="${2:-}"
            shift 2
            ;;
        --pr)
            PR_REF="${2:-}"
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

[[ -n "$PLAN" && -n "$PROSPECTIVE" ]] || usage
[[ -x "$TAG_ON_MERGE" || -f "$TAG_ON_MERGE" ]] || {
    echo "Error: missing $TAG_ON_MERGE" >&2
    exit 1
}
[[ -f "$WITH_BOT" ]] || {
    echo "Error: missing $WITH_BOT" >&2
    exit 1
}

# Optional: verify PR is MERGED before spending bot time (when --pr given).
if [[ -n "$PR_REF" ]]; then
    pr_n="$PR_REF"
    pr_n="${pr_n##*/}"
    pr_n="${pr_n#pull/}"
    state="$(gh pr view "$pr_n" --json state --jq .state 2>/dev/null || true)"
    if [[ "$state" != "MERGED" ]]; then
        echo "Error: PR $pr_n state is '${state:-unknown}', expected MERGED" >&2
        exit 1
    fi
    echo "PR_STATE=MERGED"
    echo "PR=$pr_n"
fi

# Run land under bot identity (assert + tag + cutover + index-fill inside).
tag_out=""
tag_rc=0
set +e
tag_out="$(
    /opt/homebrew/bin/bash "$WITH_BOT" -- \
        /opt/homebrew/bin/bash "$TAG_ON_MERGE" \
        --plan "$PLAN" \
        --prospective "$PROSPECTIVE" \
        ${PR_REF:+--pr "$PR_REF"}
)"
tag_rc=$?
set -e
printf '%s\n' "$tag_out"

if [[ "$tag_rc" -ne 0 ]]; then
    echo "Error: plan-tag-on-merge.sh exited $tag_rc" >&2
    exit "$tag_rc"
fi

# Confirm tag on origin (refs/tags/* only — never master).
if git ls-remote --tags origin "refs/tags/${PROSPECTIVE}" 2>/dev/null | grep -q .; then
    echo "TAG_ON_ORIGIN=${PROSPECTIVE}"
else
    # Tag might use annotated peel; try without refs/ prefix filter.
    if git ls-remote --tags origin 2>/dev/null | grep -E "refs/tags/${PROSPECTIVE}(\^\{\})?$" >/dev/null; then
        echo "TAG_ON_ORIGIN=${PROSPECTIVE}"
    else
        echo "Warning: tag ${PROSPECTIVE} not yet visible on origin (ls-remote); check plan-tag-on-merge output" >&2
    fi
fi

# Open bug count (kind:bug only — never plan items).
open_n=0
if [[ -f "$ENUM" ]]; then
    open_n="$(
        /opt/homebrew/bin/bash "$ENUM" --kind bug 2>/dev/null |
            awk -F'\t' '$2=="open"{c++} END{print c+0}'
    )" || open_n=0
fi
echo "OPEN_BUGS=${open_n}"
echo "STATUS=tag-after-merge-complete"
exit 0
