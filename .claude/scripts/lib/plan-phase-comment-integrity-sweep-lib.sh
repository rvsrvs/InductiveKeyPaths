#!/usr/bin/env bash
# plan-phase-comment-integrity-sweep-lib.sh — sourceable scan/repair helpers.
# Not an executable. No set -e. Do not clobber SCRIPT_DIR.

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
[[ -n "${_PLAN_PHASE_COMMENT_INTEGRITY_SWEEP_LIB_SOURCED:-}" ]] && return 0
_PLAN_PHASE_COMMENT_INTEGRITY_SWEEP_LIB_SOURCED=1
# Isolation: refuse live-tree resolution under BATS without PROJECT_ROOT.
source "${HARNESS_LIB_TEST_ISOLATION:=$(harness exec --path lib/test-isolation.sh)}"
export HARNESS_LIB_TEST_ISOLATION
require_test_isolation "plan-phase-comment-integrity-sweep-lib.sh" || {
    unset _PLAN_PHASE_COMMENT_INTEGRITY_SWEEP_LIB_SOURCED
    return 1
}

: "${ENUMERATE_SCRIPT:=}"
: "${REIMPORT:=}"
: "${repair:=false}"
: "${dry_run:=false}"

if ! declare -F die >/dev/null 2>&1; then
    die() {
        echo "Error: $1" >&2
        exit 1
    }
fi

integrity_collect_stub_rows() {
    local ids_tsv="$1"
    local re='\A<!-- node: ([a-z0-9-]+) --><!-- deps: [^>]*-->[ \t\r\n]*\z'
    local id _bug_st _labels _title bug_json bug_rows
    rows=""
    while IFS=$'\t' read -r id _bug_st _labels _title; do
        [[ -n "$id" ]] || continue
        bug_json="$(plan_bug_json "$id")" || continue
        bug_rows="$(printf '%s' "$bug_json" | jq -r --arg re "$re" '
            {
                id: .id,
                status: .status,
                slug: ([.labels[]? | select(startswith("slug:")) | sub("^slug:"; "")] | .[0] // ""),
                msgs: [.comments[1:][]?.message // ""]
            }
            | .id as $id | .status as $st | .slug as $slug
            | .msgs[]
            | select(test($re))
            | [$id, $st, $slug, match($re).captures[0].string] | @tsv
        ' 2>/dev/null || true)"
        [[ -n "$bug_rows" ]] && rows="${rows}${bug_rows}"$'\n'
    done <<<"$ids_tsv"
    rows="${rows%$'\n'}"
}

integrity_maybe_repair() {
    local slug="$1" verdict="$2" file="$3"
    local fixed_now=false
    if [[ -n "${excluded_slugs[$slug]:-}" ]]; then
        if [[ "$verdict" == "REPAIRABLE" && "$repair" == true && -z "${repaired_slugs[$slug]:-}" ]]; then
            repaired_slugs[$slug]=1
            printf '# SKIPPING slug=%s (excluded)\n' "$slug" >&2
        fi
    elif [[ "$verdict" == "REPAIRABLE" && "$repair" == true ]]; then
        if [[ "$dry_run" == true ]]; then
            if [[ -z "${repaired_slugs[$slug]:-}" ]]; then
                repaired_slugs[$slug]=1
                printf '# WOULD-REPAIR slug=%s via: %s --file %s\n' "$slug" "$REIMPORT" "$file" >&2
            fi
        else
            if [[ -z "${repaired_slugs[$slug]:-}" ]]; then
                repaired_slugs[$slug]=1
                printf '# REPAIRING slug=%s via plan-reimport.sh\n' "$slug" >&2
                /opt/homebrew/bin/bash "$REIMPORT" --file "$file" >&2 ||
                    die "repair: plan-reimport.sh failed for '$file'"
            fi
            fixed_now=true
        fi
    fi
    [[ "$fixed_now" == true ]] || unrepaired=$((unrepaired + 1))
}

integrity_report_rows() {
    local repo="$1"
    local id st slug node file phase_n verdict
    found=0
    unrepaired=0
    declare -gA repaired_slugs=()
    while IFS=$'\t' read -r id st slug node; do
        [[ -n "$id" ]] || continue
        found=$((found + 1))
        file="$repo/plans/$slug.md"
        verdict="NEEDS-MANUAL-REVIEW"
        if [[ -f "$file" ]]; then
            phase_n="$(node_to_phase_number "$file" "$node" || true)"
            if [[ -n "$phase_n" ]] && phase_block_has_content "$file" "$phase_n"; then
                verdict="REPAIRABLE"
            fi
        fi
        printf '%s\t%s\t%s\t%s\t%s\n' "$id" "$st" "$slug" "$node" "$verdict"
        integrity_maybe_repair "$slug" "$verdict" "$file"
    done <<<"$rows"
}

integrity_run() {
    local status="$1"
    local repo ids_tsv
    repo="$(subject_repo_root)" || die "not inside a git worktree"
    ids_tsv="$(/opt/homebrew/bin/bash "$ENUMERATE_SCRIPT" --kind plan --status "$status")" ||
        die "cannot enumerate kind:plan bugs"
    [[ -n "$ids_tsv" ]] || {
        echo "# plan-phase-comment-integrity-sweep: no kind:plan bugs found"
        return 0
    }
    integrity_collect_stub_rows "$ids_tsv"
    [[ -n "$rows" ]] || {
        echo "# plan-phase-comment-integrity-sweep: no stub phase comments found"
        return 0
    }
    integrity_report_rows "$repo"
    printf '# %d stub phase comment(s) found; %d need manual review\n' "$found" "$unrepaired" >&2
    [[ "$unrepaired" -eq 0 ]]
}
