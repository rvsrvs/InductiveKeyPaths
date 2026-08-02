#!/opt/homebrew/bin/bash
# Emit project capability flags for coding-standards Step 1 (KEY=VALUE lines).
# when: coding-standards needs Embedded / macro presence before routing to refs
# usage: detect-project-capabilities.sh
# approved: yes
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
