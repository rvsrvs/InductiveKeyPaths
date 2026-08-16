#!/usr/bin/env bash
# when: you need the deterministic line-count proxy for a file's token size (I2 tiebreak);
#   used by score.sh to compare candidate SKILL.md sizes and break pass-rate ties in favor of
#   the shorter candidate.
# usage: token-count.sh <file>
# approved: no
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
# token-count.sh <file>
# Returns a JSON {file, lines} using wc -l.
# Line count is the deterministic proxy for I2 (token size tiebreak).

if [[ $# -ne 1 ]]; then
    printf 'Usage: token-count.sh <file>\n' >&2
    exit 1
fi

FILE=$1

if [[ -z "$FILE" ]]; then
    printf 'token-count.sh: file argument must not be empty\n' >&2
    exit 1
fi

if [[ ! -f "$FILE" ]]; then
    printf 'token-count.sh: file not found: %s\n' "$FILE" >&2
    exit 1
fi

LINES=$(wc -l <"$FILE" | tr -d ' ')
printf '{"file":"%s","lines":%s}\n' "$FILE" "$LINES"
