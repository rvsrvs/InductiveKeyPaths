#!/opt/homebrew/bin/bash
# when: you need to verify the wiki federation Phase 1 page map against the nested vault sources
# usage: verify-wiki-federation-page-map.sh [--map PATH] [--wiki PATH]
# approved: yes
set -euo pipefail
REPO=$(git rev-parse --show-toplevel) # worktree root (for .claude/ skill-local paths)
# shellcheck source=lib/wiki-root.sh
source "$REPO/.claude/scripts/lib/wiki-root.sh"
# $WIKI_ROOT  — wt/wiki worktree path, correct from any context
# $MAIN_ROOT  — main repo root
MAP="${MAIN_ROOT}/docs/specs/wiki-federation-page-map.md"
WIKI="$WIKI_ROOT"
while [[ $# -gt 0 ]]; do
    case "$1" in
        --map)
            MAP="${2:?}"
            shift 2
            ;;
        --wiki)
            WIKI="${2:?}"
            shift 2
            ;;
        *)
            echo "unknown arg: $1" >&2
            exit 2
            ;;
    esac
done
[[ -f "$MAP" ]] || {
    echo "missing map: $MAP" >&2
    exit 1
}
[[ -d "$WIKI" ]] || {
    echo "missing wiki vault: $WIKI (clone InductiveKeyPaths.wiki.git)" >&2
    exit 1
}

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

_dirs=()
for _d in Content Learning Optics People Reference Tooling TypeTheory; do
    [[ -d "$WIKI/$_d" ]] && _dirs+=("$WIKI/$_d")
done
find "${_dirs[@]}" -name '*.md' |
    sed "s|^${WIKI}/||" | sort >"$tmp/vault.txt"
unset _dirs _d
rg '^\| `[^`]+` \|' "$MAP" | sed -E 's/^\| `([^`]+)`.*/\1/' | rg '\.md$' | sort -u >"$tmp/map.txt"

if ! diff -u "$tmp/vault.txt" "$tmp/map.txt"; then
    echo "FAIL: page map does not match nested vault pages 1:1" >&2
    exit 1
fi

# every map row has exactly one destination marker
if rg '^\| `[^`]+` \|' "$MAP" | rg -v '\*\*(TypeTheory|Tooling|Brain|IKP)\*\*' | rg '\.md'; then
    echo "FAIL: map row missing destination" >&2
    exit 1
fi

echo "OK: $(wc -l <"$tmp/vault.txt" | tr -d ' ') nested pages ↔ map rows"
