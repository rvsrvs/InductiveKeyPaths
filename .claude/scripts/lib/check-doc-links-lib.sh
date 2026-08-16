#!/usr/bin/env bash
# check-doc-links-lib.sh — sourceable per-file check helpers.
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
[[ -n "${_CHECK_DOC_LINKS_LIB_SOURCED:-}" ]] && return 0
_CHECK_DOC_LINKS_LIB_SOURCED=1
# Isolation: refuse live-tree resolution under BATS without PROJECT_ROOT.
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/test-isolation.sh"
require_test_isolation "check-doc-links-lib.sh" || {
    unset _CHECK_DOC_LINKS_LIB_SOURCED
    return 1
}

check_formal_links() {
    local file="$1" abs="$2" dir="$3" root="$4" target path frag resolved slugs
    while IFS= read -r target; do
        [ -n "$target" ] || continue
        case "$target" in
            http://* | https://* | mailto:*) continue ;;
            /*) continue ;;
        esac
        path="${target%%#*}"
        frag=""
        if [[ "$target" == *"#"* ]]; then
            frag="${target#*#}"
        fi
        [ -n "$path" ] || continue

        if ! resolved="$(resolve_md_file "$dir" "$root" "$path")"; then
            echo "DANGLING: $file -> $target"
            failures=$((failures + 1))
            continue
        fi

        if [ -n "$frag" ]; then
            slugs="$(heading_slugs "$resolved")"
            if ! grep -Fxq -- "$frag" <<<"$slugs"; then
                echo "BAD-FRAGMENT: $file -> $target (no heading id '$frag' in $path)"
                failures=$((failures + 1))
            fi
        fi
    done < <(extract_targets "$abs")
}

check_bare_mentions() {
    local file="$1" abs="$2" dir="$3" root="$4" mention
    [[ "${CHECK_DOC_BARE:-0}" == "1" ]] || return 0
    while IFS= read -r mention; do
        [ -n "$mention" ] || continue
        case "$mention" in
            http://* | https://* | /*) continue ;;
            path/to/*) continue ;;
        esac
        if ! resolve_md_file "$dir" "$root" "$mention" >/dev/null; then
            echo "BARE-MISSING: $file -> \`$mention\`"
            failures=$((failures + 1))
        fi
    done < <(extract_bare_md_mentions "$abs")
}

check_one_doc() {
    local root="$1" file="$2" abs dir
    if [ ! -f "$root/$file" ] && [ ! -f "$file" ]; then
        echo "warning: not a file, skipping: $file" >&2
        return 0
    fi
    abs="$root/$file"
    [ -f "$abs" ] || abs="$file"
    dir="$(dirname "$abs")"
    check_formal_links "$file" "$abs" "$dir" "$root"
    check_bare_mentions "$file" "$abs" "$dir" "$root"
}
