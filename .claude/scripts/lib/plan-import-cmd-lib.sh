#!/usr/bin/env bash
# plan-import-cmd-lib.sh — retro-label and round-trip subcommands.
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
[[ -n "${_PLAN_IMPORT_CMD_LIB_SOURCED:-}" ]] && return 0
_PLAN_IMPORT_CMD_LIB_SOURCED=1
source "${HARNESS_LIB_TEST_ISOLATION:=$(harness exec --path lib/test-isolation.sh)}"
export HARNESS_LIB_TEST_ISOLATION
require_test_isolation "plan-import-cmd-lib.sh" || {
    unset _PLAN_IMPORT_CMD_LIB_SOURCED
    return 1
}

_read_kindless_ids() {
    git bug bug --format json |
        jq -r 'map(select(all(.labels[]?; (startswith("kind:") | not)))) | .[].id'
}
kindless_ids() {
    with_store_lock _read_kindless_ids
}

cmd_retro_label() {
    local dry=false
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --dry-run) dry=true && shift ;;
            *) die "retro-label: unknown argument '$1'" ;;
        esac
    done
    local kind_bug count=0 id
    kind_bug="$(/opt/homebrew/bin/bash "$LABELS" emit kind bug)"
    local ids=()
    while IFS= read -r id; do
        [[ -n "$id" ]] && ids+=("$id")
    done < <(kindless_ids)
    for id in ${ids[@]+"${ids[@]}"}; do
        if [[ "$dry" == true ]]; then
            printf 'WOULD-LABEL %s → %s\n' "$id" "$kind_bug"
        else
            with_store_lock git bug bug label new "$id" "$kind_bug" >/dev/null ||
                die "retro-label: labelling $id failed"
        fi
        count=$((count + 1))
    done
    printf '# %d bug(s) %s kind:bug\n' "$count" \
        "$([[ "$dry" == true ]] && printf 'would get' || printf 'labelled')"
}

file_signature() {
    local file="$1" n node block state
    printf 'title=%s\n' "$(plan_title "$file")"
    while IFS= read -r n; do
        [[ -n "$n" ]] || continue
        node="$(phase_node_slug "$n")"
        block="$(phase_block "$file" "$n")"
        state="$(checklist_state "$block")"
        printf 'node=%s state=%s\n' "$node" "$state"
    done < <(phase_numbers "$file") | LC_ALL=C sort
}

bug_signature() {
    local id="$1" md
    md="$(/opt/homebrew/bin/bash "$PROJECT" plan "$id" --stdout)"
    printf 'title=%s\n' "$(sed -n 's/^# \(.*\)$/\1/p' <<<"$md" | head -n1)"
    sed -n 's/^| \([a-z0-9-]*\) | \[[ x~!]\] \([a-z-]*\) |$/node=\1 state=\2/p' \
        <<<"$md" | LC_ALL=C sort
}

cmd_round_trip() {
    local file=""
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --file) file="${2:-}" && shift 2 ;;
            *) die "round-trip: unknown argument '$1'" ;;
        esac
    done
    local repo files=() f
    repo="$(git rev-parse --show-toplevel)"
    if [[ -n "$file" ]]; then
        files=("$file")
    else
        while IFS= read -r f; do
            [[ -n "$f" ]] && files+=("$f")
        done < <(find "$repo/plans" -maxdepth 1 -name '*.md' ! -name 'INDEX.md' -print | LC_ALL=C sort)
    fi
    local ok=0 bad=0 slug id fsig bsig
    for f in "${files[@]}"; do
        slug="$(basename "$f" .md)"
        /opt/homebrew/bin/bash "$LABELS" emit slug "$slug" >/dev/null 2>&1 || continue
        id="$(existing_plan_id "$slug")"
        if [[ -z "$id" ]]; then
            printf 'PLAN %s: MISMATCH (not imported)\n' "$slug"
            bad=$((bad + 1))
            continue
        fi
        fsig="$(file_signature "$f")"
        bsig="$(bug_signature "$id")"
        if [[ "$fsig" == "$bsig" ]]; then
            printf 'PLAN %s: OK\n' "$slug"
            ok=$((ok + 1))
        else
            printf 'PLAN %s: MISMATCH\n' "$slug"
            diff <(printf '%s\n' "$fsig") <(printf '%s\n' "$bsig") | sed 's/^/    /' || true
            bad=$((bad + 1))
        fi
    done
    printf '# round-trip: %d OK, %d mismatch\n' "$ok" "$bad"
    ((bad == 0))
}
