#!/usr/bin/env bash
# plan-tag-on-merge-args-lib.sh — CLI parse, plan resolve, PR verify, version.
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
[[ -n "${_PLAN_TAG_ON_MERGE_ARGS_LIB_SOURCED:-}" ]] && return 0
_PLAN_TAG_ON_MERGE_ARGS_LIB_SOURCED=1
source "${HARNESS_LIB_TEST_ISOLATION:=$(harness exec --path lib/test-isolation.sh)}"
export HARNESS_LIB_TEST_ISOLATION
require_test_isolation "plan-tag-on-merge-args-lib.sh" || {
    unset _PLAN_TAG_ON_MERGE_ARGS_LIB_SOURCED
    return 1
}

ptm_usage() {
    echo "Usage: plan-tag-on-merge.sh --plan <label> --prospective <X.Y.Z> [--release <kind>] [--pr <n|url>] [--current X.Y.Z] [--no-cutover] [--index-fill] [--no-index-fill]" >&2
    echo "       plan-tag-on-merge.sh --no-plan --release <kind> --prospective <X.Y.Z> [--pr <n|url>] [--current X.Y.Z] [--no-cutover]" >&2
    return 1
}

# ptm_parse_args — populate PLAN, PROSPECTIVE, and flag globals from "$@".
ptm_parse_args() {
    PLAN=""
    PROSPECTIVE=""
    RELEASE_OVERRIDE=""
    PR_REF=""
    CURRENT=""
    DO_CUTOVER=true
    DO_INDEX_FILL=true
    NO_PLAN=false
    ptm_consume_args "$@" || return 1
    ptm_validate_args
}

# ptm_consume_args — flag loop only.
ptm_consume_args() {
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
            --release)
                RELEASE_OVERRIDE="${2:-}"
                shift 2
                ;;
            --pr)
                PR_REF="${2:-}"
                shift 2
                ;;
            --current)
                CURRENT="${2:-}"
                shift 2
                ;;
            --no-cutover)
                export DO_CUTOVER=false
                shift
                ;;
            --index-fill)
                export DO_INDEX_FILL=true
                shift
                ;;
            --no-index-fill)
                export DO_INDEX_FILL=false
                shift
                ;;
            --no-plan)
                NO_PLAN=true
                shift
                ;;
            *)
                echo "Error: unknown argument '$1'" >&2
                ptm_usage
                return 1
                ;;
        esac
    done
}

# ptm_validate_args — required flags and mutual exclusion.
ptm_validate_args() {
    if [[ "$NO_PLAN" == "false" ]]; then
        [[ -n "$PLAN" ]] || {
            echo "Error: --plan <label> is required (or use --no-plan with --release <kind>)" >&2
            ptm_usage
            return 1
        }
    else
        [[ -n "$RELEASE_OVERRIDE" ]] || {
            echo "Error: --release <major|minor|patch> is required with --no-plan" >&2
            ptm_usage
            return 1
        }
        [[ -z "$PLAN" ]] || {
            echo "Error: --plan and --no-plan are mutually exclusive" >&2
            ptm_usage
            return 1
        }
    fi
    [[ "$PROSPECTIVE" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || {
        echo "Error: --prospective <X.Y.Z> is required and must be a semver" >&2
        ptm_usage
        return 1
    }
}

# ptm_resolve_plan_and_release — set PLAN_FILE and RELEASE from override or header.
ptm_resolve_plan_and_release() {
    local resolve plan_file_name
    if [[ "$NO_PLAN" == "false" ]]; then
        resolve="$(/opt/homebrew/bin/bash "$SCRIPTS/plan-resolve.sh" "$PLAN")" || {
            echo "Error: could not resolve plan label '$PLAN'" >&2
            return 1
        }
        plan_file_name="$(sed -n 's/^PLAN_FILE=//p' <<<"$resolve")"
        PLAN_FILE="$REPO/plans/$plan_file_name"
        [[ -f "$PLAN_FILE" ]] || {
            echo "Error: plan file not found: $PLAN_FILE" >&2
            return 1
        }
    fi
    if [[ -n "$RELEASE_OVERRIDE" ]]; then
        RELEASE="$RELEASE_OVERRIDE"
    else
        RELEASE="$(
            grep -oiE '^>[[:space:]]*\*\*Release:\*\*[[:space:]]*(major|minor|patch)' "$PLAN_FILE" |
                grep -oiE '(major|minor|patch)$' |
                head -1 |
                tr '[:upper:]' '[:lower:]' || true
        )"
    fi
    case "$RELEASE" in
        major | minor | patch) ;;
        *)
            echo "Error: no '> **Release:** major|minor|patch' header in $PLAN_FILE" >&2
            return 1
            ;;
    esac
}

# ptm_verify_pr — require MERGED + mergeCommit oid; set MERGE_COMMIT.
ptm_verify_pr() {
    local gh_json_args pr_json pr_state
    gh_json_args=(pr view)
    [[ -n "$PR_REF" ]] && gh_json_args+=("$PR_REF")
    gh_json_args+=(--json)
    gh_json_args+=("state,mergeCommit")
    pr_json="$(gh "${gh_json_args[@]}" 2>/dev/null)" || {
        echo "Error: could not read PR state via gh (is the PR open/merged and gh authenticated?)" >&2
        return 1
    }
    pr_state="$(printf '%s' "$pr_json" | jq -r '.state // ""')"
    MERGE_COMMIT="$(printf '%s' "$pr_json" | jq -r '.mergeCommit.oid // ""')"
    if [[ "$pr_state" != "MERGED" ]]; then
        echo "Error: PR is not merged (state=$pr_state). Claude never merges; wait for the maintainer's merge, then re-run when told." >&2
        return 1
    fi
    [[ -n "$MERGE_COMMIT" ]] || {
        echo "Error: PR reports MERGED but no mergeCommit oid — cannot tag the merge commit" >&2
        return 1
    }
}

# ptm_compute_actual — fetch, guarantee merge object, set ACTUAL and tag_msg.
ptm_compute_actual() {
    local nv_args summary
    git -C "$REPO" fetch --tags --quiet 2>/dev/null || true
    if ! git -C "$REPO" cat-file -e "${MERGE_COMMIT}^{commit}" 2>/dev/null; then
        git -C "$REPO" fetch --quiet origin "$MERGE_COMMIT" 2>/dev/null ||
            git -C "$REPO" fetch --quiet origin 2>/dev/null || true
    fi
    git -C "$REPO" cat-file -e "${MERGE_COMMIT}^{commit}" 2>/dev/null || {
        echo "Error: merge commit ${MERGE_COMMIT} is not available locally after fetch — refusing to tag (would otherwise land the tag on the wrong commit)." >&2
        return 1
    }
    nv_args=(--bump "$RELEASE")
    [[ -n "$CURRENT" ]] && nv_args+=(--current "$CURRENT")
    ACTUAL="$(/opt/homebrew/bin/bash "$NEXT_VERSION" "${nv_args[@]}" | sed -n 's/^VERSION_TAG=//p')"
    [[ "$ACTUAL" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || {
        echo "Error: next-version.sh did not emit a valid VERSION_TAG (got '$ACTUAL')" >&2
        return 1
    }
    echo "PLAN_LABEL=${PLAN:-none}"
    echo "MERGE_COMMIT=${MERGE_COMMIT}"
    echo "PROSPECTIVE_VERSION=${PROSPECTIVE}"
    echo "ACTUAL_VERSION=${ACTUAL}"
    if [[ "$NO_PLAN" == "false" ]]; then
        summary="$(
            awk 'NR>1 && $0 !~ /^[[:space:]]*$/ && $0 !~ /^[#>|-]/ { print; exit }' "$PLAN_FILE" |
                cut -c1-72
        )"
        [[ -n "$summary" ]] || summary="Plan ${PLAN} complete"
        export tag_msg="Plan ${PLAN} complete — ${summary}"
    else
        export tag_msg="Ad-hoc ${RELEASE} patch — no associated plan"
    fi
}
