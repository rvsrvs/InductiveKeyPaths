#!/usr/bin/env bash
# dual-target-wikilinks-lib.sh — sourceable alias/rewrite helpers.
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
[[ -n "${_DUAL_TARGET_WIKILINKS_LIB_SOURCED:-}" ]] && return 0
_DUAL_TARGET_WIKILINKS_LIB_SOURCED=1
# Isolation: refuse live-tree resolution under BATS without PROJECT_ROOT.
_iso_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../../../scripts/lib" 2>/dev/null && pwd)" || _iso_dir=""
if [[ -n "$_iso_dir" && -f "$_iso_dir/test-isolation.sh" ]]; then
    # shellcheck source=/dev/null
    source "$_iso_dir/test-isolation.sh"
else
    require_test_isolation() {
        local lib_name="${1:-unknown library}"
        if [[ -n "${BATS_TEST_FILENAME:-}" && -z "${PROJECT_ROOT:-}" ]]; then
            echo "ERROR: PROJECT_ROOT must be set before sourcing ${lib_name} in tests" >&2
            return 1
        fi
        return 0
    }
fi
unset _iso_dir
require_test_isolation "dual-target-wikilinks-lib.sh" || {
    unset _DUAL_TARGET_WIKILINKS_LIB_SOURCED
    return 1
}

_alias_append_to_line() {
    local line="$1" slug="$2" rest trimmed_rest
    rest="${line#aliases:}"
    rest="${rest#"${rest%%[![:space:]]*}"}"
    if [[ "$rest" == \[*\] ]]; then
        rest="${rest#[}"
        rest="${rest%]}"
    fi
    trimmed_rest="${rest#"${rest%%[![:space:]]*}"}"
    trimmed_rest="${trimmed_rest%"${trimmed_rest##*[![:space:]]}"}"
    if [[ -z "$trimmed_rest" ]]; then
        printf 'aliases: [%s]' "$slug"
    else
        printf 'aliases: [%s, %s]' "$rest" "$slug"
    fi
}

add_alias_to_file() {
    local fpath="$1" slug="$2" first_line n i line
    local -a lines=() output=()
    local in_fm=0 fm_done=0 found_aliases=0 tmp

    IFS= read -r first_line <"$fpath" 2>/dev/null || return 1
    [[ "$first_line" == "---" ]] || return 1
    grep -qF "$slug" "$fpath" 2>/dev/null && return 1

    while IFS= read -r line || [[ -n "$line" ]]; do
        lines+=("$line")
    done <"$fpath"

    n=${#lines[@]}
    for ((i = 0; i < n; i++)); do
        line="${lines[$i]}"
        if [[ $i -eq 0 && "$line" == "---" ]]; then
            in_fm=1
            output+=("$line")
            continue
        fi
        if [[ $in_fm -eq 1 && $fm_done -eq 0 && "$line" == "---" ]]; then
            [[ $found_aliases -eq 0 ]] && output+=("aliases: [$slug]")
            fm_done=1
            in_fm=0
            output+=("$line")
            continue
        fi
        if [[ $in_fm -eq 1 && $fm_done -eq 0 && "$line" == aliases:* && $found_aliases -eq 0 ]]; then
            if [[ "$line" == *"$slug"* ]]; then
                output+=("$line")
            else
                output+=("$(_alias_append_to_line "$line" "$slug")")
            fi
            found_aliases=1
            continue
        fi
        output+=("$line")
    done

    tmp=$(mktemp)
    printf '%s\n' "${output[@]}" >"$tmp"
    mv "$tmp" "$fpath"
    return 0
}

_rewrite_line() {
    local new_line="$1" mode="$2" in_table="$3" ns
    for ns in "${NAMESPACES[@]}"; do
        if [[ "$mode" == "github" ]]; then
            if [[ $in_table -eq 1 ]]; then
                new_line=$(printf '%s' "$new_line" | sed -E "s/\[\[${ns}\/([^]|#]+)[|]([^]]+)\]\]/[\2](${ns}-\1)/g")
                new_line=$(printf '%s' "$new_line" | sed -E "s/\[\[${ns}\/([^]|#]+)\]\]/[${ns}-\1](${ns}-\1)/g")
            else
                new_line=$(printf '%s' "$new_line" | sed -E "s/\[\[${ns}\/([^]|#]+)[|]([^]]+)\]\]/[[${ns}-\1|\2]]/g")
                new_line=$(printf '%s' "$new_line" | sed -E "s/\[\[${ns}\/([^]|#]+)\]\]/[[${ns}-\1]]/g")
            fi
        elif [[ $in_table -eq 1 ]]; then
            new_line=$(printf '%s' "$new_line" | sed -E "s/\[\[${ns}-([^]|#]+)[|]([^]]+)\]\]/[\2](${ns}\/\1)/g")
            new_line=$(printf '%s' "$new_line" | sed -E "s/\[\[${ns}-([^]|#]+)\]\]/[${ns}-\1](${ns}\/\1)/g")
        else
            new_line=$(printf '%s' "$new_line" | sed -E "s/\[\[${ns}-([^]|#]+)[|]([^]]+)\]\]/[[${ns}\/\1|\2]]/g")
            new_line=$(printf '%s' "$new_line" | sed -E "s/\[\[${ns}-([^]|#]+)\]\]/[[${ns}\/\1]]/g")
        fi
    done
    printf '%s' "$new_line"
}

process_file() {
    local fpath="$1" mode="$2"
    [[ -f "$fpath" ]] || return 0
    local tmp changed=0 line new_line trimmed in_table
    tmp=$(mktemp)
    while IFS= read -r line || [[ -n "$line" ]]; do
        new_line="$line"
        trimmed="${new_line#"${new_line%%[![:space:]]*}"}"
        in_table=0
        [[ "$trimmed" == \|* ]] && in_table=1
        new_line="$(_rewrite_line "$new_line" "$mode" "$in_table")"
        [[ "$new_line" != "$line" ]] && changed=1
        printf '%s\n' "$new_line"
    done <"$fpath" >"$tmp"
    if [[ $changed -eq 1 ]]; then
        mv "$tmp" "$fpath"
        printf '%s: rewrote → %s\n' "$(basename "$fpath")" "$mode"
    else
        rm "$tmp"
        printf '%s: already %s\n' "$(basename "$fpath")" "$mode"
    fi
}
