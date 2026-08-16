#!/usr/bin/env bash
# when: rewrite Obsidian/GitHub dual-target wikilinks in Home.md and log.md, or add frontmatter aliases
# usage: dual-target-wikilinks.sh {ensure-aliases|to-github|to-obsidian|label-home} [vault_root]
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

NAMESPACES=(Optics TypeTheory Content People Learning Reference Tooling Development)

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source-path=SCRIPTDIR source=lib/dual-target-wikilinks-lib.sh
# shellcheck disable=SC1091
source "$SCRIPT_DIR/lib/dual-target-wikilinks-lib.sh"

if [[ -z "${1:-}" ]]; then
    printf 'usage: dual-target-wikilinks.sh {ensure-aliases|to-github|to-obsidian|label-home} [vault_root]\n' >&2
    exit 1
fi
MODE="$1"
VAULT="${2:-.}"
VAULT="$(cd "$VAULT" && pwd)"

# add_alias_to_file / process_file live in lib/dual-target-wikilinks-lib.sh

cmd_ensure_aliases() {
    local updated=0

    while IFS= read -r -d '' fpath; do
        local rel="${fpath#"$VAULT/"}"
        # Skip root-level files (no slash in relative path)
        [[ "$rel" == */* ]] || continue

        # Skip dotfile/script directories
        local skip=0
        local prefix
        for prefix in ".git/" ".obsidian/" ".claude/" ".grok/" "scripts/"; do
            if [[ "$rel" == "$prefix"* ]]; then
                skip=1
                break
            fi
        done
        [[ $skip -eq 1 ]] && continue

        local slug="${rel%.md}"
        slug="${slug//\//-}"

        if add_alias_to_file "$fpath" "$slug"; then
            updated=$(( updated + 1 ))
            printf 'aliases: updated %s\n' "$rel"
        fi
    done < <(find "$VAULT" \
        -path "$VAULT/.git"      -prune -o \
        -path "$VAULT/.obsidian" -prune -o \
        -path "$VAULT/.claude"   -prune -o \
        -path "$VAULT/.grok"     -prune -o \
        -path "$VAULT/scripts"   -prune -o \
        -name '*.md' -type f -print0 2>/dev/null | sort -z)

    printf 'aliases updated on %d nested pages\n' "$updated"
}

case "$MODE" in
    ensure-aliases)
        cmd_ensure_aliases
        ;;
    to-github)
        process_file "$VAULT/Home.md" "github"
        process_file "$VAULT/log.md"  "github"
        ;;
    to-obsidian)
        process_file "$VAULT/Home.md" "obsidian"
        process_file "$VAULT/log.md"  "obsidian"
        ;;
    label-home)
        process_file "$VAULT/Home.md" "obsidian"
        process_file "$VAULT/log.md"  "obsidian"
        ;;
    *)
        printf 'Error: unknown mode "%s"\n' "$MODE" >&2
        printf 'Usage: dual-target-wikilinks.sh {ensure-aliases|to-github|to-obsidian|label-home} [vault_root]\n' >&2
        exit 2
        ;;
esac
