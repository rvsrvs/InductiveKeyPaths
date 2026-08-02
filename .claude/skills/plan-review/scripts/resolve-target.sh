#!/opt/homebrew/bin/bash
# when: plan-review must resolve which plan file to review — either an explicit
#   plan id/slug, or the default un-landed target when the arg is omitted.
# usage: resolve-target.sh [<plan-id|slug|PlanN.md>]
# approved: yes
#
# Prints eval-able lines:
#   PLAN=...
#   PLAN_FILE=...          # bare filename under plans/
#   PLAN_ABS=...           # absolute path
#   RESOLVE_MODE=arg|index-in-progress|draft-file
#
# Default (no arg) priority:
#   1) Last in-progress row in plans/INDEX.md (if any)
#   2) Newest plans/*.md that is not yet landed (Landed placeholder or missing semver)
#   3) Fail closed
#
# Exit 0 success; 1 usage; 2 no target found / missing file.

set -euo pipefail

REPO="$(git rev-parse --show-toplevel)"
PARSE_PLAN_ID="$REPO/.claude/scripts/parse-plan-id.sh"
PLANS_DIR="$REPO/plans"
INDEX="$PLANS_DIR/INDEX.md"

usage() {
    echo "Usage: resolve-target.sh [<plan-id|slug|PlanN.md>]" >&2
    echo "  With arg: resolve via parse-plan-id.sh and require plans/<file>." >&2
    echo "  No arg: last INDEX in-progress row, else newest un-landed plan file." >&2
    exit 1
}

# True if plan file has a concrete landed semver (not the land-time placeholder).
is_landed_file() {
    local f="$1"
    [[ -f "$f" ]] || return 1
    # Match: > **Landed:** 0.3.24  (optional trailing junk)
    if grep -E -q '^> \*\*Landed:\*\* [0-9]+\.[0-9]+\.[0-9]+' "$f"; then
        return 0
    fi
    return 1
}

# Strip leading Plan prefix from Dewey filenames for PLAN= value.
plan_label_from_file() {
    local base="$1"
    local plan="${base%.md}"
    if [[ "$plan" == Plan* ]]; then
        plan="${plan#Plan}"
    fi
    printf '%s' "$plan"
}

emit() {
    local plan="$1" plan_file="$2" mode="$3"
    local abs="$PLANS_DIR/$plan_file"
    if [[ ! -f "$abs" ]]; then
        echo "Error: plan file not found: $abs" >&2
        exit 2
    fi
    printf 'PLAN=%s\n' "$plan"
    printf 'PLAN_FILE=%s\n' "$plan_file"
    printf 'PLAN_ABS=%s\n' "$abs"
    printf 'RESOLVE_MODE=%s\n' "$mode"
}

# --- explicit arg ---
if [[ $# -gt 1 ]]; then
    usage
fi

if [[ $# -eq 1 ]]; then
    local_arg="$1"
    # Allow bare PlanN.md / slug.md pass-through
    if [[ "$local_arg" == *.md ]]; then
        base="$(basename "$local_arg")"
        plan="$(plan_label_from_file "$base")"
        emit "$plan" "$base" "arg"
        exit 0
    fi
    # parse-plan-id prints PLAN= / PLAN_FILE=
    # shellcheck disable=SC1090
    eval "$("$PARSE_PLAN_ID" "$local_arg")"
    # shellcheck disable=SC2153
    emit "${PLAN:?}" "${PLAN_FILE:?}" "arg"
    exit 0
fi

# --- default: INDEX in-progress ---
if [[ -f "$INDEX" ]]; then
    # Table rows: | [slug](file.md) | title | ver | status | ...
    # Pick last in-progress status cell.
    mapfile -t ip_rows < <(grep -E '^\|.*\|.*\|.*\| *in-progress *\|' "$INDEX" || true)
    if [[ ${#ip_rows[@]} -gt 0 ]]; then
        last="${ip_rows[$((${#ip_rows[@]} - 1))]}"
        # Extract first markdown link target …](file.md)
        file="$(printf '%s' "$last" | sed -nE 's/.*\]\(([^)]+\.md)\).*/\1/p' | head -1)"
        if [[ -n "$file" ]]; then
            file="$(basename "$file")"
            plan="$(plan_label_from_file "$file")"
            emit "$plan" "$file" "index-in-progress"
            exit 0
        fi
    fi
fi

# --- default: newest un-landed plan file ---
# Prefer date-slug names; include Plan*.md drafts if any remain unlanded.
newest=""
newest_mtime=0
shopt -s nullglob
for f in "$PLANS_DIR"/*.md; do
    base="$(basename "$f")"
    [[ "$base" == "INDEX.md" ]] && continue
    if is_landed_file "$f"; then
        continue
    fi
    # mtime as epoch
    mt="$(stat -f %m "$f" 2>/dev/null || stat -c %Y "$f")"
    if [[ "$mt" -ge "$newest_mtime" ]]; then
        newest_mtime="$mt"
        newest="$f"
    fi
done
shopt -u nullglob

if [[ -n "$newest" ]]; then
    file="$(basename "$newest")"
    plan="$(plan_label_from_file "$file")"
    emit "$plan" "$file" "draft-file"
    exit 0
fi

echo "Error: no un-landed plan found (INDEX has no in-progress row; no draft plans/*.md)." >&2
exit 2
