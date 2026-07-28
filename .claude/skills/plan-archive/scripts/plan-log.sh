#!/opt/homebrew/bin/bash
# plan-log.sh — Append an Implementation History section to a plan file.
#
# Captures phase commits from the current branch and writes them as a
# Markdown section at the end of the plan file (Dewey plans/Plan<id>.md or a
# date-slug plans/<slug>.md). Call this BEFORE the squash merge so the history
# survives into the final commit.
#
# Usage: plan-log.sh <plan-id> [--base <commit-ish>]
#   <plan-id>   Dual-form plan label (Plan 3.8): a Dewey-decimal id (e.g. 2.5) or
#               a date-slug (e.g. 2026-07-27-affine-traversal)
#   --base      Base commit to diff against (default: origin/master)
#
# Exits 0 whether or not commits are found; exits 1 on hard errors.

set -euo pipefail

REPO=$(git rev-parse --show-toplevel)
plan_id="${1:-}"
base="origin/master"

shift || true
while [[ $# -gt 0 ]]; do
    case "$1" in
        --base)
            base="$2"
            shift 2
            ;;
        *)
            echo "Unknown option: $1" >&2
            exit 1
            ;;
    esac
done

[[ -z "$plan_id" ]] && {
    echo "Usage: plan-log.sh <plan-id> [--base <commit-ish>]" >&2
    exit 1
}

# Resolve the plan file (Dewey or date-slug) via the shared dual-form resolver.
plan_file_name="$(bash "$REPO/.claude/scripts/parse-plan-id.sh" "$plan_id" | sed -n 's/^PLAN_FILE=//p')"
plan_file="$REPO/plans/${plan_file_name}"
[[ -f "$plan_file" ]] || {
    echo "ERROR: $plan_file not found" >&2
    exit 1
}

# Guard: skip if section already present (idempotent)
if grep -q "^## Implementation History" "$plan_file"; then
    echo "Implementation History already present in ${plan_file_name} — skipping" >&2
    exit 0
fi

# Collect all commits between base and HEAD, oldest first.
# The ·· (U+00B7 middle dots) in the grep pattern catch bullet-separated title styles.
# Dual-form (Plan 3.8): the Dewey subject reads `Plan <id> · Phase N …`, while a
# date-slug subject leads with the bare slug label `<slug> · Phase N …` (the slug
# IS the label, no `Plan ` prefix). Make the `Plan ` prefix optional so one grep
# matches both forms; the id is regex-escaped so slug/Dewey dots are literal.
esc_id="${plan_id//\./\\.}"
phase_commits=$(
    git -C "$REPO" log --reverse --oneline "${base}..HEAD" 2>/dev/null |
        grep -iE "(Plan[[:space:]]+)?${esc_id}[[:space:]··]" ||
        true
)

if [[ -z "$phase_commits" ]]; then
    echo "No phase commits found for Plan ${plan_id} between ${base} and HEAD" >&2
    exit 0
fi

{
    printf '\n---\n\n## Implementation History\n\n'
    while IFS= read -r line; do
        sha="${line%% *}"
        msg="${line#* }"
        # SC2016: backticks are literal markdown, not command substitution
        # shellcheck disable=SC2016
        printf -- '- `%s` %s\n' "$sha" "$msg"
    done <<<"$phase_commits"
} >>"$plan_file"

echo "Appended Implementation History to plans/${plan_file_name}"
