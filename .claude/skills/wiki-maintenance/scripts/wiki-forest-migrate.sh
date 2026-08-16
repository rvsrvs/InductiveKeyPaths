#!/usr/bin/env bash
# when: you are migrating IKP wiki nested pages into federation staging trees per the page map
# usage: wiki-forest-migrate.sh [--verify-only] [--no-prune]
# approved: yes
#
# Reads docs/specs/wiki-federation-page-map.md, copies each nested page into
# .claude/wiki-forest/staging/<Destination>/ with E2 provenance, writes a rehearsal
# log, then optionally prunes migrated paths from $WIKI_ROOT (move, not delete of
# content — copies already exist in staging).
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
MAP="${MAIN_ROOT}/docs/specs/wiki-federation-page-map.md"
WIKI="$WIKI_ROOT"
STAGING="${MAIN_ROOT}/.claude/wiki-forest/staging"
LOG_DIR="${MAIN_ROOT}/.claude/wiki-forest/rehearsal"
LOG="${LOG_DIR}/phase3-migrate.log"
VERIFY_ONLY=0
NO_PRUNE=0

while [[ $# -gt 0 ]]; do
    case "$1" in
        --verify-only | --verify)
            VERIFY_ONLY=1
            shift
            ;;
        --no-prune)
            NO_PRUNE=1
            shift
            ;;
        -h | --help)
            echo "usage: wiki-forest-migrate.sh [--verify-only] [--no-prune]"
            exit 0
            ;;
        *)
            echo "Error: unknown argument '$1'" >&2
            exit 2
            ;;
    esac
done

[[ -f "$MAP" ]] || {
    echo "Error: missing page map: $MAP" >&2
    exit 1
}
[[ -d "$WIKI" ]] || {
    echo "Error: missing wiki vault: $WIKI" >&2
    exit 1
}

WIKI_SHA="$(git -C "$WIKI" rev-parse HEAD 2>/dev/null || echo unknown)"
TODAY="$(date +%Y-%m-%d)"

# Collect map rows: path|dest
mapfile -t ROWS < <(
    rg '^\| `[^`]+` \|' "$MAP" |
        sed -E 's/^\| `([^`]+)` \| [^|]+ \| \*\*([^*]+)\*\*.*/\1|\2/' |
        rg '\.md\|'
)

[[ ${#ROWS[@]} -gt 0 ]] || {
    echo "Error: no map rows parsed from $MAP" >&2
    exit 1
}

stamp_provenance() {
    local file="$1" rel="$2"
    local line="migrated-from: \"InductiveKeyPaths.wiki : ${rel} @ ${WIKI_SHA}\""
    local on="migrated-on: ${TODAY}"
    if head -1 "$file" | rg -q '^---[[:space:]]*$'; then
        # Insert after opening --- if not already present
        if rg -q '^migrated-from:' "$file"; then
            return 0
        fi
        local tmp
        tmp="$(mktemp)"
        {
            local i=0
            while IFS= read -r line_in || [[ -n "$line_in" ]]; do
                printf '%s\n' "$line_in"
                if [[ $i -eq 0 && "$line_in" == ---* ]]; then
                    printf '%s\n' "$line"
                    printf '%s\n' "$on"
                fi
                i=$((i + 1))
            done <"$file"
        } >"$tmp"
        mv "$tmp" "$file"
    else
        local tmp
        tmp="$(mktemp)"
        {
            echo "---"
            echo "$line"
            echo "$on"
            echo "---"
            echo
            cat "$file"
        } >"$tmp"
        mv "$tmp" "$file"
    fi
}

verify() {
    local fail=0
    local row path dest staging_file
    declare -A seen_paths=()
    for row in "${ROWS[@]}"; do
        path="${row%%|*}"
        dest="${row#*|}"
        staging_file="${STAGING}/${dest}/${path}"
        if [[ -n ${seen_paths[$path]+x} ]]; then
            echo "FAIL: duplicate map path $path" >&2
            fail=1
            continue
        fi
        seen_paths[$path]=1
        if [[ ! -f "$staging_file" ]]; then
            echo "FAIL: missing staging copy $staging_file" >&2
            fail=1
            continue
        fi
        if ! rg -q '^migrated-from:' "$staging_file" || ! rg -q '^migrated-on:' "$staging_file"; then
            echo "FAIL: provenance missing on $staging_file" >&2
            fail=1
        fi
        # Exactly one destination tree contains this path
        local hits=0
        local d
        for d in Brain TypeTheory Tooling IKP; do
            if [[ -f "${STAGING}/${d}/${path}" ]]; then
                hits=$((hits + 1))
            fi
        done
        if [[ $hits -ne 1 ]]; then
            echo "FAIL: path $path appears in $hits staging trees (want 1)" >&2
            fail=1
        fi
    done
    if [[ $fail -ne 0 ]]; then
        echo "wiki-forest-migrate --verify FAILED" >&2
        exit 1
    fi
    echo "OK: wiki-forest-migrate --verify (${#ROWS[@]} rows)"
}

if [[ $VERIFY_ONLY -eq 1 ]]; then
    verify
    exit 0
fi

/opt/homebrew/bin/bash "${MAIN_ROOT}/.claude/skills/wiki-maintenance/scripts/wiki-forest-preflight.sh"

# Reset staging destinations (keep structure clean)
[[ -n "$STAGING" ]] || { echo "Error: STAGING not set" >&2; exit 1; }
rm -rf "${STAGING}/Brain" "${STAGING}/TypeTheory" "${STAGING}/Tooling" "${STAGING}/IKP"
mkdir -p "${STAGING}/Brain" "${STAGING}/TypeTheory" "${STAGING}/Tooling" "${STAGING}/IKP" "$LOG_DIR"
: >"$LOG"

copied=0
for row in "${ROWS[@]}"; do
    path="${row%%|*}"
    dest="${row#*|}"
    src="${WIKI}/${path}"
    if [[ ! -f "$src" ]]; then
        echo "Error: map path missing in vault: $src" >&2
        exit 1
    fi
    dest_file="${STAGING}/${dest}/${path}"
    mkdir -p "$(dirname "$dest_file")"
    cp "$src" "$dest_file"
    stamp_provenance "$dest_file" "$path"
    printf '%s\t%s\t%s\n' "$path" "$dest" "$dest_file" >>"$LOG"
    copied=$((copied + 1))
done

# Forest map page on Brain staging
mkdir -p "${STAGING}/Brain"
cat >"${STAGING}/Brain/Forest-Map.md" <<EOF
---
type: knowledge
migrated-on: ${TODAY}
---

# Forest map

Hub index for the wiki federation (Brain / TypeTheory / Tooling / IKP).

See package \`docs/specs/wiki-federation-page-map.md\` for the full per-page routing table.
EOF

verify

if [[ $NO_PRUNE -eq 0 ]]; then
    pruned=0
    for row in "${ROWS[@]}"; do
        path="${row%%|*}"
        dest="${row#*|}"
        # Keep IKP-destined pages in the live vault; remove only pages that leave IKP
        if [[ "$dest" == "IKP" ]]; then
            continue
        fi
        target="${WIKI}/${path}"
        if [[ -f "$target" ]]; then
            rm -f "$target"
            pruned=$((pruned + 1))
        fi
    done
    # Clean empty dirs under namespaces (best-effort)
    find "$WIKI"/{Content,Learning,Optics,People,Reference,Tooling,TypeTheory} -type d -empty -delete 2>/dev/null || true
    echo "Pruned $pruned paths from \$WIKI_ROOT (IKP-destined pages retained)"
fi

echo "Migrated $copied pages → ${STAGING}/{Brain,TypeTheory,Tooling,IKP}/"
echo "Rehearsal log: $LOG"
