#!/opt/homebrew/bin/bash
# when: check-doc-links needs shared extract/resolve helpers without growing the driver
# usage: source .claude/scripts/lib/check-doc-links-collect.sh
# approved: yes

[[ -n "${_CHECK_DOC_LINKS_COLLECT_SOURCED:-}" ]] && return 0
_CHECK_DOC_LINKS_COLLECT_SOURCED=1
# Isolation: refuse live-tree resolution under BATS without PROJECT_ROOT.
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/test-isolation.sh"
require_test_isolation "check-doc-links-collect.sh" || {
    unset _CHECK_DOC_LINKS_COLLECT_SOURCED
    return 1
}

strip_fences() {
    awk '
        /^[[:space:]]*```/ { infence = !infence; next }
        infence { next }
        { print }
    ' "$1"
}

strip_code() {
    # shellcheck disable=SC2016
    strip_fences "$1" | sed -E 's/`[^`]*`//g'
}

heading_to_slug() {
    local h="$1"
    h="$(sed -E 's/^#+[[:space:]]*//' <<<"$h")"
    h="$(sed -E 's/[*_`]+//g' <<<"$h")"
    h="$(tr '[:upper:]' '[:lower:]' <<<"$h")"
    h="$(sed -E 's/&//g; s/[^a-z0-9[:space:]-]//g' <<<"$h")"
    h="$(sed -E 's/[[:space:]_]+/-/g' <<<"$h")"
    h="$(sed -E 's/---+/-/g; s/^-//; s/-$//' <<<"$h")"
    printf '%s' "$h"
}

heading_slugs() {
    local file="$1"
    local line slug
    while IFS= read -r line; do
        [[ "$line" =~ ^#+[[:space:]] ]] || continue
        slug="$(heading_to_slug "$line")"
        [ -n "$slug" ] && printf '%s\n' "$slug"
    done <"$file"
}

extract_targets() {
    local file="$1"
    local stripped
    stripped="$(strip_code "$file")"
    {
        grep -oE '\]\([^)]+\.md(#[^)]*)?\)' <<<"$stripped" |
            sed -E 's/^\]\(//; s/\)$//'
        grep -oE '^\[[^]]+\]:[[:space:]]*[^[:space:]]+\.md(#[^[:space:]]*)?' <<<"$stripped" |
            sed -E 's/^\[[^]]+\]:[[:space:]]*//'
    } || true
}

extract_bare_md_mentions() {
    local file="$1"
    local stripped
    stripped="$(strip_fences "$file")"
    # shellcheck disable=SC2016
    grep -oE '`[^`]*\.md`' <<<"$stripped" |
        sed -E 's/^`//; s/`$//' |
        grep -E '^[A-Za-z0-9_./-]+/[A-Za-z0-9_./-]+\.md$' || true
}

resolve_md_file() {
    local dir="$1" root="$2" path="$3"
    if [ -f "$dir/$path" ]; then
        printf '%s' "$dir/$path"
        return 0
    fi
    if [ -f "$root/$path" ]; then
        printf '%s' "$root/$path"
        return 0
    fi
    local walk="$dir"
    while [[ "$walk" == "$root"* ]] && [[ -n "$walk" ]]; do
        if [ -f "$walk/$path" ]; then
            printf '%s' "$walk/$path"
            return 0
        fi
        [[ "$walk" == "$root" ]] && break
        walk="$(dirname "$walk")"
    done
    local hit
    hit="$(grep -F "/$path" <<<"${MD_INDEX:-}" | head -n 1 || true)"
    if [ -n "$hit" ] && [ -f "$hit" ]; then
        printf '%s' "$hit"
        return 0
    fi
    return 1
}
