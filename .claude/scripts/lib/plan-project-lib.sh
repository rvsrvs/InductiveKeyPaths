#!/usr/bin/env bash
# plan-project-lib.sh — sourceable graph/read helpers for plan-project.sh.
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
[[ -n "${_PLAN_PROJECT_LIB_SOURCED:-}" ]] && return 0
_PLAN_PROJECT_LIB_SOURCED=1
# Isolation: refuse live-tree resolution under BATS without PROJECT_ROOT.
source "${HARNESS_LIB_TEST_ISOLATION:=$(harness exec --path lib/test-isolation.sh)}"
export HARNESS_LIB_TEST_ISOLATION
require_test_isolation "plan-project-lib.sh" || {
    unset _PLAN_PROJECT_LIB_SOURCED
    return 1
}

if ! declare -F die >/dev/null 2>&1; then
    die() {
        echo "Error: $1" >&2
        exit 1
    }
fi

plan_json() {
    local id="$1" json
    json="$(with_store_lock git bug bug show "$id" --format json 2>/dev/null)"
    [[ -n "$json" ]] || die "no such bug: $id"
    printf '%s' "$json" |
        jq -e 'any(.labels[]?; . == "kind:plan")' >/dev/null ||
        die "bug $id is not a kind:plan bug"
    printf '%s' "$json"
}

# all_plan_ids — every kind:plan bug id, one per line, from the snapshot.
all_plan_ids() {
    local all_json
    all_json="$(gitbug_snapshot_all)" || return 0
    printf '%s' "$all_json" | jq -r \
        '.[] | select(any(.labels[]?; . == "kind:plan")) | .id' 2>/dev/null
}

# --- graph reconstruction ---------------------------------------------------
# A plan's graph is reconstructed entirely from its bug JSON:
#   - nodes + edges: every comment whose first line is a well-formed node header
#     (the create-message overview, which has no header, is skipped).
#   - status: the phase/<node>:<state> labels.
# These functions read one plan's JSON (passed on stdin) so a single git-bug read
# feeds the whole projection.

# emit_bodies <<<json — every comment body, each terminated by a NUL, so a reader
# can iterate whole multi-line bodies without ambiguity. A phase comment body is
# multi-line, and `jq -r '.comments[].message'` would flatten the boundary between
# comments; base64-encoding each message to a single token, decoding it, and
# NUL-delimiting keeps each whole body intact for header parsing. Every body
# consumer (node_slugs, node_deps, node_body) shares this one decode path.
emit_bodies() {
    jq -r '.comments[]?.message | @base64' |
        while IFS= read -r b64; do
            printf '%s' "$b64" | base64 --decode
            printf '\0'
        done
}

# node_slugs <<<json — every phase node's slug, in COMMENT order (git-bug returns
# comments oldest-first), one per line. A comment with no valid header (e.g. the
# create-message overview) is skipped.
node_slugs() {
    local json body slug
    json="$(cat)"
    while IFS= read -r -d '' body; do
        [[ -n "$body" ]] || continue
        slug="$(/opt/homebrew/bin/bash "$LABELS" parse-header --node "$body" 2>/dev/null)" || continue
        printf '%s\n' "$slug"
    done < <(printf '%s' "$json" | emit_bodies)
}

# split_deps <comma-list> — print each dep on its own line (empty input → no
# output). Central so no caller re-implements the split; crucially it uses a
# here-string, which guarantees the trailing newline `read` needs, so the LAST
# dep in a newline-free comma list is never dropped.
split_deps() {
    local list="$1" d
    [[ -n "$list" ]] || return 0
    while IFS= read -r d; do
        [[ -n "$d" ]] && printf '%s\n' "$d"
    done < <(tr ',' '\n' <<<"$list")
}

# node_deps <<<json <node> — the comma-joined deps of <node> (empty if none or if
# the node is absent).
node_deps() {
    local json="$1" node="$2" body deps
    while IFS= read -r -d '' body; do
        [[ "$(/opt/homebrew/bin/bash "$LABELS" parse-header --node "$body" 2>/dev/null)" == "$node" ]] || continue
        deps="$(/opt/homebrew/bin/bash "$LABELS" parse-header --deps "$body" 2>/dev/null)" || deps=""
        printf '%s' "$deps"
        return 0
    done < <(printf '%s' "$json" | emit_bodies)
}

# node_body <<<json <node> — the phase markdown of <node> (the comment with the
# node's header stripped), or empty if absent.
node_body() {
    local json="$1" node="$2" body rest
    while IFS= read -r -d '' body; do
        [[ "$(/opt/homebrew/bin/bash "$LABELS" parse-header --node "$body" 2>/dev/null)" == "$node" ]] || continue
        # Drop the first physical line (the write-once header) and the single
        # newline that follows it, keeping the rest of the body verbatim. Pure
        # parameter expansion — portable, no GNU-vs-BSD sed divergence.
        rest="${body#*$'\n'}"
        # If the body was header-only (no newline), the strip is a no-op and the
        # remaining text is still the header — treat that as an empty body.
        [[ "$rest" == "$body" ]] && rest=""
        printf '%s' "$rest"
        return 0
    done < <(printf '%s' "$json" | emit_bodies)
}

# node_state <<<json <node> — the phase's status word (not-started by default when
# no phase/<node>:* label exists).
node_state() {
    local json="$1" node="$2" state
    state="$(printf '%s' "$json" |
        jq -r --arg p "phase/$node:" '.labels[]? | select(startswith($p)) | sub("^" + $p; "")' |
        head -n1)"
    printf '%s' "${state:-not-started}"
}

# state_marker <state> — the plan-checklist marker for a status word.
# not-started → [ ]   in-progress → [~]   complete → [x]   blocked → [!]
state_marker() {
    case "$1" in
        complete) printf '[x]' ;;
        in-progress) printf '[~]' ;;
        blocked) printf '[!]' ;;
        *) printf '[ ]' ;;
    esac
}

# plan_preamble_body <<<json — the plan-bug's preamble content (the LAST comment
# that is NOT a phase-node header AND NOT a postamble comment). Import stores the
# authoring preamble in the create-message; a later non-phase, non-postamble
# comment (appended via `git bug bug comment new`) supersedes it, enabling
# preamble corrections without deleting and reimporting the bug (git-bug's
# CreateOperation body is append-only in practice).
# Empty when absent (legacy bugs with only a provenance one-liner still project it).
plan_preamble_body() {
    local json body last_preamble
    json="$(cat)"
    last_preamble=""
    while IFS= read -r -d '' body; do
        [[ -n "$body" ]] || continue
        # A valid node header means this comment is a phase — skip.
        if /opt/homebrew/bin/bash "$LABELS" parse-header --node "$body" >/dev/null 2>&1; then
            continue
        fi
        # A postamble comment (bug 94c176b) has its own reader; skip here so it
        # never gets mistaken for a superseding preamble.
        if /opt/homebrew/bin/bash "$LABELS" is-postamble "$body" >/dev/null 2>&1; then
            continue
        fi
        # Track the last non-phase, non-postamble comment; a later append
        # supersedes the create-message.
        last_preamble="$body"
    done < <(printf '%s' "$json" | emit_bodies)
    printf '%s' "$last_preamble"
}

# plan_postamble_body <<<json — the plan-bug's postamble content (bug 94c176b
# part a): the LAST comment whose first line is the postamble marker, with the
# marker line itself stripped. Trailing plan content after the last phase's
# closing '---' (e.g. '## Open Questions', '## Implementation History' appended
# post-land by plan-log.sh) that plan-reimport.sh captures into this comment so
# it round-trips instead of being silently dropped by the BETWEEN state.
# Empty when absent (no postamble comment exists for this plan yet).
plan_postamble_body() {
    local json body rest last_postamble=""
    json="$(cat)"
    while IFS= read -r -d '' body; do
        [[ -n "$body" ]] || continue
        /opt/homebrew/bin/bash "$LABELS" is-postamble "$body" >/dev/null 2>&1 || continue
        rest="${body#*$'\n'}"
        [[ "$rest" == "$body" ]] && rest=""
        last_postamble="$rest"
    done < <(printf '%s' "$json" | emit_bodies)
    printf '%s' "$last_postamble"
}

# sync_checklist_markers <body> <state> — rewrite every checklist bullet in
# <body> to the marker for <state>, so the projected phase section agrees with
# the status label (D4: status lives in labels; the body bullets are display).
# Only lines matching `^- [ x~!]` are touched; other markdown is preserved.
sync_checklist_markers() {
    local body="$1" state="$2" mark
    case "$state" in
        complete) mark='x' ;;
        in-progress) mark='~' ;;
        blocked) mark='!' ;;
        *) mark=' ' ;;
    esac
    # Use a character class so the space in `[ ]` is matched literally.
    printf '%s' "$body" | sed -E "s/^- \\[[ x~!]\\]/- [${mark}]/"
}

# normalize_blanks — read stdin, strip leading/trailing blank lines and collapse
# any run of consecutive blank lines to a single blank line. Deterministic and
# idempotent (a re-run over already-normalized text is a fixed point), so the
# projection stays byte-stable (D6) while being markdownlint-clean (MD012).
normalize_blanks() {
    awk '
        /^[[:space:]]*$/ { blank++; next }
        {
            if (seen && blank) print ""   # a single separator before non-first content
            print
            seen = 1
            blank = 0
        }
    '
}

topo_sort() {
    local json="$1" nodes="$2"
    local -a all=() n
    while IFS= read -r n; do
        [[ -n "$n" ]] && all+=("$n")
    done <<<"$nodes"
    ((${#all[@]} > 0)) || return 0
    local -A indeg=() deps_of=()
    for n in "${all[@]}"; do
        deps_of["$n"]="$(node_deps "$json" "$n")"
        indeg["$n"]=0
    done
    for n in "${all[@]}"; do
        local d
        while IFS= read -r d; do
            [[ -n "${indeg[$d]+x}" ]] || continue
            indeg["$n"]=$((indeg["$n"] + 1))
        done < <(split_deps "${deps_of[$n]}")
    done
    local -a emitted=()
    local emitted_count=0 total=${#all[@]}
    while ((emitted_count < total)); do
        local -a ready=()
        for n in "${all[@]}"; do
            [[ "${indeg[$n]}" == "-1" ]] && continue
            ((indeg["$n"] == 0)) && ready+=("$n")
        done
        ((${#ready[@]} > 0)) || die "plan graph has a cycle (or an unsatisfiable dep); cannot topo-sort"
        local next
        next="$(printf '%s\n' "${ready[@]}" | LC_ALL=C sort | head -n1)"
        emitted+=("$next")
        emitted_count=$((emitted_count + 1))
        indeg["$next"]=-1
        for n in "${all[@]}"; do
            [[ "${indeg[$n]}" == "-1" ]] && continue
            while IFS= read -r d; do
                [[ "$d" == "$next" ]] && indeg["$n"]=$((indeg["$n"] - 1))
            done < <(split_deps "${deps_of[$n]}")
        done
    done
    printf '%s\n' "${emitted[@]}"
}

label_value() {
    local json="$1" prefix="$2"
    printf '%s' "$json" |
        jq -r --arg p "$prefix" '.labels[]? | select(startswith($p)) | sub("^" + $p; "")' |
        head -n1
}
