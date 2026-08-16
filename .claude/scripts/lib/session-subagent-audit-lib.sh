#!/usr/bin/env bash
# session-subagent-audit-lib.sh — sourceable helpers for session-subagent-audit.sh.
# Not an executable. Sourced by the driver; no set -e (caller owns errexit).
# Do not clobber SCRIPT_DIR.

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
[[ -n "${_SESSION_SUBAGENT_AUDIT_LIB_SOURCED:-}" ]] && return 0
_SESSION_SUBAGENT_AUDIT_LIB_SOURCED=1
source "${HARNESS_LIB_TEST_ISOLATION:=$(harness exec --path lib/test-isolation.sh)}"
export HARNESS_LIB_TEST_ISOLATION
require_test_isolation "session-subagent-audit-lib.sh" || {
    unset _SESSION_SUBAGENT_AUDIT_LIB_SOURCED
    return 1
}

_extract_peak_context() {
    grep -m1 'Peak context' <<<"$1" | grep -oE '[0-9]+k' | grep -oE '[0-9]+' || echo "0"
}

_extract_turns() {
    grep -m1 'Assistant turns' <<<"$1" | grep -oE '[0-9]+$' || echo "0"
}

_extract_verdict_pairs() {
    local output="$1"
    local prev_label=""
    while IFS= read -r line; do
        if echo "$line" | grep -qE '^\| +[0-9]+ \|'; then
            prev_label=$(echo "$line" | awk -F'|' '{print $8}' | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')
        fi
        if echo "$line" | grep -qE '^\|[[:space:]]+\|.*→ SCRIPT'; then
            verdict="${line##*→ }"
            echo "${prev_label}	${verdict}"
        fi
    done <<<"$output"
}

_find_full_path() {
    local rel="$1"
    local base_name
    base_name="${rel##*/}"
    local CLI_BASE="$HOME/.claude/projects"
    local XCODE_BASE="$HOME/Library/Developer/Xcode/CodingAssistant/ClaudeAgentConfig/projects"
    for base in "$XCODE_BASE" "$CLI_BASE"; do
        [[ -d "$base" ]] || continue
        local candidate="$base/$rel"
        if [[ -f "$candidate" ]]; then
            echo "$candidate"
            return
        fi
        while IFS= read -r -d '' f; do
            echo "$f"
            return
        done < <(find "$base" -maxdepth 2 -name "$base_name" -print0 2>/dev/null)
    done
}

_accumulate_verdicts() {
    local pairs="$1"
    local source="$2"
    if [[ -z "$pairs" ]]; then
        return
    fi
    while IFS=$'\t' read -r lbl verdict; do
        [[ -z "$lbl" ]] && continue
        local key
        key=$(echo "$lbl" | sed 's/^[[:space:]]*//' | cut -c1-80)
        if [[ -z "${all_verdict_labels[$key]+_}" ]]; then
            all_verdict_labels[$key]="${verdict} [seen in: ${source}]"
        else
            all_verdict_labels[$key]="${all_verdict_labels[$key]}, ${source}"
        fi
    done <<<"$pairs"
}
