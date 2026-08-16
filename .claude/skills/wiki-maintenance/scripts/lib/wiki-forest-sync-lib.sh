#!/usr/bin/env bash
# wiki-forest-sync-lib.sh — sourceable helpers for wiki-forest-sync.sh.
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
[[ -n "${_WIKI_FOREST_SYNC_LIB_SOURCED:-}" ]] && return 0
_WIKI_FOREST_SYNC_LIB_SOURCED=1
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/../../../../scripts/lib/test-isolation.sh"
require_test_isolation "wiki-forest-sync-lib.sh" || {
    unset _WIKI_FOREST_SYNC_LIB_SOURCED
    return 1
}

refresh_cache() {
    mkdir -p "$(dirname "$CACHE")"
    if [[ -f "$CANONICAL" ]]; then
        cp "$CANONICAL" "$CACHE"
        echo "OK: local registry cache ← canonical ($CACHE)"
        return 0
    fi
    if command -v gh >/dev/null 2>&1; then
        if gh api "repos/${OWNER}/Brain/contents/wiki-forest.json" --jq .content 2>/dev/null |
            base64 -d >"$CACHE" 2>/dev/null && [[ -s "$CACHE" ]]; then
            echo "OK: local registry cache ← gh api ${OWNER}/Brain"
            return 0
        fi
    fi
    echo "Error: no canonical registry at $CANONICAL and fetch from ${OWNER}/Brain failed" >&2
    exit 1
}

# clone_prefix_wiki <prefix> <tmp> — print clone dir or return 1.
clone_prefix_wiki() {
    local prefix="$1" tmp="$2"
    local wiki_url clone
    clone="${tmp}/${prefix}.wiki"
    wiki_url="git@github.com:${OWNER}/${prefix}.wiki.git"
    if git clone --depth 1 "$wiki_url" "$clone" >/dev/null 2>&1; then
        printf '%s' "$clone"
        return 0
    fi
    wiki_url="https://github.com/${OWNER}/${prefix}.wiki.git"
    if git clone --depth 1 "$wiki_url" "$clone" >/dev/null 2>&1; then
        printf '%s' "$clone"
        return 0
    fi
    echo "WARN: could not clone ${prefix}.wiki.git — skip stubs for $prefix" >&2
    return 1
}

write_prefix_stubs() {
    local prefix="$1" clone="$2"
    local stub_root page rel slug url dest
    stub_root="${WIKI:?}/${prefix:?}"
    rm -rf "${stub_root}"
    mkdir -p "${stub_root}"
    while IFS= read -r -d '' page; do
        rel="${page#"${clone}"/}"
        rel="${rel#./}"
        [[ "$rel" == *.md ]] || continue
        slug="$(wiki_slug_for "$rel")"
        url="https://github.com/${OWNER}/${prefix}/wiki/${slug}"
        dest="${WIKI}/${prefix}/${rel}"
        mkdir -p "$(dirname "$dest")"
        {
            echo "---"
            echo "type: forest-stub"
            echo "forest-wiki: ${prefix}"
            echo "---"
            echo
            echo "# ${rel%.md}"
            echo
            echo "Cross-wiki stub — live page: [${slug}](${url})"
        } >"$dest"
    done < <(find "$clone" -name '*.md' -type f ! -path '*/.git/*' -print0)
    echo "OK: stubs for ${prefix} under ${WIKI}/${prefix}/"
}

generate_stubs() {
    [[ -d "$WIKI" ]] || {
        echo "Error: missing wiki vault $WIKI" >&2
        exit 1
    }
    [[ -f "$CACHE" ]] || refresh_cache

    local tmp prefix clone
    tmp="$(mktemp -d)"
    trap 'rm -rf "$tmp"' RETURN

    for prefix in "${PREFIXES[@]}"; do
        clone="$(clone_prefix_wiki "$prefix" "$tmp")" || continue
        write_prefix_stubs "$prefix" "$clone"
    done
}
