#!/usr/bin/env bash
# Emit an advisory standing-context size estimate for one file or line range.
# Rightsizing (coding-standards -> references/context/01-ContextEngineering.md, §18.4) needs a
# per-item cost estimate ("removing this saves ~N lines / ~M tokens") to rank cut
# candidates. That count is deterministic mechanism, so per the Repeatable-process
# principle it lives here, not in agent prose.
#
# The output is ADVISORY: a wc-based line count plus a rough token estimate (chars / 4).
# It is labelled an estimate, quoted by the context-review verdict, and NEVER a gate.
# This script always exits 0 so it can never block a review.
#
# Usage:
#   context-size.sh FILE                 # whole file
#   context-size.sh FILE START END       # inclusive 1-based line range [START, END]
# Examples:
#   context-size.sh CLAUDE.md            -> "CLAUDE.md: 128 lines, ~1400 tokens (est.)"
#   context-size.sh .claude/skills/foo/SKILL.md 1 40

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
set -uo pipefail

TOKEN_DIVISOR=4 # chars per token, rough heuristic; see 18-ContextEngineering.md §18.4

usage() {
    echo "Usage: context-size.sh FILE [START END]" >&2
}

if [[ $# -ne 1 && $# -ne 3 ]]; then
    usage
    exit 0 # advisory tool: never block, even on a usage error
fi

FILE="$1"

if [[ ! -f "$FILE" ]]; then
    echo "$FILE: not found (0 lines, ~0 tokens (est.))"
    exit 0
fi

# Select the whole file or an inclusive 1-based line range.
if [[ $# -eq 3 ]]; then
    START="$2"
    END="$3"
    if ! [[ "$START" =~ ^[0-9]+$ && "$END" =~ ^[0-9]+$ ]] || [[ "$START" -lt 1 || "$END" -lt "$START" ]]; then
        echo "$FILE: invalid range [$START, $END] (0 lines, ~0 tokens (est.))"
        exit 0
    fi
    CONTENT=$(sed -n "${START},${END}p" "$FILE")
    LABEL="$FILE [$START,$END]"
else
    CONTENT=$(cat "$FILE")
    LABEL="$FILE"
fi

# wc counts a final newline-less line short; count lines as the number of newlines
# plus one for a non-empty selection so a range like 1..1 reports 1 line.
if [[ -z "$CONTENT" ]]; then
    LINES=0
    CHARS=0
else
    LINES=$(printf '%s\n' "$CONTENT" | wc -l | tr -d ' ')
    CHARS=$(printf '%s' "$CONTENT" | wc -c | tr -d ' ')
fi

TOKENS=$((CHARS / TOKEN_DIVISOR))

echo "$LABEL: $LINES lines, ~$TOKENS tokens (est.)"
exit 0
