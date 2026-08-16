#!/usr/bin/env bash
# plan-index-merge-lib.sh — sourceable helpers for plan-index.sh.
# Not an executable. Sourced by the driver; no set -e. Do not clobber SCRIPT_DIR.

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
[[ -n "${_PLAN_INDEX_MERGE_LIB_SOURCED:-}" ]] && return 0
_PLAN_INDEX_MERGE_LIB_SOURCED=1
source "${HARNESS_LIB_TEST_ISOLATION:=$(harness exec --path lib/test-isolation.sh)}"
export HARNESS_LIB_TEST_ISOLATION
require_test_isolation "plan-index-merge-lib.sh" || {
    unset _PLAN_INDEX_MERGE_LIB_SOURCED
    return 1
}

# ---------------------------------------------------------------------------
# check / repair [--dry-run]
#
# Source of truth: each row's own recorded Tag URL (column 7). The plan id is a
# label and is no longer used to reconstruct a version (Plan 3.2, D1 — the
# tag_to_plan_id bijection is gone). A row is CONSISTENT when either:
#   - it carries no tag URL (Tag cell is "—", still in-progress/pending), or
#   - it carries a tag URL whose basename equals the stored Version cell AND its
#     status is "complete".
# An inconsistent row (tag URL present but Version mismatched or status not
# complete) is repaired by re-running `complete <id> <its own tag url>`, which
# rewrites Version + status from that URL. Nothing is derived from git tags.
# ---------------------------------------------------------------------------
_do_repair_tagged_rows() {
    awk '
        BEGIN { FS = "|" }
        $2 ~ /\[[^]]+\]\([^)]+\.md\)/ {
            id = $2; gsub(/^[[:space:]]*\[/, "", id); sub(/\].*/, "", id)
            ver = $4; gsub(/^[[:space:]]+|[[:space:]]+$/, "", ver)
            st = $5; gsub(/^[[:space:]]+|[[:space:]]+$/, "", st)
            tag = $6
            if (match(tag, /\(https?:\/\/[^)]+\)/)) {
                url = substr(tag, RSTART + 1, RLENGTH - 2)
                printf "%s\t%s\t%s\t%s\n", id, ver, st, url
            }
        }' "$INDEX"
}

do_repair() {
    local dry_run=false
    [[ "${1:-}" == "--dry-run" ]] && dry_run=true
    if [[ ! -f "$INDEX" ]]; then
        echo "No plans/INDEX.md; nothing to check"
        return 0
    fi
    local -a stale_ids=() stale_urls=() stale_reasons=()
    local row_id ver status tag_url tag_ver
    while IFS=$'\t' read -r row_id ver status tag_url; do
        [[ -z "$row_id" ]] && continue
        tag_ver=$(basename "$tag_url")
        if [[ "$ver" == "$tag_ver" && "$status" == "complete" ]]; then
            continue
        fi
        stale_ids+=("$row_id")
        stale_urls+=("$tag_url")
        if [[ "$status" != "complete" ]]; then
            stale_reasons+=("status '${status}' expected 'complete' (tag ${tag_ver})")
        else
            stale_reasons+=("Version '${ver}' expected '${tag_ver}'")
        fi
    done < <(_do_repair_tagged_rows)
    local n_stale=${#stale_ids[@]}
    if ((n_stale == 0)); then
        echo "plans/INDEX.md is consistent with its recorded tags"
        return 0
    fi
    local i
    if $dry_run; then
        echo "plans/INDEX.md needs repair (--dry-run, no changes made):"
        for ((i = 0; i < n_stale; i++)); do
            echo "  Plan ${stale_ids[$i]}: ${stale_reasons[$i]}"
        done
        return 1
    fi
    for ((i = 0; i < n_stale; i++)); do
        do_complete "${stale_ids[$i]}" "${stale_urls[$i]}"
        echo "Fixed Plan ${stale_ids[$i]}: ${stale_reasons[$i]}"
    done
    return 0
}

# ---------------------------------------------------------------------------
# merge-resolve — union two INDEX sides by plan link/slug (bug f948e53 / D5).
#
# Usage:
#   merge-resolve --ours <file> --theirs <file> [--out <file>]
#   merge-resolve [--out <file>]   # read conflicted plans/INDEX.md with markers
#
# Rules (deterministic):
#   - Union by plan id extracted from the Plan column link.
#   - Same id: prefer the row that is complete with a semver Version over
#     pending/in-progress; if both complete, prefer the higher semver Version;
#     if still tied, prefer --ours.
#   - Sort with entry_lt (date-slugs then residual Dewey).
#   - Never whole-file gitbug regen (stays on the file path even under a whole
#     store — like set-row).
# ---------------------------------------------------------------------------

# _extract_index_rows <file> — print data rows (full |…| lines), skipping
# conflict markers and non-table lines.
