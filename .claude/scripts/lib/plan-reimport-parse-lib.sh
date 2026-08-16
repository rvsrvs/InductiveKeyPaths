#!/usr/bin/env bash
# plan-reimport-parse-lib.sh — sourceable plan-md parse helpers for plan-reimport.sh.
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
[[ -n "${_PLAN_REIMPORT_PARSE_LIB_SOURCED:-}" ]] && return 0
_PLAN_REIMPORT_PARSE_LIB_SOURCED=1
# Isolation: refuse live-tree resolution under BATS without PROJECT_ROOT.
source "${HARNESS_LIB_TEST_ISOLATION:=$(harness exec --path lib/test-isolation.sh)}"
export HARNESS_LIB_TEST_ISOLATION
require_test_isolation "plan-reimport-parse-lib.sh" || {
    unset _PLAN_REIMPORT_PARSE_LIB_SOURCED
    return 1
}

# Driver-owned globals (plan-reimport.sh assigns these before parse helpers run).
: "${plan_file:=}"
: "${tmpdir:=}"

# phase_node_from_header <line>
# Prints the phase node slug (e.g. "phase-0") from a ## Phase header, or
# nothing if the line is not a phase header.
# Handles:
#   New format: ## Phase `phase-N` — [marker]
#   Old format: ## Phase N — Title
phase_node_from_header() {
    local line="$1"
    if [[ "$line" =~ ^##\ Phase\ \`phase-([0-9]+)\` ]]; then
        echo "phase-${BASH_REMATCH[1]}"
        return
    fi
    if [[ "$line" =~ ^##\ Phase\ ([0-9]+)([[:space:]]|$) ]]; then
        echo "phase-${BASH_REMATCH[1]}"
        return
    fi
}

# normalize_blanks: strip leading/trailing blank lines, collapse multi-blank to
# single — matches plan-project.sh's normalize_blanks for byte-stable output.
normalize_blanks() {
    awk '/^[[:space:]]*$/ { blank++; next }
         { if (seen && blank) print ""; print; seen=1; blank=0 }'
}

_reimport_parse_frontmatter() {
    if [[ "$line" == "---" ]]; then
        state="PREAMBLE"
    elif [[ "$line" =~ ^\>\ \*\*([A-Za-z][A-Za-z\ ]*):\*\* ]]; then
        field="${BASH_REMATCH[1]}"
        case "$field" in
            Release | Landed | Type) : ;; # projector-owned; handled elsewhere
            *) log "WARN: dropping plan-level frontmatter line (file-only, never round-tripped): $line" ;;
        esac
    fi
}

_reimport_parse_preamble() {
    local node p
    if [[ "$line" == "## Phases at a Glance" ]]; then
        pending=() # discard any trailing separator before the glance section
        state="GLANCE"
    elif node="$(phase_node_from_header "$line")" && [[ -n "$node" ]]; then
        pending=() # discard any trailing separator before the first phase
        state="PHASE"
        current_phase="$node"
        : >"$tmpdir/${current_phase}.md"
    elif [[ "$line" == "---" ]]; then
        # New separator: flush any prior pending (it preceded regular content)
        # then hold this one until we know what follows.
        for p in "${pending[@]}"; do printf '%s\n' "$p" >>"$tmpdir/preamble.md"; done
        pending=("---")
    elif [[ -z "$line" ]] && [[ ${#pending[@]} -gt 0 ]]; then
        # Blank line right after a pending separator → buffer it too.
        pending+=("")
    else
        # Regular content: flush pending, then write this line.
        for p in "${pending[@]}"; do printf '%s\n' "$p" >>"$tmpdir/preamble.md"; done
        pending=()
        printf '%s\n' "$line" >>"$tmpdir/preamble.md"
    fi
}

_reimport_parse_glance() {
    # Skip the auto-generated glance table; resume at preamble after its "---".
    # Re-entering PREAMBLE with a clean pending buffer.
    if [[ "$line" == "---" ]]; then
        pending=()
        state="PREAMBLE"
    fi
}

_reimport_parse_phase() {
    local node
    if [[ "$line" == "---" ]]; then
        state="BETWEEN"
    elif [[ "$line" == "> **Depends on:"* ]]; then
        : # plan-project.sh annotation — not stored in git-bug, skip
    elif node="$(phase_node_from_header "$line")" && [[ -n "$node" ]]; then
        # plan-create's authoring template puts consecutive "## Phase N"
        # headings back-to-back with no separating "---" (only
        # plan-project.sh's own projection format inserts one). Without
        # this branch, PHASE never leaves state until a "---" appears, so
        # it silently swallows every following phase's body (and, once
        # postamble capture existed, any trailing postamble too) into the
        # FIRST phase's comment. Transition straight to the next phase.
        state="PHASE"
        current_phase="$node"
        : >"$tmpdir/${current_phase}.md"
    elif [[ "$line" == "## "* ]]; then
        # Any other top-level "## " heading ends the phase body (bug
        # 94c176b): real phase bodies only ever use "### " subheadings
        # (Checklist, Notes, …); a bare "## " that is not a phase
        # header is postamble content (e.g. "## Open Questions", "##
        # Implementation History") appended by hand or by
        # plan-log.sh with no separating "---". Route it to BETWEEN so
        # it lands in postamble.md instead of the current phase.
        state="BETWEEN"
        printf '%s\n' "$line" >>"$tmpdir/postamble.md"
    else
        printf '%s\n' "$line" >>"$tmpdir/${current_phase}.md"
    fi
}

_reimport_parse_between() {
    local node
    if node="$(phase_node_from_header "$line")" && [[ -n "$node" ]]; then
        # Another phase follows. Usually the buffer is just inter-phase
        # separator noise (blank lines) — discard it. The rare exception
        # (a "## " section physically placed BETWEEN two phase headings,
        # e.g. a changelog entry) is real content this parser does not
        # attribute anywhere; log it so the drop is not silent instead of
        # quietly losing it.
        if [[ -n "$(tr -d '[:space:]' <"$tmpdir/postamble.md")" ]]; then
            log "WARN: dropping content found BETWEEN two phase headings (not trailing postamble, not stored in git-bug): $(head -n1 "$tmpdir/postamble.md")"
        fi
        : >"$tmpdir/postamble.md"
        state="PHASE"
        current_phase="$node"
        : >"$tmpdir/${current_phase}.md"
    else
        printf '%s\n' "$line" >>"$tmpdir/postamble.md"
    fi
}

reimport_parse_plan_md() {
    state="FRONTMATTER"
    current_phase=""
    : >"$tmpdir/preamble.md"
    : >"$tmpdir/postamble.md"
    pending=()

    while IFS= read -r line || [[ -n "$line" ]]; do
        case "$state" in
            FRONTMATTER) _reimport_parse_frontmatter ;;
            PREAMBLE) _reimport_parse_preamble ;;
            GLANCE) _reimport_parse_glance ;;
            PHASE) _reimport_parse_phase ;;
            BETWEEN) _reimport_parse_between ;;
        esac
    done <"$plan_file"
}

reimport_normalize_sections() {
    local f normalized
    # A genuinely empty section must STAY empty: `printf '%s\n' ""` writes a lone
    # newline byte, which flips every later `[[ -s "$f" ]]` non-empty check to true
    # for a section that never had any content (surfaced by bug 94c176b's postamble
    # file, which is legitimately empty on every plan with no trailing section, but
    # applies equally to an empty preamble).
    for f in "$tmpdir"/*.md; do
        [[ -f "$f" ]] || continue
        normalized="$(normalize_blanks <"$f")"
        if [[ -n "$normalized" ]]; then
            printf '%s\n' "$normalized" >"$f"
        else
            : >"$f"
        fi
    done
}
