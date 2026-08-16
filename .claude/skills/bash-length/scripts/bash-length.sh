#!/usr/bin/env bash
# when: you need a report of bash 300/50 hits plus a proposed driver/lib split
#   sketch and must not write any production files.
# usage: bash-length.sh
# portability: any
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
# bash-length.sh — report check-bash-length hits and propose a lib split.
# Never writes driver or lib files. Never files bugs. Never runs extract.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SKILL_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
# Shared checker lives with other repo gates; resolve from this skill's tree.
CHECKER="$(cd "${SKILL_DIR}/../../scripts" && pwd)/check-bash-length.sh"

if [[ ! -f "$CHECKER" ]]; then
    echo "bash-length: missing checker at $CHECKER" >&2
    exit 2
fi

out=""
rc=0
set +e
out="$("$CHECKER" 2>&1)"
rc=$?
set -e

if [[ -n "$out" ]]; then
    printf '%s\n' "$out"
fi

if [[ "$rc" -eq 0 ]]; then
    echo "bash-length: no file- or function-length hits"
    exit 0
fi

echo
echo "== proposed extract sketch (not written) =="

declare -A files=()
declare -A funcs=()

while IFS= read -r line; do
    if [[ "$line" =~ File\ Length\ Violation:\ \'([^\']+)\' ]]; then
        files["${BASH_REMATCH[1]}"]=1
    elif [[ "$line" =~ Function\ Length\ Violation:\ \'([^\']+)\'\ in\ \'([^\']+)\' ]]; then
        files["${BASH_REMATCH[2]}"]=1
        funcs["${BASH_REMATCH[2]}"]+="${BASH_REMATCH[1]} "
    fi
done <<<"$out"

for file in "${!files[@]}"; do
    base="$(basename "$file")"
    stem="${base%.*}"
    dir="$(dirname "$file")"
    lib="$dir/lib/${stem}-lib.sh"
    echo "driver: $file"
    echo "  lib: $lib"
    if [[ -n "${funcs[$file]:-}" ]]; then
        echo "  move functions:${funcs[$file]}"
    else
        echo "  move oversized top-level body into the lib; keep usage/header and flag parse in the driver"
    fi
done

exit 1
