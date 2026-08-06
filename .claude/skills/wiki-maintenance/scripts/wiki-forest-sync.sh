#!/opt/homebrew/bin/bash
# when: you need to refresh the local wiki-forest registry cache and/or regenerate
#   reserved-prefix stub trees under $WIKI_ROOT/<Prefix>/ for Obsidian authoring
# usage: wiki-forest-sync.sh [--cache-only] [--stubs-only] [--owner OWNER]
# approved: yes
set -euo pipefail

REPO=$(git rev-parse --show-toplevel) # worktree root (for .claude/ skill-local paths)
# shellcheck source=lib/wiki-root.sh
source "$REPO/.claude/scripts/lib/wiki-root.sh"
# $WIKI_ROOT  — wt/wiki worktree path, correct from any context
# $MAIN_ROOT  — main repo root
OWNER="${WIKI_FOREST_OWNER:-rvsrvs}"
CANONICAL="${MAIN_ROOT}/.claude/wiki-forest/canonical/wiki-forest.json"
CACHE="${MAIN_ROOT}/.claude/wiki-forest/wiki-forest.json"
WIKI="$WIKI_ROOT"
CACHE_ONLY=0
STUBS_ONLY=0
# Foreign prefixes that get stubs in the IKP vault (not IKP itself)
PREFIXES=(TypeTheory Tooling Brain)

while [[ $# -gt 0 ]]; do
    case "$1" in
        --cache-only)
            CACHE_ONLY=1
            shift
            ;;
        --stubs-only)
            STUBS_ONLY=1
            shift
            ;;
        --owner)
            OWNER="${2:?}"
            shift 2
            ;;
        -h | --help)
            echo "usage: wiki-forest-sync.sh [--cache-only] [--stubs-only] [--owner OWNER]"
            exit 0
            ;;
        *)
            echo "Error: unknown argument '$1'" >&2
            exit 2
            ;;
    esac
done

# shellcheck source=lib/wiki-slug.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/lib/wiki-slug.sh"

refresh_cache() {
    mkdir -p "$(dirname "$CACHE")"
    if [[ -f "$CANONICAL" ]]; then
        cp "$CANONICAL" "$CACHE"
        echo "OK: local registry cache ← canonical ($CACHE)"
        return 0
    fi
    # Try fetch raw from Brain code repo (best-effort)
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

generate_stubs() {
    [[ -d "$WIKI" ]] || {
        echo "Error: missing wiki vault $WIKI" >&2
        exit 1
    }
    [[ -f "$CACHE" ]] || refresh_cache

    local tmp prefix wiki_url clone page rel slug url
    tmp="$(mktemp -d)"
    trap 'rm -rf "$tmp"' RETURN

    for prefix in "${PREFIXES[@]}"; do
        wiki_url="git@github.com:${OWNER}/${prefix}.wiki.git"
        clone="${tmp}/${prefix}.wiki"
        if ! git clone --depth 1 "$wiki_url" "$clone" >/dev/null 2>&1; then
            wiki_url="https://github.com/${OWNER}/${prefix}.wiki.git"
            git clone --depth 1 "$wiki_url" "$clone" >/dev/null 2>&1 || {
                echo "WARN: could not clone ${prefix}.wiki.git — skip stubs for $prefix" >&2
                continue
            }
        fi
        # Remove prior stubs for this prefix (regenerable)
        local stub_root="${WIKI:?}/${prefix:?}"
        rm -rf "${stub_root}"
        mkdir -p "${stub_root}"
        while IFS= read -r -d '' page; do
            rel="${page#"${clone}"/}"
            rel="${rel#./}"
            [[ "$rel" == *.md ]] || continue
            # Skip root-only Home if desired — still stub it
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

        # skip-worktree hide if helper present and files tracked — stubs are usually untracked
        # Prefer gitignore pattern under wiki is already whole /wiki/ at package root
        echo "OK: stubs for ${prefix} under ${WIKI}/${prefix}/"
    done
}

if [[ $STUBS_ONLY -eq 0 ]]; then
    refresh_cache
fi
if [[ $CACHE_ONLY -eq 0 ]]; then
    generate_stubs
fi

echo "OK wiki-forest-sync complete"
