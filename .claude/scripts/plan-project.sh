#!/opt/homebrew/bin/bash
# when: you must READ plan/phase state out of the git-bug DAG — regenerate a plans/<slug>.md
#   projection, regenerate plans/INDEX.md, or read a plan's ready/blocked phase partition — as
#   opposed to mutating it (plan-bug.sh is the write path).
# usage: plan-project.sh {plan|index|ready} <plan-id>
# portability: any
# approved: yes
# plan-project.sh — the READ path over git-bug for the plan-tracking CRDT DAG
# (Plan 2026-07-28-plans-as-a-git-bug-backed-crdt-dag, Phase 3).
#
# Every human/tool-facing view is a PROJECTION of the git-bug graph, never stored
# state (Decision Log D6): a plan is a `kind:plan` bug, each phase (DAG node) is a
# comment whose write-once header encodes `node`/`deps`, and per-phase status is a
# `phase/<slug>:<state>` label. This script reconstructs that graph from the bug
# JSON and renders three views:
#
#   plan <id>   → plans/<slug>.md   — create-message preamble (Overview / Decision
#                                     Log / …) then a topo-sorted phase-list with a
#                                     Phases-at-a-glance table and per-phase
#                                     sections; checklist markers derived from
#                                     status (glance table AND body bullets).
#                                     Byte-stable output (D6).
#   index       → plans/INDEX.md    — one row per kind:plan bug (slug, title,
#                                     version/tag from landed: + tag, status),
#                                     sorted by plan date then landed semver
#                                     (pending last); replacing the hand table (D7).
#   ready <id>  → stdout            — the READY set (a node is ready iff all its
#                                     deps are complete) and the BLOCKED set
#                                     (each with its first blocking dep).
#
# The grammar (labels + comment headers) is delegated to plan-labels.sh — this
# script owns only the projection, never a second copy of the grammar. It reads
# only `kind:plan` bugs, via the canonical filter blessed by the Phase 0 spike:
#   git bug bug --format json | jq 'map(select(any(.labels[]?; . == "kind:plan")))'
# The `.labels[]?` guard tolerates git-bug's null-labels shape for an unlabelled bug.
#
# Encoding uses labels + comments + status only — no git-bug metadata-set (D4).
#
# Usage
# -----
#   plan-project.sh plan <id> [--stdout] [--force]
#       → render the plan's phase-list markdown. Writes plans/<slug>.md by
#         default; --stdout prints it instead (so a diff/idempotency check needs
#         no file). The <slug> is the bug's slug: label. Refuses to overwrite a
#         plans/<slug>.md that was modified since this script's own last write
#         to it (the projection-guard staleness check) unless --force is given.
#
#   plan-project.sh index [--stdout] [--force]
#       → render plans/INDEX.md from every kind:plan bug. --stdout prints
#         instead. Same staleness guard as `plan` applies to plans/INDEX.md.
#
#   plan-project.sh ready <id>
#       → print the ready/blocked partition to stdout, one node per line:
#           READY  <node>
#           BLOCKED <node> (waiting on <dep>)
#         plus a trailing summary count. Ordering is the topo order (stable).
#
# Exit: 0 on success; 1 on bad arguments or a bug that is not kind:plan.

# This script emits MARKDOWN: every single-quoted printf-format below contains
# literal backticks (markdown code spans like `kind:plan`), never a shell command
# substitution. SC2016 (unexpanded expression in single quotes) is therefore a
# file-wide false positive; the script never uses `…` for command substitution.
# shellcheck disable=SC2016

set -euo pipefail

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly LABELS="$DIR/plan-labels.sh"
readonly ENUMERATE="$DIR/plan-bug-enumerate.sh"

# The GitHub release-tag URL base for the INDEX Tag column (matches the existing
# hand-maintained INDEX rows and plan-index.sh's tag_url convention).
readonly TAG_URL_BASE="https://github.com/rvsrvs/InductiveKeyPaths/releases/tag"

die() {
    echo "Error: $1" >&2
    exit 1
}

# Reads use the shared snapshot (gitbug_snapshot_all) — one bulk git-bug call per
# session, ~90ms, replacing per-ref git bug bug show loops (~27s for 166 bugs).
# The snapshot lib sources gitbug-store-lock.sh so with_store_lock is still
# available (used by plan-bug.sh's write path which is separate). Sourced AFTER
# die so the helper keeps this script's own die.
# shellcheck source-path=SCRIPTDIR source=lib/gitbug-snapshot.sh
# shellcheck disable=SC1091  # sourced helper is followed under -x; plain gate cannot open it
source "$DIR/lib/gitbug-snapshot.sh"

# Sourced for backward-compat: all_bug_ids and _read_bug_json are still defined for
# callers / bats tests that source plan-project.sh. enumerate's main is guarded.
# shellcheck source-path=SCRIPTDIR source=plan-bug-enumerate.sh
# shellcheck disable=SC1091  # sourced helper is followed under -x; plain gate cannot open it
source "$ENUMERATE"

# Staleness guard for the two file-overwrite points below (cmd_plan, cmd_index):
# refuses to clobber a projected file that was hand-edited since this script's
# own last write to it, closing the read-modify-(no sync)-reproject race.
# shellcheck source-path=SCRIPTDIR source=lib/plan-projection-guard.sh
# shellcheck disable=SC1091
source "$DIR/lib/plan-projection-guard.sh"

# --- git-bug reads ----------------------------------------------------------

# plan_json <id> — the JSON object for a kind:plan bug.
# NOTE: uses `git bug bug show <id>` (single-bug format) because the bulk-format
# snapshot (gitbug_snapshot_all) stores comment count as an integer, not the full
# comment array; phase-node headers live in comment bodies and must be present.
# The with_store_lock is held inside plan_json so callers need no outer lock.
# Exits 1 if the bug is missing its kind:plan discriminator (D3): the read path
# never projects a non-plan bug. Accepts a full id or a short prefix/human_id.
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

# --- topological sort -------------------------------------------------------
# Kahn's algorithm with a STABLE tie-break: whenever more than one node is ready,
# the lexically-smallest slug is emitted next. This makes the order — and thus the
# rendered markdown — deterministic and byte-stable regardless of comment order or
# git-bug's internal ordering (D6 idempotency). A cycle (leftover nodes with a
# non-zero in-degree) is a grammar error and aborts.
#
# Input: JSON on $1, and a newline list of all node slugs on $2.
# Output: the nodes in topo order, one per line.
topo_sort() {
    local json="$1" nodes="$2"
    local -a all=()
    local n
    while IFS= read -r n; do
        [[ -n "$n" ]] && all+=("$n")
    done <<<"$nodes"
    ((${#all[@]} > 0)) || return 0

    # Build the dep map (indegree + adjacency) from each node's deps. An edge
    # dep → node means node depends on dep, so node's indegree counts its deps.
    local -A indeg=() deps_of=()
    for n in "${all[@]}"; do
        deps_of["$n"]="$(node_deps "$json" "$n")"
        indeg["$n"]=0
    done
    for n in "${all[@]}"; do
        local d
        while IFS= read -r d; do
            # Only count deps that are real nodes in this plan; a dangling dep
            # reference is ignored for ordering (round-trip validation, Phase 4,
            # is where structural faithfulness is asserted).
            [[ -n "${indeg[$d]+x}" ]] || continue
            indeg["$n"]=$((indeg["$n"] + 1))
        done < <(split_deps "${deps_of[$n]}")
    done

    # Kahn's loop with a lexical tie-break for determinism.
    local -a emitted=()
    local emitted_count=0 total=${#all[@]}
    while ((emitted_count < total)); do
        # Collect every zero-indegree, not-yet-emitted node, pick the smallest.
        local -a ready=()
        for n in "${all[@]}"; do
            [[ "${indeg[$n]}" == "-1" ]] && continue # already emitted sentinel
            ((indeg["$n"] == 0)) && ready+=("$n")
        done
        ((${#ready[@]} > 0)) || die "plan graph has a cycle (or an unsatisfiable dep); cannot topo-sort"
        local next
        next="$(printf '%s\n' "${ready[@]}" | LC_ALL=C sort | head -n1)"
        emitted+=("$next")
        emitted_count=$((emitted_count + 1))
        indeg["$next"]=-1 # mark emitted
        # Decrement the indegree of every node that depends on $next.
        for n in "${all[@]}"; do
            [[ "${indeg[$n]}" == "-1" ]] && continue
            local d
            while IFS= read -r d; do
                [[ "$d" == "$next" ]] && indeg["$n"]=$((indeg["$n"] - 1))
            done < <(split_deps "${deps_of[$n]}")
        done
    done
    printf '%s\n' "${emitted[@]}"
}

# --- plan bug metadata ------------------------------------------------------

# label_value <<<json <prefix> — the suffix of the first label starting with
# <prefix> (e.g. slug: → the slug), or empty.
label_value() {
    local json="$1" prefix="$2"
    printf '%s' "$json" |
        jq -r --arg p "$prefix" '.labels[]? | select(startswith($p)) | sub("^" + $p; "")' |
        head -n1
}

# --- plan <id> --------------------------------------------------------------
render_plan() {
    local json="$1"
    local slug title release landed
    slug="$(label_value "$json" "slug:")"
    [[ -n "$slug" ]] || die "plan-bug has no slug: label; cannot name the projection"
    title="$(printf '%s' "$json" | jq -r '.title')"
    release="$(label_value "$json" "release:")"
    landed="$(label_value "$json" "landed:")"

    local nodes order
    nodes="$(printf '%s' "$json" | node_slugs)"
    order="$(topo_sort "$json" "$nodes")"

    # H1 + release/landed header block.
    printf '# %s\n\n' "$title"
    printf '> **Release:** %s\n' "${release:-_unset_}"
    if [[ -n "$landed" ]]; then
        printf '> **Landed:** %s\n' "$landed"
    else
        printf '> **Landed:** _assigned at land_\n'
    fi
    # The projection note continues the SAME blockquote (no intervening blank line)
    # so the header is one block — a blank line between two `>` blocks is MD028
    # (no-blanks-blockquote). A leading `>` empty-quote line visually separates the
    # release/landed stamp from the generated-by note while staying one blockquote.
    printf '>\n> Generated projection of the `kind:plan` git-bug graph — do not edit by hand.\n'
    printf '> Regenerate with `plan-project.sh plan <id>`; edit the bug, not the generated projection.\n\n'
    printf -- '---\n\n'

    # Create-message preamble (Overview / Decision Log / …) — imported as the
    # plan-bug body. Without this, a regenerate after phase-status wipes every
    # non-phase authoring section from plans/<slug>.md.
    local preamble
    preamble="$(printf '%s' "$json" | plan_preamble_body)"
    if [[ -n "${preamble//[[:space:]]/}" ]]; then
        printf '%s\n\n' "$(printf '%s' "$preamble" | normalize_blanks)"
        printf -- '---\n\n'
    fi

    # Phases-at-a-glance table.
    printf '## Phases at a Glance\n\n'
    printf '| Phase | Status |\n|---|---|\n'
    local n state marker
    while IFS= read -r n; do
        [[ -n "$n" ]] || continue
        state="$(node_state "$json" "$n")"
        marker="$(state_marker "$state")"
        printf '| %s | %s %s |\n' "$n" "$marker" "$state"
    done <<<"$order"
    printf '\n'

    # Per-phase sections, in topo order.
    while IFS= read -r n; do
        [[ -n "$n" ]] || continue
        state="$(node_state "$json" "$n")"
        marker="$(state_marker "$state")"
        local deps body
        deps="$(node_deps "$json" "$n")"
        body="$(node_body "$json" "$n")"
        # Align body checklist bullets with the status label (display only; the
        # write-once comment in the store is unchanged).
        body="$(sync_checklist_markers "$body" "$state")"
        printf -- '---\n\n'
        printf '## Phase `%s` — %s\n\n' "$n" "$marker"
        if [[ -n "$deps" ]]; then
            printf '> **Depends on:** %s\n\n' "$deps"
        else
            printf '> **Depends on:** _none (root)_\n\n'
        fi
        # The phase body is the comment markdown, normalized: strip leading and
        # trailing blank lines and collapse any run of blank lines to a single one,
        # so the projection is markdownlint-clean (MD012 no-multiple-blanks). This
        # is deterministic and idempotent, so the byte-stable projection contract
        # (D6) holds — a re-render of an already-normalized body is a no-op.
        printf '%s\n\n' "$(printf '%s' "${body}" | normalize_blanks)"
    done <<<"$order"

    # Postamble (bug 94c176b) — trailing authoring content after the last phase
    # (e.g. '## Open Questions', '## Implementation History'), stored in its own
    # marker comment so it survives reprojection instead of being dropped.
    local postamble
    postamble="$(printf '%s' "$json" | plan_postamble_body)"
    if [[ -n "${postamble//[[:space:]]/}" ]]; then
        printf -- '---\n\n'
        printf '%s\n\n' "$(printf '%s' "$postamble" | normalize_blanks)"
    fi
}

cmd_plan() {
    local id="" to_stdout=false force=false
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --stdout) to_stdout=true && shift ;;
            --force) force=true && shift ;;
            -*) die "plan: unknown flag '$1'" ;;
            *) id="$1" && shift ;;
        esac
    done
    [[ -n "$id" ]] || die "plan: a plan-bug id is required"

    # plan_json acquires with_store_lock internally (single-bug read, not snapshot).
    local json out slug
    json="$(plan_json "$id")"
    slug="$(label_value "$json" "slug:")"
    [[ -n "$slug" ]] || die "plan: plan-bug has no slug: label"
    out="$(render_plan "$json")"

    if $to_stdout; then
        printf '%s' "$out"
        printf '\n'
    else
        local repo dest
        repo="$(git rev-parse --show-toplevel)"
        dest="$repo/plans/$slug.md"
        $force || projection_guard_check "$dest" || die "plan: refusing to overwrite $dest (see above)"
        printf '%s' "$out" >"$dest"
        printf '\n' >>"$dest"
        projection_guard_commit "$dest"
        echo "Wrote $dest" >&2
    fi
}

# --- index ------------------------------------------------------------------
# index_sort_key <slug> <landed-or-empty>
# Sort key for INDEX rows (primary date, secondary landed semver, pending last):
#   <YYYY-MM-DD>\t<0|1>\t<maj.padded.min.pat>\t<slug>
# pend flag: 0 = has landed:X.Y.Z, 1 = pending (sorts after all versions that day).
# Non-date-slug labels sort after dated ones (date key 9999-99-99).
index_sort_key() {
    local slug="$1" landed="${2:-}" date pend ver
    if [[ "$slug" =~ ^([0-9]{4}-[0-9]{2}-[0-9]{2})- ]]; then
        date="${BASH_REMATCH[1]}"
    else
        date="9999-99-99"
    fi
    if [[ -n "$landed" && "$landed" =~ ^([0-9]+)\.([0-9]+)\.([0-9]+)$ ]]; then
        pend=0
        printf -v ver '%05d.%05d.%05d' \
            "${BASH_REMATCH[1]}" "${BASH_REMATCH[2]}" "${BASH_REMATCH[3]}"
    else
        pend=1
        ver="00000.00000.00000"
    fi
    printf '%s\t%d\t%s\t%s' "$date" "$pend" "$ver" "$slug"
}

# render_index — whole-store INDEX projection.
#
# Enumeration is delegated to plan-bug-enumerate.sh as a SUBPROCESS (not the
# sourced all_plan_ids + bare `git bug bug show` loop). Reasons:
#   1. enumerate already does kind-scoped ref-based listing under per-bug
#      with_store_lock (D3/D6, bug aaf8251) — complete even when bleve is stale;
#   2. an outer with_store_lock held across the whole INDEX render + many
#      sequential `git bug bug show` calls hit git-bug 0.10.1 internal lock
#      races ("repository already locked by pid …") and silently dropped rows,
#      producing a partial Generated INDEX (observed: ~22 of 39 plans).
# The TSV columns are: id, status, labels-csv, title. Labels carry slug: and
# landed: — enough for every INDEX cell without a second full-graph show.
# Row order: plan date (from slug), then landed semver ascending, pending last;
# slug is the final tie-break (stable, unique).
render_index() {
    # Whole-store projection only (plan-index short-circuits here when
    # gitbug_is_source). Hybrid/partial file-path INDEX uses a different banner
    # written by plan-index.sh (bug 3c9625e / D4).
    printf '# InductiveKeyPath — Plans Index\n\n'
    printf '> Generated projection of every `kind:plan` git-bug — do not edit by hand.\n'
    printf '> Sorted by plan date, then landed version (pending last).\n'
    printf '> Whole store only: regenerate with `plan-project.sh index` (or `plan-index.sh` under a complete kind:plan graph).\n\n'
    printf '| Plan | Title | Version | Status | Tag |\n'
    printf '|---|---|---|---|---|\n'

    local -a rows=()
    local id st labels title slug landed status version tagcell link skey
    # External enumerate: own process, per-bug store lock, kind:plan only.
    # st (enumerate's open/closed status) is read for TSV column alignment but
    # unused here — this loop derives its own `status` (complete/in-progress)
    # from the landed: label, not the bug's open/closed state.
    # shellcheck disable=SC2034
    while IFS=$'\t' read -r id st labels title; do
        [[ -n "$id" ]] || continue
        slug=""
        landed=""
        # labels-csv is comma-separated; extract slug: and landed: tokens.
        local lab
        while IFS= read -r lab; do
            case "$lab" in
                slug:*) slug="${lab#slug:}" ;;
                landed:*) landed="${lab#landed:}" ;;
            esac
        done < <(printf '%s' "$labels" | tr ',' '\n')
        [[ -n "$slug" ]] || continue
        if [[ -n "$landed" ]]; then
            status="complete"
            version="$landed"
            tagcell="[${landed}](${TAG_URL_BASE}/${landed})"
        else
            status="in-progress"
            version="— (pending)"
            tagcell="—"
        fi
        link="[${slug}](${slug}.md)"
        skey="$(index_sort_key "$slug" "$landed")"
        # Fields 1–4 = sort key; field 5 = markdown row.
        rows+=("${skey}"$'\t'"| ${link} | ${title} | ${version} | ${status} | ${tagcell} |")
    done < <(/opt/homebrew/bin/bash "$ENUMERATE" --kind plan 2>/dev/null)

    if ((${#rows[@]} > 0)); then
        printf '%s\n' "${rows[@]}" |
            LC_ALL=C sort -t $'\t' -k1,1 -k2,2n -k3,3 -k4,4 |
            cut -f5-
    fi
}

cmd_index() {
    local to_stdout=false force=false
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --stdout) to_stdout=true && shift ;;
            --force) force=true && shift ;;
            *) die "index: unknown argument '$1'" ;;
        esac
    done
    local out
    out="$(render_index)"
    if $to_stdout; then
        printf '%s\n' "$out"
    else
        local repo dest
        repo="$(git rev-parse --show-toplevel)"
        dest="$repo/plans/INDEX.md"
        $force || projection_guard_check "$dest" || die "index: refusing to overwrite $dest (see above)"
        printf '%s\n' "$out" >"$dest"
        projection_guard_commit "$dest"
        echo "Wrote $dest" >&2
    fi
}

# --- ready <id> -------------------------------------------------------------
# A node is READY iff every one of its deps is `complete` and the node itself is
# not yet complete. A not-complete node with an incomplete dep is BLOCKED (on the
# first such dep, in topo order). Completed nodes appear in neither set.
cmd_ready() {
    local id="${1:-}"
    [[ -n "$id" ]] || die "ready: a plan-bug id is required"
    # plan_json acquires with_store_lock internally (single-bug read, not snapshot).
    local json nodes order
    json="$(plan_json "$id")"
    nodes="$(printf '%s' "$json" | node_slugs)"
    order="$(topo_sort "$json" "$nodes")"

    local n state deps d dep_state blocking ready_count=0 blocked_count=0
    while IFS= read -r n; do
        [[ -n "$n" ]] || continue
        state="$(node_state "$json" "$n")"
        [[ "$state" == "complete" ]] && continue
        deps="$(node_deps "$json" "$n")"
        blocking=""
        while IFS= read -r d; do
            dep_state="$(node_state "$json" "$d")"
            if [[ "$dep_state" != "complete" ]]; then
                blocking="$d"
                break
            fi
        done < <(split_deps "$deps")
        if [[ -n "$blocking" ]]; then
            printf 'BLOCKED %s (waiting on %s)\n' "$n" "$blocking"
            blocked_count=$((blocked_count + 1))
        else
            printf 'READY %s\n' "$n"
            ready_count=$((ready_count + 1))
        fi
    done <<<"$order"
    printf '# %d ready, %d blocked\n' "$ready_count" "$blocked_count"
}

main() {
    local sub="${1:-}"
    shift || true
    # plan/ready take a short with_store_lock only around plan_json (one show);
    # formatting and ready-partition run unlocked on the snapshot. index shells
    # out to plan-bug-enumerate.sh (per-bug locks) — never an outer flock.
    case "$sub" in
        plan) cmd_plan "$@" ;;
        index) cmd_index "$@" ;;
        ready) cmd_ready "$@" ;;
        "" | -h | --help)
            sed -n '2,60p' "$0" | sed 's/^# \{0,1\}//'
            exit 1
            ;;
        *)
            die "unknown subcommand '$sub' (expected: plan|index|ready)"
            ;;
    esac
}

# Run only when executed directly; a `source` (bats) leaves the functions
# callable for direct unit testing (mirrors plan-bug.sh).
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    main "$@"
fi
