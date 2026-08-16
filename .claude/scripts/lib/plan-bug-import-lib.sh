#!/usr/bin/env bash
# plan-bug-import-lib.sh — sourceable import helpers for plan-bug.sh.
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
[[ -n "${_PLAN_BUG_IMPORT_LIB_SOURCED:-}" ]] && return 0
_PLAN_BUG_IMPORT_LIB_SOURCED=1
# Isolation: refuse live-tree resolution under BATS without PROJECT_ROOT.
source "${HARNESS_LIB_TEST_ISOLATION:=$(harness exec --path lib/test-isolation.sh)}"
export HARNESS_LIB_TEST_ISOLATION
require_test_isolation "plan-bug-import-lib.sh" || {
    unset _PLAN_BUG_IMPORT_LIB_SOURCED
    return 1
}

# _reliable_existing_plan_id <slug> — id of kind:plan with slug:<slug>, or empty.
# Uses plan-bug-enumerate.sh (direct ref scan), not stale bleve `git bug bug --format json`.
_reliable_existing_plan_id() {
    local slug="$1"
    /opt/homebrew/bin/bash "$ENUMERATE" --kind plan --status all |
        awk -F'\t' -v s="slug:$slug" '
            {
                n = split($3, labels, ",")
                for (i = 1; i <= n; i++) if (labels[i] == s) { print $1; exit }
            }
        '
}

_import_parse_args() {
    local -n _slug=$1 _title=$2 _release=$3 _type=$4 _phases=$5 _body=$6 _dry=$7
    shift 7
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --slug) _slug="${2:-}" && shift 2 ;;
            --title) _title="${2:-}" && shift 2 ;;
            --release) _release="${2:-}" && shift 2 ;;
            --type) _type="${2:-}" && shift 2 ;;
            --phases-file) _phases="${2:-}" && shift 2 ;;
            --body-file) _body="${2:-}" && shift 2 ;;
            --dry-run) _dry=true && shift ;;
            *) die "import: unknown argument '$1'" ;;
        esac
    done
    [[ -n "$_slug" ]] || die "import: --slug is required"
    [[ -n "$_release" ]] || die "import: --release is required"
    [[ -n "$_phases" ]] || die "import: --phases-file is required"
    [[ -f "$_phases" ]] || die "import: --phases-file '$_phases' not found"
    [[ -z "$_body" || -f "$_body" ]] || die "import: --body-file '$_body' not found"
    [[ -n "$_title" ]] || _title="$_slug"
}

_import_plan_labels() {
    local -n _kind=$1 _slug_l=$2 _type_l=$3 _rel_l=$4
    local slug="$5" type="$6" release="$7"
    _kind="$(/opt/homebrew/bin/bash "$LABELS" emit kind plan)" || die "import: bad kind"
    _slug_l="$(/opt/homebrew/bin/bash "$LABELS" emit slug "$slug")" || die "import: bad --slug"
    _type_l="$(/opt/homebrew/bin/bash "$LABELS" emit type "$type")" || die "import: bad --type"
    _rel_l="$(/opt/homebrew/bin/bash "$LABELS" emit release "$release")" || die "import: bad --release"
}

_import_parse_phase_line() {
    local line="$1"
    local -n _node=$2 _state=$3 _deps=$4 _block=$5
    _node="$(printf '%s' "$line" | awk '{print $1}')"
    _state="$(printf '%s' "$line" | awk '{print $2}')"
    _deps="$(printf '%s' "$line" | awk '{print $3}')"
    [[ "$_deps" == "-" ]] && _deps=""
    _block="$(printf '%s' "$line" | awk '{print $4}')"
}

_import_dry_run_phases() {
    local phases_file="$1"
    while IFS= read -r line; do
        [[ -n "$line" ]] || continue
        local p_node p_state p_deps p_blockfile p_label p_header
        _import_parse_phase_line "$line" p_node p_state p_deps p_blockfile
        p_label="$(/opt/homebrew/bin/bash "$LABELS" emit phase "$p_node" "$p_state")" ||
            die "import: bad phase state '$p_state' for node '$p_node'"
        p_header="$(/opt/homebrew/bin/bash "$LABELS" header "$p_node" "$p_deps")" ||
            die "import: bad node/deps grammar for node '$p_node'"
        if [[ -n "$p_blockfile" && -f "$p_blockfile" ]]; then
            printf 'OP: git bug bug comment new <id> -F <phase-%s-body: header + phase markdown>\n' "$p_node"
        else
            printf 'OP: git bug bug comment new <id> -m "%s"\n' "$p_header"
        fi
        printf 'OP: git bug bug label new <id> %s\n' "$p_label"
    done <"$phases_file"
}

_import_write_phase_files() {
    local tmp_dir="$1" phases_file="$2"
    local -n _count=$3
    _count=0
    while IFS= read -r line; do
        [[ -n "$line" ]] || continue
        local p_node p_state p_deps p_blockfile p_label p_header
        _import_parse_phase_line "$line" p_node p_state p_deps p_blockfile
        p_label="$(/opt/homebrew/bin/bash "$LABELS" emit phase "$p_node" "$p_state")" || {
            rm -rf "$tmp_dir"
            die "import: bad phase state '$p_state' for node '$p_node'"
        }
        p_header="$(/opt/homebrew/bin/bash "$LABELS" header "$p_node" "$p_deps")" || {
            rm -rf "$tmp_dir"
            die "import: bad node/deps grammar for node '$p_node'"
        }
        if [[ -n "$p_blockfile" && -f "$p_blockfile" ]]; then
            {
                printf '%s\n' "$p_header"
                cat "$p_blockfile"
            } >"$tmp_dir/phase-${_count}.txt"
        else
            printf '%s\n' "$p_header" >"$tmp_dir/phase-${_count}.txt"
        fi
        printf '%s\n' "$p_label" >"$tmp_dir/phase-${_count}-label.txt"
        _count=$((_count + 1))
    done <"$phases_file"
}

cmd_import() {
    local slug="" title="" release="" type="swift-macro" phases_file="" body_file="" dry_run=false
    _import_parse_args slug title release type phases_file body_file dry_run "$@"
    local kind_label slug_label type_label release_label existing_id
    _import_plan_labels kind_label slug_label type_label release_label "$slug" "$type" "$release"
    existing_id="$(_reliable_existing_plan_id "$slug")"
    if [[ "$dry_run" == true ]]; then
        printf 'DRY-RUN: import --slug %s --release %s --type %s\n' "$slug" "$release" "$type"
        if [[ -n "$existing_id" ]]; then
            printf 'SKIP (already imported: %s)\n' "$existing_id"
            return 0
        fi
        printf 'OP: git bug bug new --non-interactive -t %s -m "Imported plan: %s"\n' "$title" "$slug"
        printf 'OP: git bug bug label new <id> %s %s %s %s\n' \
            "$kind_label" "$slug_label" "$type_label" "$release_label"
        _import_dry_run_phases "$phases_file"
        return 0
    fi
    if [[ -n "$existing_id" ]]; then
        printf '%s\n' "$existing_id"
        return 0
    fi
    local tmp_dir phase_count=0 id_file new_id
    tmp_dir="$(mktemp -d)"
    # shellcheck disable=SC2064
    trap "rm -rf '$tmp_dir'" EXIT
    _import_write_phase_files "$tmp_dir" "$phases_file" phase_count
    id_file="$tmp_dir/new-id.txt"
    with_gitbug_lock _cmd_import_body \
        "$slug" "$title" "$kind_label" "$slug_label" "$type_label" "$release_label" \
        "$tmp_dir" "$phase_count" "$id_file" "${body_file:-}" || {
        rm -rf "$tmp_dir"
        die "import: batch import under lock failed"
    }
    new_id="$(cat "$id_file" 2>/dev/null || true)"
    rm -rf "$tmp_dir"
    [[ -n "$new_id" ]] || die "import: batch import did not return a bug id"
    printf '%s\n' "$new_id"
}

# _cmd_import_body — runs INSIDE with_gitbug_lock. Writes new id to <id_file>.
_cmd_import_body() {
    local slug="$1" title="$2" kind_label="$3" slug_label="$4" type_label="$5" release_label="$6"
    local tmp_dir="$7" phase_count="$8" id_file="$9" body_file="${10:-}"
    local short_id id create_msg
    if [[ -n "$body_file" && -f "$body_file" ]]; then
        create_msg="$(cat "$body_file")"
    else
        create_msg="Imported plan: $slug"
    fi
    short_id="$(git bug bug new --non-interactive -t "$title" -m "$create_msg" |
        head -n1 | awk '{print $1}')"
    [[ -n "$short_id" ]] || return 1
    id="$(git bug bug show "$short_id" --format json | jq -r '.id')"
    [[ -n "$id" ]] || return 1
    printf '%s\n' "$id" >"$id_file"
    git bug bug label new "$id" \
        "$kind_label" "$slug_label" "$type_label" "$release_label" || return 1
    local i
    for ((i = 0; i < phase_count; i++)); do
        local phase_body_file label_file p_label
        phase_body_file="$tmp_dir/phase-${i}.txt"
        label_file="$tmp_dir/phase-${i}-label.txt"
        [[ -f "$phase_body_file" && -f "$label_file" ]] || return 1
        git bug bug comment new "$id" -m "$(cat "$phase_body_file")" || return 1
        p_label="$(cat "$label_file")"
        git bug bug label new "$id" "$p_label" || return 1
    done
}
