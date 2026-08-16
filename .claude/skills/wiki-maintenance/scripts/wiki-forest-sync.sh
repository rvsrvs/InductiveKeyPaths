#!/usr/bin/env bash
# when: you need to refresh the local wiki-forest registry cache and/or regenerate
#   reserved-prefix stub trees under $WIKI_ROOT/<Prefix>/ for Obsidian authoring
# usage: wiki-forest-sync.sh [--cache-only] [--stubs-only] [--owner OWNER]
# approved: yes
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
set -euo pipefail

REPO=$(git rev-parse --show-toplevel) # worktree root (for .claude/ skill-local paths)
# shellcheck source=lib/wiki-root.sh
source "$REPO/.claude/scripts/lib/wiki-root.sh"
# $WIKI_ROOT  — wt/wiki worktree path, correct from any context
# $MAIN_ROOT  — main repo root
export OWNER="${WIKI_FOREST_OWNER:-rvsrvs}"
export CANONICAL="${MAIN_ROOT}/.claude/wiki-forest/canonical/wiki-forest.json"
export CACHE="${MAIN_ROOT}/.claude/wiki-forest/wiki-forest.json"
export WIKI="$WIKI_ROOT"
CACHE_ONLY=0
STUBS_ONLY=0
# Foreign prefixes that get stubs in the IKP vault (not IKP itself)
export PREFIXES=(TypeTheory Tooling Brain)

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

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/wiki-slug.sh
source "$SCRIPT_DIR/lib/wiki-slug.sh"
# shellcheck source=lib/wiki-forest-sync-lib.sh
source "$SCRIPT_DIR/lib/wiki-forest-sync-lib.sh"

if [[ $STUBS_ONLY -eq 0 ]]; then
    refresh_cache
fi
if [[ $CACHE_ONLY -eq 0 ]]; then
    generate_stubs
fi

echo "OK wiki-forest-sync complete"
