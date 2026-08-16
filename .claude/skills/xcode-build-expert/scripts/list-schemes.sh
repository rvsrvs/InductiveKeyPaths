#!/usr/bin/env bash
# when: you need scheme names from xcodebuild -list without inventing a default
# usage: list-schemes.sh   (override binary with XCODEBUILD=)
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

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# Isolation + resolver (project bin / TOOL_PATH / PATH).
# shellcheck source=/dev/null
source "$(cd "$DIR/../../../scripts/lib" && pwd)/tool-resolver.sh"

xb="${XCODEBUILD:-}"
if [[ -z "$xb" ]]; then
    xb="$(resolve_tool xcodebuild || true)"
fi
if [[ -z "$xb" ]]; then
    echo "ERROR: xcodebuild not found" >&2
    exit 1
fi

out="$("$xb" -list 2>/dev/null || true)"
in_schemes=0
count=0
while IFS= read -r line; do
    if [[ "$line" =~ Schemes: ]]; then
        in_schemes=1
        continue
    fi
    if [[ "$in_schemes" -eq 1 ]]; then
        if [[ "$line" =~ ^[[:space:]]*$ ]]; then
            break
        fi
        if [[ "$line" =~ ^[[:space:]]+[A-Za-z0-9_.-]+[[:space:]]*$ ]]; then
            # trim
            name="${line#"${line%%[![:space:]]*}"}"
            name="${name%"${name##*[![:space:]]}"}"
            printf '%s\n' "$name"
            count=$((count + 1))
        elif [[ "$line" =~ : ]]; then
            break
        fi
    fi
done <<<"$out"

[[ "$count" -gt 0 ]] || exit 1
exit 0
