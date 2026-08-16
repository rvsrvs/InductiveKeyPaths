#!/usr/bin/env bash
# plan-import-import-lib.sh — import_one + cmd_import helpers.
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
[[ -n "${_PLAN_IMPORT_IMPORT_LIB_SOURCED:-}" ]] && return 0
_PLAN_IMPORT_IMPORT_LIB_SOURCED=1
source "${HARNESS_LIB_TEST_ISOLATION:=$(harness exec --path lib/test-isolation.sh)}"
export HARNESS_LIB_TEST_ISOLATION
require_test_isolation "plan-import-import-lib.sh" || {
    unset _PLAN_IMPORT_IMPORT_LIB_SOURCED
    return 1
}

_read_existing_plan_id() {
    local slug="$1"
    git bug bug --format json |
        jq -r --arg s "slug:$slug" \
            'map(select(any(.labels[]?; . == $s))) | .[].id' | head -n1
}
existing_plan_id() {
    with_store_lock _read_existing_plan_id "$1"
}

import_one_warns() {
    local file="$1" extra_line postamble
    while IFS= read -r extra_line; do
        [[ -n "$extra_line" ]] || continue
        echo "import: WARN: '$file': dropping plan-level frontmatter line (file-only, never round-tripped): $extra_line" >&2
    done < <(plan_frontmatter_extra "$file")
    postamble="$(plan_trailing_postamble "$file")"
    if [[ -n "${postamble//[[:space:]]/}" ]]; then
        echo "import: WARN: '$file': dropping trailing postamble content (not captured by bulk import; run plan-reimport.sh --file $file after import to capture it): $(printf '%s' "$postamble" | head -n1)" >&2
    fi
}

import_one_dry() {
    local file="$1" slug="$2" title="$3" release="$4" type="$5" landed="$6"
    local n node prev="" block state title_n
    printf 'PLAN %s\n' "$slug"
    printf '  title:   %s\n' "$title"
    printf '  release: %s\n' "$release"
    printf '  type:    %s\n' "$type"
    [[ -n "$landed" ]] && printf '  landed:  %s\n' "$landed"
    while IFS= read -r n; do
        [[ -n "$n" ]] || continue
        node="$(phase_node_slug "$n")"
        block="$(phase_block "$file" "$n")"
        state="$(checklist_state "$block")"
        title_n="$(phase_title "$file" "$n")"
        printf '  phase %s → node=%s deps=%s state=%s (%s)\n' \
            "$n" "$node" "${prev:-—}" "$state" "$title_n"
        prev="$node"
    done < <(phase_numbers "$file")
}

import_one_write() {
    local file="$1" slug="$2" title="$3" release="$4" type="$5" landed="$6"
    local phases_tmp body_tmp n node prev="" block state block_file preamble id
    phases_tmp="${TMPDIR:-/tmp}/issue-create-phases-$$"
    body_tmp="${TMPDIR:-/tmp}/issue-create-body-$$"
    # shellcheck disable=SC2064
    trap "rm -f '$phases_tmp' '$body_tmp' '$phases_tmp'.block.*" EXIT
    : >"$phases_tmp"
    while IFS= read -r n; do
        [[ -n "$n" ]] || continue
        node="$(phase_node_slug "$n")"
        block="$(phase_block "$file" "$n")"
        state="$(checklist_state "$block")"
        block_file="${phases_tmp}.block.${n}"
        printf '%s' "$block" >"$block_file"
        printf '%s %s %s %s\n' "$node" "$state" "${prev:--}" "$block_file" >>"$phases_tmp"
        prev="$node"
    done < <(phase_numbers "$file")
    preamble="$(plan_preamble "$file")"
    if [[ -z "${preamble//[[:space:]]/}" ]]; then
        preamble="Imported from $file"
    fi
    printf '%s' "$preamble" >"$body_tmp"
    [[ -f "$ISSUE_CREATE" ]] || die "import: issue-create.sh not found at '$ISSUE_CREATE'"
    id="$(/opt/homebrew/bin/bash "$ISSUE_CREATE" --kind plan \
        --slug "$slug" \
        --plan-title "$title" \
        --phases-file "$phases_tmp" \
        --release "$release" \
        --type "$type" \
        --body-file "$body_tmp")"
    [[ -n "$id" ]] || die "import: could not create/find plan-bug for '$slug'"
    rm -f "$phases_tmp" "$body_tmp" "$phases_tmp".block.*
    trap - EXIT
    if [[ -n "$landed" ]]; then
        local landed_label
        landed_label="$(/opt/homebrew/bin/bash "$LABELS" emit landed "$landed")"
        with_store_lock git bug bug label new "$id" "$landed_label" >/dev/null 2>&1 || true
    fi
    echo "[plan-import] Imported $slug" >&2
    printf '%s\n' "$id"
}

import_one() {
    local file="$1" dry="$2"
    [[ -f "$file" ]] || die "import: no such plan file '$file'"
    local base slug title release type landed
    base="$(basename "$file" .md)"
    slug="$base"
    /opt/homebrew/bin/bash "$LABELS" emit slug "$slug" >/dev/null 2>&1 || {
        echo "SKIP $file (not a date-slug plan file)" >&2
        return 0
    }
    title="$(plan_title "$file")"
    [[ -n "$title" ]] || die "import: '$file' has no H1 title"
    release="$(plan_release "$file")"
    [[ -n "$release" ]] || release="patch"
    type="$(plan_type "$file")"
    landed="$(plan_landed "$file")"
    import_one_warns "$file"
    if [[ "$dry" == true ]]; then
        import_one_dry "$file" "$slug" "$title" "$release" "$type" "$landed"
        return 0
    fi
    import_one_write "$file" "$slug" "$title" "$release" "$type" "$landed"
}

cmd_import() {
    local dry=false file=""
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --dry-run) dry=true && shift ;;
            --file) file="${2:-}" && shift 2 ;;
            *) die "import: unknown argument '$1'" ;;
        esac
    done
    if [[ -n "$file" ]]; then
        import_one "$file" "$dry"
        return 0
    fi
    local repo count=0 f
    repo="$(git rev-parse --show-toplevel)"
    while IFS= read -r f; do
        [[ -n "$f" ]] || continue
        import_one "$f" "$dry" || die "import: failed on '$f'"
        count=$((count + 1))
    done < <(find "$repo/plans" -maxdepth 1 -name '*.md' ! -name 'INDEX.md' -print | LC_ALL=C sort)
    printf '# imported %d plan file(s)%s\n' "$count" \
        "$([[ "$dry" == true ]] && printf ' (dry-run)' || true)"
}
