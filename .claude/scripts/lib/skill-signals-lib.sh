#!/usr/bin/env bash
# skill-signals-lib.sh — scriptability / list / workflow signals for skill-signals.sh.
# Not an executable. No set -e. Do not clobber SCRIPT_DIR.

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
[[ -n "${_SKILL_SIGNALS_LIB_SOURCED:-}" ]] && return 0
_SKILL_SIGNALS_LIB_SOURCED=1
# Isolation: refuse live-tree resolution under BATS without PROJECT_ROOT.
_iso_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" 2>/dev/null && pwd)" || _iso_dir=""
if [[ -n "$_iso_dir" && -f "$_iso_dir/test-isolation.sh" ]]; then
    # shellcheck source=/dev/null
    source "$_iso_dir/test-isolation.sh"
else
    require_test_isolation() {
        local lib_name="${1:-unknown library}"
        if [[ -n "${BATS_TEST_FILENAME:-}" && -z "${PROJECT_ROOT:-}" ]]; then
            echo "ERROR: PROJECT_ROOT must be set before sourcing ${lib_name} in tests" >&2
            return 1
        fi
        return 0
    }
fi
unset _iso_dir
require_test_isolation "skill-signals-lib.sh" || {
    unset _SKILL_SIGNALS_LIB_SOURCED
    return 1
}

: "${SKILL:=}"
: "${SKILL_DIR:=}"
: "${body:=}"
: "${body_nocode:=}"
: "${SCRIPT_DIR:=}"

emit_scriptability_run() {
    local scriptability_run
    scriptability_run=$(printf '%s\n' "$body" | awk '
    function flush() {
        if (raw_cmds >= 2 && !disq) run++; else { if (run > best) best = run; run = 0 }
    }
    /^#{2,6} +([0-9]|Step [0-9])/ { flush(); insec = 1; raw_cmds = 0; disq = 0; incode = 0; next }
    /^#{1,6} /                    { flush(); insec = 0; next }
    insec != 1 { next }
    /BuildProject|RunAllTests|XcodeRefresh|RunSomeTests|RunProject/ { disq = 1 }
    /[Ww]eigh|[Jj]udg|[Ii]nterpret|[Dd]ecide whether|[Aa]ssess|consent|[Pp]ause (for|before)|[Cc]onfirm(ation)? (with|before)|[Aa]sk the user/ { disq = 1 }
    /^```/ { incode = !incode; next }
    incode != 1 { next }
    /^[[:space:]]*git[[:space:]]+(add|commit|push|tag|merge|checkout|reset|rebase|fetch|pull|cherry-pick)([[:space:]]|$)/ { disq = 1; next }
    /^[[:space:]]*gh[[:space:]]+(pr|release|repo)[[:space:]]+(merge|create|edit|close|delete)([[:space:]]|$)/ { disq = 1; next }
    /\.claude\/scripts\/|scripts\/[A-Za-z0-9_-]+\.sh|run-tests\.sh/ { next }
    /^[[:space:]]*(grep|find|jq|yq|sed|awk|rg|fd|markdownlint-cli2|vale|shellcheck|shfmt|mkdir|xargs)([[:space:]]|$)/ { raw_cmds++ }
    /^[[:space:]]*git[[:space:]]+(rev-parse|log|ls-remote|show|diff|status|describe|branch|tag[[:space:]]+--list)([[:space:]]|$)/ { raw_cmds++ }
    /^[[:space:]]*gh[[:space:]]+(pr|api|release)[[:space:]]+(view|list)([[:space:]]|$)/ { raw_cmds++ }
    /\|[[:space:]]*(jq|grep|sed|awk|yq)([[:space:]]|$)/ { raw_cmds++ }
    END { flush(); if (run > best) best = run; print best + 0 }')
    echo "SCRIPTABILITY_RUN=$scriptability_run"
}

emit_numbered_list_maxrun() {
    local _nlist_awk _nlist_body _nlist_refs=0 ref_file n numbered_list_maxrun
    _nlist_awk='
    /^#{1,6} / { if (count > best) best = count; count = 0; incode = 0; next }
    /^```/     { incode = !incode; next }
    incode     { next }
    /^[0-9]+\. / { count++ }
    END        { if (count > best) best = count; print best + 0 }'
    _nlist_body=$(printf '%s\n' "$body" | awk "$_nlist_awk")
    if [[ -d "$SKILL_DIR/references" ]]; then
        while IFS= read -r ref_file; do
            n=$(awk "$_nlist_awk" "$ref_file")
            [[ "$n" -gt "$_nlist_refs" ]] && _nlist_refs=$n
        done < <(find "$SKILL_DIR/references" -maxdepth 1 -type f -name '*.md')
    fi
    numbered_list_maxrun=$((_nlist_body > _nlist_refs ? _nlist_body : _nlist_refs))
    echo "NUMBERED_LIST_MAXRUN=$numbered_list_maxrun"
}

emit_workflow_signals() {
    local agent_hits loop_hits fanout_refs _det_pat _judge_pat _n_det _n_both
    local section_count max_depth branch_count resource_count d n edges fanout
    agent_hits=$(printf '%s\n' "$body" | grep -ciE 'agent tool|dispatch|sub-?agent|fresh-context agent' || true)
    echo "AGENT_DISPATCH_HITS=$agent_hits"
    loop_hits=$(printf '%s\n' "$body" | grep -ciE 'for each|for every|loop over|repeat until|until nothing|until no new' || true)
    echo "LOOP_LANGUAGE_HITS=$loop_hits"
    fanout_refs=$(printf '%s\n' "$body" | grep -oE 'parallel-agents|for-each' | sort -u | paste -sd, - || true)
    echo "FANOUT_HELPER_REFS=${fanout_refs:-}"
    _det_pat='check if|count the|count how|list all|list the|verify that|verify whether|output the|find all|compare .* to|report if|return yes.no|return true.false|\bmatches\b|\bdoes not match\b|\bequals\b|is empty|is non-empty'
    _judge_pat='weigh|assess|decide whether|interpret|evaluate|review for quality|determine which|choose between'
    _n_det=$(printf '%s\n' "$body_nocode" | grep -ciE "$_det_pat" || true)
    _n_both=$(printf '%s\n' "$body_nocode" | grep -iE "$_det_pat" | grep -ciE "$_judge_pat" || true)
    echo "AGENT_DETERMINISM_HINTS=$((_n_det - _n_both))"
    section_count=$(printf '%s\n' "$body" | grep -cE '^## ' || true)
    echo "SECTION_COUNT=$section_count"
    max_depth=$(printf '%s\n' "$body" | awk '/^#{1,6} /{ n=index($0," ")-1; if(n>m)m=n } END{ print m+0 }')
    echo "MAX_HEADING_DEPTH=$max_depth"
    branch_count=$(printf '%s\n' "$body_nocode" | grep -ciE '\b(if|when|unless|otherwise|depending on|either|whether)\b' || true)
    echo "PROSE_BRANCH_COUNT=$branch_count"
    resource_count=0
    for d in references scripts assets; do
        [[ -d "$SKILL_DIR/$d" ]] || continue
        n=$(find "$SKILL_DIR/$d" -type f | wc -l | tr -d ' ')
        resource_count=$((resource_count + n))
    done
    echo "RESOURCE_COUNT=$resource_count"
    # find-edges.sh belongs to the skill-graph skill (the `meta` pack). This lib is shared
    # substrate (`core`), so it reaches it through `harness exec` instead of a sibling path,
    # and reports a fanout of 0 when meta is not installed.
    edges=$(harness exec find-edges.sh 2>/dev/null) || edges=""
    fanout=$(printf '%s\n' "$edges" | grep "^${SKILL} --> " | sort -u | wc -l | tr -d ' ' || true)
    echo "INVOCATION_FANOUT=$fanout"
}
