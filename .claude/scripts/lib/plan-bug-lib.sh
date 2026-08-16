#!/usr/bin/env bash
# plan-bug-lib.sh — sourceable command helpers for plan-bug.sh (non-import).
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
[[ -n "${_PLAN_BUG_LIB_SOURCED:-}" ]] && return 0
_PLAN_BUG_LIB_SOURCED=1
# Isolation: refuse live-tree resolution under BATS without PROJECT_ROOT.
source "${HARNESS_LIB_TEST_ISOLATION:=$(harness exec --path lib/test-isolation.sh)}"
export HARNESS_LIB_TEST_ISOLATION
require_test_isolation "plan-bug-lib.sh" || {
    unset _PLAN_BUG_LIB_SOURCED
    return 1
}

if ! declare -F die >/dev/null 2>&1; then
    die() {
        echo "Error: $1" >&2
        exit 1
    }
fi

timeout_bin() {
    if command -v timeout >/dev/null 2>&1; then
        printf 'timeout'
    elif command -v gtimeout >/dev/null 2>&1; then
        printf 'gtimeout'
    fi
}

require_body() {
    local file="$1" text="$2"
    if [[ -n "$file" ]]; then
        [[ -z "$text" ]] || die "give only one of --body-file / --body"
        [[ -f "$file" ]] || die "--body-file '$file' not found"
        cat "$file"
    elif [[ -n "$text" ]]; then
        printf '%s' "$text"
    else
        die "one of --body-file / --body is required"
    fi
}

cmd_new() {
    local slug="" title="" type="swift-macro" release="" body_file="" body=""
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --slug) slug="${2:-}" && shift 2 ;;
            --title) title="${2:-}" && shift 2 ;;
            --type) type="${2:-}" && shift 2 ;;
            --release) release="${2:-}" && shift 2 ;;
            --body-file) body_file="${2:-}" && shift 2 ;;
            --body) body="${2:-}" && shift 2 ;;
            *) die "new: unknown argument '$1'" ;;
        esac
    done
    [[ -n "$slug" ]] || die "new: --slug is required"
    [[ -n "$title" ]] || die "new: --title is required"
    [[ -n "$release" ]] || die "new: --release is required"
    local slug_label type_label release_label kind_label msg id
    kind_label="$(/opt/homebrew/bin/bash "$LABELS" emit kind plan)" || die "new: bad kind"
    slug_label="$(/opt/homebrew/bin/bash "$LABELS" emit slug "$slug")" || die "new: bad --slug"
    type_label="$(/opt/homebrew/bin/bash "$LABELS" emit type "$type")" || die "new: bad --type"
    release_label="$(/opt/homebrew/bin/bash "$LABELS" emit release "$release")" || die "new: bad --release"
    msg="$(require_body "$body_file" "$body" 2>/dev/null || printf '%s' "$title")"
    id="$(git bug bug new --non-interactive -t "$title" -m "$msg" | head -n1 | awk '{print $1}')"
    [[ -n "$id" ]] || die "new: git-bug did not return a bug id"
    with_gitbug_lock git bug bug label new "$id" \
        "$kind_label" "$slug_label" "$type_label" "$release_label" || die "new: labelling failed"
    printf '%s\n' "$id"
}

node_status_label() {
    local id="$1" node="$2"
    git bug bug show "$id" --format json |
        jq -r --arg p "phase/$node:" '.labels[]? | select(startswith($p))' |
        head -n1
}

node_present() {
    local id="$1" node="$2" body
    while IFS= read -r body; do
        [[ -n "$body" ]] || continue
        if [[ "$(/opt/homebrew/bin/bash "$LABELS" parse-header --node "$body" 2>/dev/null)" == "$node" ]]; then
            return 0
        fi
    done < <(git bug bug show "$id" --format json | jq -r '.comments[]?.message')
    return 1
}

_phase_add_write() {
    local id="$1" node="$2" header="$3" body_file="$4" body="$5"
    local phase_md comment tmp status_label
    phase_md="$(require_body "$body_file" "$body")"
    comment="$header"$'\n'"$phase_md"
    tmp="$(mktemp)"
    printf '%s' "$comment" >"$tmp"
    /opt/homebrew/bin/bash "$LABELS" validate-comment "$tmp" || {
        rm -f "$tmp"
        die "phase-add: assembled comment is not a well-formed node block"
    }
    with_gitbug_lock git bug bug comment new "$id" -m "$comment" || {
        rm -f "$tmp"
        die "phase-add: adding the phase comment failed"
    }
    rm -f "$tmp"
    status_label="$(/opt/homebrew/bin/bash "$LABELS" emit phase "$node" not-started)"
    with_gitbug_lock git bug bug label new "$id" "$status_label" ||
        die "phase-add: stamping the initial status label failed"
}

cmd_phase_add() {
    local id="" node="" deps="" body_file="" body=""
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --plan) id="${2:-}" && shift 2 ;;
            --node) node="${2:-}" && shift 2 ;;
            --deps) deps="${2:-}" && shift 2 ;;
            --body-file) body_file="${2:-}" && shift 2 ;;
            --body) body="${2:-}" && shift 2 ;;
            *) die "phase-add: unknown argument '$1'" ;;
        esac
    done
    [[ -n "$id" ]] || die "phase-add: --plan is required"
    [[ -n "$node" ]] || die "phase-add: --node is required"
    local header
    header="$(/opt/homebrew/bin/bash "$LABELS" header "$node" "$deps")" || die "phase-add: bad node/deps grammar"
    if node_present "$id" "$node"; then
        return 0
    fi
    _phase_add_write "$id" "$node" "$header" "$body_file" "$body"
}

cmd_phase_status() {
    local id="" node="" state=""
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --plan) id="${2:-}" && shift 2 ;;
            --node) node="${2:-}" && shift 2 ;;
            --state) state="${2:-}" && shift 2 ;;
            *) die "phase-status: unknown argument '$1'" ;;
        esac
    done
    [[ -n "$id" ]] || die "phase-status: --plan is required"
    [[ -n "$node" ]] || die "phase-status: --node is required"
    [[ -n "$state" ]] || die "phase-status: --state is required"
    local new_label current
    new_label="$(/opt/homebrew/bin/bash "$LABELS" emit phase "$node" "$state")" || die "phase-status: bad state"
    current="$(node_status_label "$id" "$node")"
    [[ "$current" == "$new_label" ]] && return 0
    if [[ -n "$current" ]]; then
        with_gitbug_lock git bug bug label rm "$id" "$current" ||
            die "phase-status: removing the prior status label failed"
    fi
    with_gitbug_lock git bug bug label new "$id" "$new_label" ||
        die "phase-status: adding the new status label failed"
}

plan_release_kind() {
    local id="$1" kind
    kind="$(git bug bug show "$id" --format json |
        jq -r '.labels[]? | select(startswith("release:")) | sub("^release:"; "")' |
        head -n1)"
    [[ -n "$kind" ]] || return 1
    printf '%s\n' "$kind"
}

close_plan_bug() {
    local id="$1" current tb rc
    current="$(git bug bug show "$id" --field status 2>/dev/null || true)"
    [[ "$current" == closed ]] && return 0
    tb="$(timeout_bin)"
    rc=0
    if [[ -n "$tb" ]]; then
        # shellcheck disable=SC2016
        "$tb" "$LAND_CLOSE_TIMEOUT" /opt/homebrew/bin/bash -c '
            set -euo pipefail
            source "$1"
            with_gitbug_lock git bug bug status close "$2"
        ' _ "$HARNESS_LIB_GITBUG_STORE_LOCK" "$id" || rc=$?
    else
        with_gitbug_lock git bug bug status close "$id" || rc=$?
    fi
    return "$rc"
}

_land_store_side() {
    local id="$1" version="$2" landed_label
    landed_label="$(/opt/homebrew/bin/bash "$LABELS" emit landed "$version")" || die "land: bad computed version '$version'"
    with_gitbug_lock git bug bug label new "$id" "$landed_label" || die "land: stamping landed: failed"
    close_plan_bug "$id" || die "land: closing the plan-bug failed (a wedged close leaves landed:-but-open; re-run land to resume the close)"
}

cmd_land() {
    local id="" retries=""
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --plan) id="${2:-}" && shift 2 ;;
            --max-retries) retries="${2:-}" && shift 2 ;;
            *) die "land: unknown argument '$1'" ;;
        esac
    done
    [[ -n "$id" ]] || die "land: --plan is required"
    local release tag_args tag_out version
    release="$(with_store_lock plan_release_kind "$id")" || die "land: plan-bug has no release: label"
    tag_args=(--bump "$release" --message "Release ($release) for plan $id" --plan-label "$id")
    [[ -n "$retries" ]] && tag_args+=(--max-retries "$retries")
    tag_out="$(/opt/homebrew/bin/bash "$TAG_RELEASE" "${tag_args[@]}")" || die "land: tag-release.sh failed"
    version="${tag_out#TAGGED=}"
    [[ "$tag_out" == TAGGED=* && -n "$version" ]] || die "land: could not read the tagged version"
    with_store_lock _land_store_side "$id" "$version"
    printf 'LANDED=%s\n' "$version"
}

_finish_land_stamp() {
    local id="$1" version="$2" existing="$3"
    [[ -n "$existing" ]] && return 0
    local landed_label
    landed_label="$(/opt/homebrew/bin/bash "$LABELS" emit landed "$version")" ||
        die "finish-land: bad version '$version'"
    with_gitbug_lock git bug bug label new "$id" "$landed_label" ||
        die "finish-land: stamping landed: failed"
}

cmd_finish_land() {
    local id="" version=""
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --plan) id="${2:-}" && shift 2 ;;
            --version) version="${2:-}" && shift 2 ;;
            *) die "finish-land: unknown argument '$1'" ;;
        esac
    done
    [[ -n "$id" ]] || die "finish-land: --plan is required"
    [[ -n "$version" ]] || die "finish-land: --version is required"
    [[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] ||
        die "finish-land: --version must be X.Y.Z (got '$version')"
    git bug bug show "$id" --format json |
        jq -e 'any(.labels[]?; . == "kind:plan")' >/dev/null ||
        die "finish-land: bug $id is not a kind:plan bug"
    local existing
    existing="$(git bug bug show "$id" --format json |
        jq -r '[.labels[]? | select(startswith("landed:"))] | first // empty')"
    _finish_land_stamp "$id" "$version" "$existing"
    close_plan_bug "$id" ||
        die "finish-land: closing the plan-bug failed (re-run finish-land to resume the close)"
    printf 'PLAN_BUG_CLOSED=%s\n' "$id"
    if [[ -z "$existing" ]]; then
        printf 'LANDED=%s\n' "$version"
    else
        printf 'LANDED=%s\n' "${existing#landed:}"
    fi
}
