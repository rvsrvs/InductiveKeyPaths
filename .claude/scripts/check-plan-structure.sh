#!/usr/bin/env bash
# when: you are about to fan out plan-review and need a cheap Judge/Release/checklist grep first
# usage: check-plan-structure.sh <plan.md>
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

[[ $# -ge 1 && -f "$1" ]] || {
    echo "ERROR: usage: check-plan-structure.sh <plan.md>" >&2
    exit 1
}
plan="$1"
rc=0

if ! grep -qE '(^|> )\*\*Release:\*\*' "$plan"; then
    echo "MISSING: Release: header" >&2
    rc=1
fi

phase_is_exempt() {
    local block="$1"
    grep -qE 'Judge: exempt' <<<"$block" && return 0
    grep -qE 'Phase `phase-0`|Housekeeping|Exports, Docs|Commit & Tag' <<<"$block" && return 0
    return 1
}

flush_phase() {
    local header
    [[ -n "${current:-}" ]] || return 0
    phase_is_exempt "$current" && return 0
    header="$(printf '%s\n' "$current" | head -1)"
    if ! grep -qE '^### Judge' <<<"$current"; then
        echo "MISSING: Judge in $header" >&2
        rc=1
    fi
    if ! grep -qE '^- \[[ x]\]' <<<"$current"; then
        echo "MISSING: checklist in $header" >&2
        rc=1
    fi
}

current=""
while IFS= read -r line || [[ -n "$line" ]]; do
    if [[ "$line" == "## Phase "* ]]; then
        flush_phase
        current="$line"$'\n'
    elif [[ -n "$current" ]]; then
        current+="$line"$'\n'
    fi
done <"$plan"
flush_phase
exit "$rc"
