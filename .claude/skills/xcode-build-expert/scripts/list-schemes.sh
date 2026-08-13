#!/opt/homebrew/bin/bash
# when: you need scheme names from xcodebuild -list without inventing a default
# usage: list-schemes.sh   (override binary with XCODEBUILD=)
# approved: yes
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
