#!/usr/bin/env bash
# plan-tag-on-merge-lib.sh — sourceable helpers for plan-tag-on-merge.sh.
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
[[ -n "${_PLAN_TAG_ON_MERGE_LIB_SOURCED:-}" ]] && return 0
_PLAN_TAG_ON_MERGE_LIB_SOURCED=1
source "${HARNESS_LIB_TEST_ISOLATION:=$(harness exec --path lib/test-isolation.sh)}"
export HARNESS_LIB_TEST_ISOLATION
require_test_isolation "plan-tag-on-merge-lib.sh" || {
    unset _PLAN_TAG_ON_MERGE_LIB_SOURCED
    return 1
}

# land_timeout_bin — the coreutils timeout binary (brew `timeout`, or g-prefixed
# `gtimeout`); empty if neither is present.
land_timeout_bin() {
    if command -v timeout >/dev/null 2>&1; then
        printf 'timeout'
    elif command -v gtimeout >/dev/null 2>&1; then
        printf 'gtimeout'
    fi
}

# assert_tag_targets_merge — post-tag assertion (Plan 2026-07-30-land-path-
# hardening Phase 4 / D4 / 14a41a0). After the tag write, the annotated tag must
# point at MERGE_COMMIT and that commit must be an ancestor of origin/master.
assert_tag_targets_merge() {
    local version="$1"
    local tagged expected master_ref
    tagged="$(git -C "$REPO" rev-list -n1 "$version" 2>/dev/null || true)"
    expected="$(git -C "$REPO" rev-parse "${MERGE_COMMIT}^{commit}")"
    if [[ -z "$tagged" ]]; then
        echo "Error: post-tag assertion: tag '${version}' not found after tag write." >&2
        return 1
    fi
    if [[ "$tagged" != "$expected" ]]; then
        echo "Error: post-tag assertion FAILED: tag '${version}' points at ${tagged}, expected merge commit ${expected}. Refusing to leave a tag on the wrong commit (14a41a0)." >&2
        git -C "$REPO" tag -d "$version" >/dev/null 2>&1 || true
        git -C "$REPO" push origin ":refs/tags/${version}" >/dev/null 2>&1 || true
        return 1
    fi
    if git -C "$REPO" rev-parse --verify --quiet origin/master >/dev/null 2>&1; then
        master_ref=origin/master
    elif git -C "$REPO" rev-parse --verify --quiet master >/dev/null 2>&1; then
        master_ref=master
    else
        echo "Error: post-tag assertion: neither origin/master nor master is available to check ancestry." >&2
        git -C "$REPO" tag -d "$version" >/dev/null 2>&1 || true
        git -C "$REPO" push origin ":refs/tags/${version}" >/dev/null 2>&1 || true
        return 1
    fi
    if ! git -C "$REPO" merge-base --is-ancestor "$tagged" "$master_ref"; then
        echo "Error: post-tag assertion FAILED: tag '${version}' commit ${tagged} is not an ancestor of ${master_ref} (orphaned/non-master tip; 14a41a0). Expected merge commit ${expected}." >&2
        git -C "$REPO" tag -d "$version" >/dev/null 2>&1 || true
        git -C "$REPO" push origin ":refs/tags/${version}" >/dev/null 2>&1 || true
        return 1
    fi
    return 0
}

# tag_actual — push ONLY the annotated tag ref onto the squash-merge commit.
# NEVER tag HEAD and NEVER checkout the merge commit (14a41a0).
tag_actual() {
    local rc tagged_line version merge_sha
    : "${tag_msg:?tag_msg must be set by the driver}"
    if ! merge_sha="$(git -C "$REPO" rev-parse --verify "${MERGE_COMMIT}^{commit}" 2>/dev/null)"; then
        echo "Error: merge commit ${MERGE_COMMIT} is not a commit object; refusing to tag HEAD (would land the tag on the pre-squash branch tip)." >&2
        return 1
    fi
    if tagged_line="$(
        /opt/homebrew/bin/bash "$TAG_RELEASE" --bump "$RELEASE" --plan-label "${PLAN:-none}" \
            --message "$tag_msg" --commit "$merge_sha"
    )"; then
        version="$(sed -n 's/^TAGGED=//p' <<<"$tagged_line")"
        if [[ -z "$version" ]] || ! assert_tag_targets_merge "$version"; then
            rc=1
        else
            rc=0
            printf '%s\n' "$tagged_line"
        fi
    else
        rc=1
    fi
    return $rc
}
