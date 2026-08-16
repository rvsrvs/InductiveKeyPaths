#!/usr/bin/env bash
# plan-tag-on-merge-land-lib.sh — finish-land and INDEX-fill helpers.
# Not an executable. Sourced by the driver; no set -e (caller owns errexit).
# Do not clobber SCRIPT_DIR.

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
[[ -n "${_PLAN_TAG_ON_MERGE_LAND_LIB_SOURCED:-}" ]] && return 0
_PLAN_TAG_ON_MERGE_LAND_LIB_SOURCED=1
source "${HARNESS_LIB_TEST_ISOLATION:=$(harness exec --path lib/test-isolation.sh)}"
export HARNESS_LIB_TEST_ISOLATION
require_test_isolation "plan-tag-on-merge-land-lib.sh" || {
    unset _PLAN_TAG_ON_MERGE_LAND_LIB_SOURCED
    return 1
}

# finish_plan_bug_at_land <version> — stamp landed: + close the plan-bug after the
# annotated tag is already pushed (bug 60ad96f). Best-effort / NON-BLOCKING.
finish_plan_bug_at_land() {
    local ver="$1" resolve_out src bug_id finish_out finish_rc=0 ltb
    if ! command -v git-bug >/dev/null 2>&1 && ! git bug version >/dev/null 2>&1; then
        echo "PLAN_BUG_CLOSE_SKIPPED=no-gitbug"
        return 0
    fi
    if [[ ! -x "$PLANBUG" && ! -f "$PLANBUG" ]]; then
        echo "Warning: plan-bug.sh missing; plan-bug not closed after tag." >&2
        echo "PLAN_BUG_CLOSE_SKIPPED=no-plan-bug-sh"
        return 0
    fi
    resolve_out="$(/opt/homebrew/bin/bash "$RESOLVE" "$PLAN" 2>/dev/null || true)"
    src="$(printf '%s\n' "$resolve_out" | sed -n 's/^SOURCE=//p')"
    bug_id="$(printf '%s\n' "$resolve_out" | sed -n 's/^PLAN_BUG_ID=//p')"
    if [[ "$src" != "gitbug" || -z "$bug_id" ]]; then
        local plan_file="$REPO/plans/${PLAN}.md"
        if [[ -f "$plan_file" && -f "$IMPORT" ]]; then
            ltb="$(land_timeout_bin)"
            if [[ -n "$ltb" ]]; then
                "$ltb" "${LAND_CUTOVER_TIMEOUT}" /opt/homebrew/bin/bash "$IMPORT" import --file "$plan_file" >/dev/null 2>&1 || true
            else
                /opt/homebrew/bin/bash "$IMPORT" import --file "$plan_file" >/dev/null 2>&1 || true
            fi
            resolve_out="$(/opt/homebrew/bin/bash "$RESOLVE" "$PLAN" 2>/dev/null || true)"
            src="$(printf '%s\n' "$resolve_out" | sed -n 's/^SOURCE=//p')"
            bug_id="$(printf '%s\n' "$resolve_out" | sed -n 's/^PLAN_BUG_ID=//p')"
        fi
    fi
    if [[ "$src" != "gitbug" || -z "$bug_id" ]]; then
        echo "Warning: plan-bug for '${PLAN}' not in store after land; cannot stamp landed:/close (SOURCE=${src:-?}). Run plan-import + plan-bug finish-land by hand." >&2
        echo "PLAN_BUG_CLOSE_SKIPPED=no-plan-bug"
        return 0
    fi
    finish_out="$(/opt/homebrew/bin/bash "$PLANBUG" finish-land --plan "$bug_id" --version "$ver" 2>&1)" || finish_rc=$?
    if [[ "$finish_rc" -ne 0 ]]; then
        echo "Warning: plan-bug finish-land failed for ${PLAN} (${bug_id:0:7}) version ${ver} (rc=${finish_rc}); tag is live. Recovery: bash .claude/scripts/plan-bug.sh finish-land --plan ${bug_id} --version ${ver}" >&2
        printf '%s\n' "$finish_out" | sed 's/^/  /' >&2 || true
        echo "PLAN_BUG_CLOSE_FAILED=${bug_id}"
        return 0
    fi
    while IFS= read -r line; do
        case "$line" in
            PLAN_BUG_CLOSED=* | LANDED=*) printf '%s\n' "$line" ;;
        esac
    done <<<"$finish_out"
    return 0
}

# run_index_fill <version> — post-merge INDEX fill + correction PR (default ON).
run_index_fill() {
    local ver="$1"
    if [[ "$NO_PLAN" == "true" ]]; then
        echo "INDEX_FILL=skipped"
        return 0
    fi
    if ! $DO_INDEX_FILL; then
        echo "INDEX_FILL=skipped"
        return 0
    fi
    if [[ ! -x "$INDEX_FILL" && ! -f "$INDEX_FILL" ]]; then
        echo "Warning: plan-index-fill-on-land.sh missing; INDEX not filled." >&2
        echo "INDEX_FILL=missing"
        return 0
    fi
    local fill_out fill_rc=0
    fill_out="$(/opt/homebrew/bin/bash "$INDEX_FILL" --plan "$PLAN" --version "$ver" 2>&1)" || fill_rc=$?
    while IFS= read -r line; do
        case "$line" in
            PLAN_LABEL=* | VERSION=*) ;;
            STATUS=*)
                echo "INDEX_FILL_STATUS=${line#STATUS=}"
                ;;
            *)
                printf '%s\n' "$line"
                ;;
        esac
    done <<<"$fill_out"
    if [[ "$fill_rc" -ne 0 ]]; then
        echo "Warning: plan-index-fill-on-land.sh exited ${fill_rc}; tag is already live. Recovery: bash .claude/scripts/plan-index-fill-on-land.sh --plan ${PLAN} --version ${ver}" >&2
    fi
    return 0
}

# ptm_run_cutover — best-effort single-plan import when the landing plan is not
# already SOURCE=gitbug. Timeout/failure is a warning; the tag is already live.
ptm_run_cutover() {
    local resolve_src cutover_rc=0 plan_file ltb
    resolve_src="$(/opt/homebrew/bin/bash "$RESOLVE" "$PLAN" 2>/dev/null | sed -n 's/^SOURCE=//p' || true)"
    if [[ "$resolve_src" == "gitbug" ]]; then
        echo "# cutover: $PLAN already SOURCE=gitbug — skipping"
        return 0
    fi
    plan_file="$REPO/plans/${PLAN}.md"
    if [[ -f "$plan_file" && -f "$IMPORT" ]]; then
        ltb="$(land_timeout_bin)"
        if [[ -n "$ltb" ]]; then
            "$ltb" "$LAND_CUTOVER_TIMEOUT" /opt/homebrew/bin/bash "$IMPORT" import --file "$plan_file" >/dev/null 2>&1 || cutover_rc=$?
        else
            /opt/homebrew/bin/bash "$IMPORT" import --file "$plan_file" >/dev/null 2>&1 || cutover_rc=$?
        fi
        if [[ "$cutover_rc" -ne 0 ]]; then
            echo "Warning: single-plan import failed for ${PLAN} (rc=${cutover_rc}); the tag ref is pushed. finish_plan_bug_at_land will retry." >&2
        fi
    fi
}

# ptm_land_matching — no-drift path: tag, optional cutover, finish-land, fill, wiki.
ptm_land_matching() {
    echo "DRIFT=false"
    tag_actual || {
        echo "Error: tag-release.sh failed to push the tag ref for $ACTUAL" >&2
        return 1
    }
    if $DO_CUTOVER && [[ "$NO_PLAN" == "false" ]]; then
        ptm_run_cutover
    fi
    [[ "$NO_PLAN" == "false" ]] && finish_plan_bug_at_land "$ACTUAL"
    [[ "$NO_PLAN" == "true" ]] && echo "NO_PLAN=true"
    run_index_fill "$ACTUAL"
    [[ "$NO_PLAN" == "false" ]] && wiki_archive_plan "$PLAN"
    echo "STATUS=tagged"
    return 0
}

# ptm_land_drift — D6 post-merge reconcile: tag actual, correction branch, never master.
ptm_land_drift() {
    local correction_branch
    echo "DRIFT=true"
    echo "Warning: prospective ($PROSPECTIVE) != actual ($ACTUAL) — a parallel plan-final landed in between (D6 post-merge drift). Preparing a correction PR; no master push." >&2
    correction_branch="correction/${PLAN:-no-plan}-${ACTUAL}"
    git -C "$REPO" -c advice.detachedHead=false checkout --quiet -B "$correction_branch" "$MERGE_COMMIT"
    if [[ "$NO_PLAN" == "false" ]]; then
        /opt/homebrew/bin/bash "$FINAL_TAG" --stamp-landed --plan "$PLAN" --version "$ACTUAL" >/dev/null
        git -C "$REPO" add -- "$PLAN_FILE" >/dev/null 2>&1 || true
        if ! git -C "$REPO" diff --cached --quiet; then
            git -C "$REPO" commit -q -m "Correct Landed: for Plan ${PLAN} to ${ACTUAL} (post-merge version drift, D6)"
        fi
    fi
    tag_actual || {
        echo "Error: tag-release.sh failed to push the tag ref for $ACTUAL (drift path)" >&2
        return 1
    }
    [[ "$NO_PLAN" == "false" ]] && finish_plan_bug_at_land "$ACTUAL"
    [[ "$NO_PLAN" == "true" ]] && echo "NO_PLAN=true"
    run_index_fill "$ACTUAL"
    [[ "$NO_PLAN" == "false" ]] && wiki_archive_plan "$PLAN"
    echo "CORRECTION_BRANCH=${correction_branch}"
    echo "STATUS=drift-correction"
    echo "Prepared correction branch '$correction_branch' with the corrected Landed: header. Push it and open a correction PR — never push master. INDEX fill is a separate index-fill/* branch when needed." >&2
    return 0
}
