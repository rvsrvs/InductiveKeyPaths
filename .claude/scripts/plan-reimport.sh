#!/opt/homebrew/bin/bash
# plan-reimport.sh — update git-bug from an edited plans/*.md
# when: plan-review (or any manual edit) has modified a plans/*.md projection and
#   git-bug must be brought in sync; without this, plan-project.sh regeneration
#   silently reverts all review edits.
# usage: plan-reimport.sh [--dry-run] [--no-project] --file <plans/x.md>
#   --dry-run     print planned changes; no git-bug writes
#   --no-project  skip post-update plan-project.sh projection pass
#   --file        path to the plan .md (required); slug derived from basename
#
# Idempotency: running twice on the same input is a no-op (comments already
# contain the content; plan-project.sh output is identical).
#
# Handles both plan-create template format (## Phase N — Title) and
# plan-project.sh projection format (## Phase `phase-N` — [marker]).
#
# Trailing content after the last phase's closing "---" (e.g. "## Open
# Questions", "## Implementation History") round-trips too, via its own
# postamble comment (bug 94c176b part a). Plan-level frontmatter lines beyond
# Release:/Landed:/Type: (e.g. Spec:, Depends-on:) do NOT round-trip — they are
# file-only by design (bug 94c176b part b); dropping one is logged, not silent.
# portability: any

set -euo pipefail
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly PLAN_BUG="$DIR/plan-bug.sh"
readonly PLAN_PROJECT="$DIR/plan-project.sh"
readonly LABELS="$DIR/plan-labels.sh"
readonly ENUMERATE="$DIR/plan-bug-enumerate.sh"
# shellcheck source-path=SCRIPTDIR source=lib/gitbug-store-lock.sh
# shellcheck disable=SC1091
source "$DIR/lib/gitbug-store-lock.sh"

die() {
    echo "plan-reimport: error: $*" >&2
    exit 1
}
log() { echo "plan-reimport: $*" >&2; }

dry_run=false
no_project=false
plan_file=""

while [[ $# -gt 0 ]]; do
    case "$1" in
        --dry-run)
            dry_run=true
            shift
            ;;
        --no-project)
            no_project=true
            shift
            ;;
        --file)
            [[ $# -ge 2 ]] || die "--file requires an argument"
            plan_file="$2"
            shift 2
            ;;
        -h | --help)
            sed -n '2,10p' "${BASH_SOURCE[0]}" | sed 's/^# \?//'
            exit 0
            ;;
        *) die "unknown argument: $1 (try --help)" ;;
    esac
done
[[ -n "$plan_file" ]] || die "--file is required"
[[ -f "$plan_file" ]] || die "file not found: $plan_file"

# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------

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

# ---------------------------------------------------------------------------
# 1. Find plan-bug by slug
# ---------------------------------------------------------------------------
slug="$(basename "$plan_file" .md)"
log "slug: $slug"
# Use plan-bug-enumerate.sh for ref-based lookup (git bug bug ls bleve index is stale on
# git-bug 0.10.1 and cannot be used for slug filtering — D6 from plan-dag-hardening).
# --status all: a landed plan's plan-bug is closed, and this script must be able to
# reimport a closed plan's edits (e.g. a stub-comment repair on an already-landed
# plan) just as well as an open one — plan-bug-enumerate.sh defaults to open-only.
bug_id="$(/opt/homebrew/bin/bash "$ENUMERATE" --kind plan --status all \
    --label "slug:${slug}" 2>/dev/null | awk 'NR==1{print $1}')"
[[ -n "$bug_id" ]] || die "no plan-bug found for slug: $slug"
log "plan-bug: $bug_id"

# ---------------------------------------------------------------------------
# 2. Read existing comment structure from git-bug
# ---------------------------------------------------------------------------
bug_json="$(with_store_lock git bug bug show "$bug_id" --format json 2>/dev/null)"
[[ -n "$bug_json" ]] || die "could not read plan-bug $bug_id"

postamble_header="$(/opt/homebrew/bin/bash "$LABELS" postamble-header)"

preamble_cid=""
postamble_cid=""
declare -A phase_cid # phase_cid[phase-N]  = comment id
declare -A phase_hdr # phase_hdr[phase-N]  = stored header line (e.g. <!-- node: phase-1 --><!-- deps: ... -->)

while IFS=$'\t' read -r cid first_line; do
    if [[ "$first_line" == "<!-- node: "* ]]; then
        node="$(/opt/homebrew/bin/bash "$LABELS" parse-header --node "$first_line" 2>/dev/null || true)"
        if [[ -n "$node" ]]; then
            phase_cid["$node"]="$cid"
            phase_hdr["$node"]="$first_line"
        fi
    elif [[ "$first_line" == "$postamble_header" ]]; then
        # Last one wins (comments are read oldest-first; a repaired postamble
        # may have been appended more than once) — matches the preamble's
        # "last non-phase comment supersedes" model.
        postamble_cid="$cid"
    elif [[ -z "$preamble_cid" ]]; then
        preamble_cid="$cid"
    fi
done < <(printf '%s' "$bug_json" |
    jq -r '.comments[] | [.id, (.message | split("\n")[0])] | @tsv')

[[ -n "$preamble_cid" ]] || die "no preamble comment found in bug $bug_id"
log "preamble comment: $preamble_cid"
for n in "${!phase_cid[@]}"; do
    log "phase $n → comment ${phase_cid[$n]}"
done
[[ -n "$postamble_cid" ]] && log "postamble comment: $postamble_cid"

# ---------------------------------------------------------------------------
# 3. Parse .md → preamble body + per-phase bodies
# ---------------------------------------------------------------------------
tmpdir="$(mktemp -d)"
trap 'rm -rf "$tmpdir"' EXIT

# State machine over the plan .md.
#
#   FRONTMATTER → skip lines until first "---" (end of frontmatter block)
#   PREAMBLE    → collect into preamble.md until "## Phases at a Glance"
#                 or the first "## Phase N" header
#   GLANCE      → skip until next "---" (plan-project.sh regenerates this table)
#   PHASE       → collect into phase-N.md; "---" ends the section
#   BETWEEN     → collect into postamble.md until the next "## Phase" header
#                 (which discards it — it was inter-phase separator noise, not
#                 real postamble); whatever remains at EOF is the plan's real
#                 postamble (bug 94c176b part a).
#
# Decision (bug 94c176b part b): plan-level frontmatter blockquote lines beyond
# Release:/Landed:/Type: (e.g. Spec:, Depends-on:) are FILE-ONLY — never stored
# in git-bug, never re-rendered by plan-project.sh. This matches the pre-existing
# treatment of Spec: (plan-import.sh's plan_preamble() doc comment). The drop is
# now LOGGED (not silent) below so a reimport surfaces exactly what content will
# not round-trip.

state="FRONTMATTER"
current_phase=""
: >"$tmpdir/preamble.md"
: >"$tmpdir/postamble.md"
# pending holds a trailing "---" (and any following blank lines) in PREAMBLE state.
# Discarded at section boundaries; flushed when regular content follows.
# Prevents plan-project.sh from seeing a preamble that ends with "---" (which would
# produce double "---" on output and break round-trip idempotency).
pending=()

while IFS= read -r line || [[ -n "$line" ]]; do
    case "$state" in
        FRONTMATTER)
            if [[ "$line" == "---" ]]; then
                state="PREAMBLE"
            elif [[ "$line" =~ ^\>\ \*\*([A-Za-z][A-Za-z\ ]*):\*\* ]]; then
                field="${BASH_REMATCH[1]}"
                case "$field" in
                    Release | Landed | Type) : ;; # projector-owned; handled elsewhere
                    *) log "WARN: dropping plan-level frontmatter line (file-only, never round-tripped): $line" ;;
                esac
            fi
            ;;
        PREAMBLE)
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
            ;;
        GLANCE)
            # Skip the auto-generated glance table; resume at preamble after its "---".
            # Re-entering PREAMBLE with a clean pending buffer.
            if [[ "$line" == "---" ]]; then
                pending=()
                state="PREAMBLE"
            fi
            ;;
        PHASE)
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
            ;;
        BETWEEN)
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
            ;;
    esac
done <"$plan_file"

# Normalize each extracted section (deterministic; matches plan-project.sh output).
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

# ---------------------------------------------------------------------------
# 4. Update preamble comment
# ---------------------------------------------------------------------------
if [[ -s "$tmpdir/preamble.md" ]]; then
    if $dry_run; then
        log "[dry-run] update preamble comment $preamble_cid ($(wc -c <"$tmpdir/preamble.md") bytes)"
    else
        log "updating preamble comment $preamble_cid"
        # -m (not -F): git-bug's -F reader strips any line starting with '#'
        # (git's comment-char convention), silently destroying markdown
        # headings ('## Overview', '### Delivered vs. deferred', …) in the
        # preamble.
        with_store_lock git bug bug comment edit "$preamble_cid" \
            --non-interactive -m "$(cat "$tmpdir/preamble.md")"
    fi
else
    log "preamble is empty — skipping preamble update"
fi

# ---------------------------------------------------------------------------
# 5. Update or add each phase comment
# ---------------------------------------------------------------------------
for phase_file in "$tmpdir"/phase-*.md; do
    [[ -f "$phase_file" ]] || continue
    node="$(basename "$phase_file" .md)"

    if [[ -n "${phase_cid[$node]+x}" ]]; then
        # Existing comment: rebuild as stored header + new body
        combined="$tmpdir/combined-${node}.md"
        {
            printf '%s\n\n' "${phase_hdr[$node]}"
            cat "$phase_file"
        } >"$combined"
        if $dry_run; then
            log "[dry-run] update phase $node comment ${phase_cid[$node]} ($(wc -c <"$phase_file") bytes body)"
        else
            log "updating phase $node comment ${phase_cid[$node]}"
            # -m (not -F): git-bug's -F reader strips any line starting with
            # '#' (git's comment-char convention), silently destroying
            # markdown headings ('## Phase N', '### Checklist') in the body.
            with_store_lock git bug bug comment edit "${phase_cid[$node]}" \
                --non-interactive -m "$(cat "$combined")"
        fi
    else
        # New phase comment (e.g. phase-0 was never in git-bug)
        if $dry_run; then
            log "[dry-run] add new phase comment for $node"
        else
            log "adding new phase comment for $node"
            /opt/homebrew/bin/bash "$PLAN_BUG" phase-add \
                --plan "$bug_id" --node "$node" --body-file "$phase_file"
        fi
    fi
done

# ---------------------------------------------------------------------------
# 6. Update or add the postamble comment (bug 94c176b part a)
# ---------------------------------------------------------------------------
if [[ -s "$tmpdir/postamble.md" ]]; then
    combined="$tmpdir/combined-postamble.md"
    {
        printf '%s\n\n' "$postamble_header"
        cat "$tmpdir/postamble.md"
    } >"$combined"
    if [[ -n "$postamble_cid" ]]; then
        if $dry_run; then
            log "[dry-run] update postamble comment $postamble_cid ($(wc -c <"$tmpdir/postamble.md") bytes body)"
        else
            log "updating postamble comment $postamble_cid"
            with_store_lock git bug bug comment edit "$postamble_cid" \
                --non-interactive -m "$(cat "$combined")"
        fi
    else
        if $dry_run; then
            log "[dry-run] add new postamble comment"
        else
            log "adding new postamble comment"
            with_store_lock git bug bug comment new "$bug_id" -m "$(cat "$combined")"
        fi
    fi
elif [[ -n "$postamble_cid" ]]; then
    # Postamble section removed from the .md. git-bug comments are CRDT
    # append-only (no delete) — leave the stale comment in place but say so
    # loudly; a future reprojection will keep re-emitting it until it is
    # edited by hand.
    log "WARN: postamble section removed from $plan_file but comment $postamble_cid still exists in git-bug (comments cannot be deleted; edit it by hand if the removal was intentional)"
fi

# ---------------------------------------------------------------------------
# 7. Write canonical projection (verifies round-trip)
# ---------------------------------------------------------------------------
# --force: this reimport has JUST made git-bug authoritative for $plan_file's
# content (sections 4-6 above already pushed it), so the file being "modified
# since the last projection" is exactly this reimport's own input, not
# unrelated drift. Without --force, plan-project.sh's staleness guard
# (lib/plan-projection-guard.sh) refuses to overwrite any plan that already
# has a sentinel from a prior projection — i.e. every plan reimported more
# than once — with a message that tells the caller to "push the edit into
# git-bug first" even though that write just succeeded above (bug found
# during /verify on PR #233's own diff).
if ! $no_project; then
    if $dry_run; then
        log "[dry-run] would run plan-project.sh plan $bug_id"
    else
        log "writing canonical projection"
        /opt/homebrew/bin/bash "$PLAN_PROJECT" plan "$bug_id" --force
        log "projection written to plans/${slug}.md"
    fi
fi

log "done"
