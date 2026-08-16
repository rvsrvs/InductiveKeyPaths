#!/usr/bin/env bash
# Emit project capability flags for coding-standards Step 1 (KEY=VALUE lines).
# when: coding-standards needs Embedded / macro presence before routing to refs
# usage: detect-project-capabilities.sh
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

REPO=$(git rev-parse --show-toplevel)
PKG="$REPO/Package.swift"
README="$REPO/README.md"

embedded=false
macros=false

if [[ -f "$PKG" ]]; then
    if grep -qE 'Embedded|embeddedSwift|-enable-experimental-feature Embedded' "$PKG"; then
        embedded=true
    fi
    if grep -qE '\.macro\(' "$PKG"; then
        macros=true
    fi
fi

if [[ -f "$README" ]]; then
    head_txt=$(head -100 "$README" || true)
    if printf '%s\n' "$head_txt" | grep -qiE 'Embedded Swift|embeddedSwift'; then
        embedded=true
    fi
    if printf '%s\n' "$head_txt" | grep -qiE 'macro target|Swift macros|\.macro\('; then
        macros=true
    fi
fi

echo "EMBEDDED=$embedded"
echo "MACROS=$macros"
