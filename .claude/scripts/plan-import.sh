#!/opt/homebrew/bin/bash
# when: you are running (or debugging) the one-time additive migration of file-based plans into
#   git-bug — create plan-bugs from plans/*.md, retro-label existing real bugs, or prove the
#   file↔projection round-trip; the low-level steps plan-cutover.sh orchestrates.
# usage: plan-import.sh {import|retro-label|round-trip} [args…]   (import supports --dry-run)
# portability: any
# approved: yes
# plan-import.sh — the MIGRATION path: import existing plans/*.md into plan-bugs
# and retro-label existing real bugs, then prove the round-trip
# (Plan 2026-07-28-plans-as-a-git-bug-backed-crdt-dag, Phase 4).
#
# This is a one-time, ADDITIVE, idempotent migration (Decision Log D9): it CREATES
# git-bug plan-bugs from the file-based plans but LEAVES every plans/*.md, the
# .claude/progress/* ledger, and the hand-maintained INDEX.md in place. The file
# path stays the rollback surface until the Phase 5 cutover gate is passed. Nothing
# here removes or overwrites a file-based tracking artifact.
#
# Three subcommands, mirroring the three Phase-4 steps:
#
#   import        — plans/*.md → plan-bugs via plan-bug.sh (idempotent; --dry-run)
#   retro-label   — stamp kind:bug on every existing kind-less real bug (idempotent)
#   round-trip    — semantically diff each imported bug's projection against its
#                   original plans/*.md; this is the pre-cutover gate feeding Phase 5
#
# All git-bug orchestration is delegated to plan-bug.sh (the write path) and
# plan-project.sh (the read path) — this script owns only the file→bug parsing,
# the kind:bug retro-label, and the round-trip comparison. The grammar single-source
# stays plan-labels.sh (never re-implemented here).
#
# Encoding uses labels + comments + status only — no git-bug metadata-set (D4).
#
# Usage
# -----
#   plan-import.sh import [--dry-run] [--file <plans/x.md>]
#       → import every plans/*.md (or just --file) into a plan-bug: kind:plan,
#         slug: (from the file name), release:/type: inferred, one phase-comment
#         per `## Phase N` section, and a phase/<node>:<state> label derived from
#         each section's checklist markers. Idempotent per slug: a re-run that
#         finds a plan-bug already carrying slug:<slug> is a no-op on that plan.
#         --dry-run prints the plan (slug, release, type, per-phase node/deps/state)
#         and a count, writing nothing.
#
#   plan-import.sh retro-label [--dry-run]
#       → add kind:bug to every existing bug that carries neither kind:plan nor
#         kind:bug. Idempotent (a bug already carrying a kind: label is skipped).
#         --dry-run prints the bugs that WOULD be labelled and a count.
#
#   plan-import.sh round-trip [--file <plans/x.md>]
#       → for each imported plan (matched by slug), regenerate the projection with
#         plan-project.sh and semantically diff it against the original plans/*.md:
#         title, the set of phase numbers, and each phase's derived state must
#         match. Prints one PLAN <slug>: OK / MISMATCH line per plan and a summary;
#         exits non-zero if any plan mismatches (the Phase 5 cutover gate).
#
# Exit: 0 on success; 1 on bad arguments, a failed git-bug step, or a round-trip
#       mismatch.

set -euo pipefail

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly LABELS="$DIR/plan-labels.sh"
readonly PROJECT="$DIR/plan-project.sh"
readonly ISSUE_CREATE="$DIR/../skills/issue-create/scripts/issue-create.sh"

die() {
    echo "Error: $1" >&2
    exit 1
}

# Every DIRECT git-bug access this script makes (the two reads existing_plan_id /
# kindless_ids and the two `git bug bug label new` writes) runs under the SAME
# shared store lock as the write path (D1) — git-bug's read blocks under
# concurrent access, so an unlocked import read against a plan-bug.sh write can
# deadlock (Plan 2026-07-29-plan-dag-hardening-self-triage, Phase 1). Note: the
# delegated `plan-bug.sh` / `plan-project.sh` subprocesses acquire the lock
# THEMSELVES; those calls are deliberately NOT wrapped here, because re-acquiring
# the same flock from a child process while this one holds it would self-deadlock.
# Sourced AFTER die so the helper keeps this script's own die.
# shellcheck source-path=SCRIPTDIR source=lib/gitbug-store-lock.sh
# shellcheck disable=SC1091  # sourced helper is followed under -x; plain gate cannot open it
source "$DIR/lib/gitbug-store-lock.sh"

# --- plan-file parsing ------------------------------------------------------
# The file format (Plan 3.8 slug plans and their Dewey predecessors) is stable:
#   # <title>                                  — the sole H1
#   > **Release:** <major|minor|patch>          — declared release kind
#   > **Landed:** <X.Y.Z> | _assigned at land_  — stamped at land (optional)
#   > **Spec:** <path>                          — navigational; not imported into git-bug
#   ## Phase <N> — <phase title>                — one per DAG node
#     ### Checklist / - [x]|[ ]|[~]|[!] …       — the section's status markers
# These readers extract each field with pure grep/sed so a plan file needs no
# YAML front-matter.
# Decision (bug 94c176b part b): any `> **Field:**` blockquote line other than
# Release:/Landed:/Type: (Spec:, Depends-on:, or a future custom field) is a
# recognized navigational field but is FILE-ONLY — intentionally never imported
# into the git-bug store, never re-rendered by plan-project.sh. import_one()
# logs each dropped line via plan_frontmatter_extra() so the drop is explicit,
# not silent.
# Verification (no plan-import.bats): a plan file containing a Spec: header
# passes import_one and produces the correct release, title, and slug because
# plan_release/plan_title/plan_preamble only match their own `> **Field:**`
# patterns; the Spec: line matches none of them and is silently skipped by awk
# (but is now separately picked up and logged by plan_frontmatter_extra()).

# plan_title <file> — the text of the first `# ` H1 line.
plan_title() {
    sed -n 's/^# \(.*\)$/\1/p' "$1" | head -n1
}

# plan_release <file> — the release kind from the `> **Release:**` header line,
# lower-cased; empty if absent. Defaults are applied by the caller.
plan_release() {
    sed -n 's/^> \*\*Release:\*\* *\([a-zA-Z]*\).*$/\1/p' "$1" |
        head -n1 | tr '[:upper:]' '[:lower:]'
}

# plan_landed <file> — the version from the `> **Landed:**` header line, but only
# if it is a concrete semver (a placeholder like `_assigned at land_` yields
# empty). Used to stamp landed: on already-shipped plans at import.
plan_landed() {
    sed -n 's/^> \*\*Landed:\*\* *\([0-9][0-9.]*\).*$/\1/p' "$1" |
        grep -E '^[0-9]+\.[0-9]+\.[0-9]+$' | head -n1 || true
}

# plan_type <file> — the inferred plan class (D8), from two deterministic signals
# in priority order:
#   1. an explicit `> **Type:** tooling|swift-macro` header, if the file carries
#      one (none do yet, but the importer honours it so a future file can override);
#   2. otherwise the self-description every tooling/meta plan opens with — the
#      phrase "tooling/meta plan" or "meta/tooling plan" in its Overview — which is
#      how plans 3.2–3.8 and this one identify themselves. A match → `tooling`.
# Falls back to `swift-macro` (D8's default) for a plan carrying neither signal — a
# Swift-development plan, which never self-describes as tooling/meta.
plan_type() {
    local file="$1" t
    t="$(sed -n 's/^> \*\*Type:\*\* *\([a-z-]*\).*$/\1/p' "$file" | head -n1)"
    if [[ "$t" == "tooling" || "$t" == "swift-macro" ]]; then
        printf '%s' "$t"
    elif grep -qiE 'tooling/meta plan|meta/tooling plan' "$file"; then
        printf 'tooling'
    else
        printf 'swift-macro'
    fi
}

# plan_preamble <file> — authoring content BEFORE the first `## Phase …` heading
# that the projector does NOT already synthesize:
#   kept: Overview, Non-Goals, Decision Log, Risks, Global Constraints, etc.
#   dropped: H1 title + `> **Release/Landed:**` headers (projector emits them)
#            and any `## Phases at a Glance` block (projector rebuilds the table)
# Trailing blank lines stripped. Empty when the file has no such content.
#
# Stored as the plan-bug's create-message body so `plan-project.sh plan` can
# re-emit it. Without this, regenerating the projection after import DROPS all
# non-phase authoring content (the projector only knew phase comments).
# plan_frontmatter_extra <file> — every `> **Field:**` blockquote line in the
# file's frontmatter block (before the first "---"/"## " boundary) whose field
# is NOT Release/Landed/Type, one per line, verbatim. These lines (e.g. Spec:,
# Depends-on:) are recognized navigational content but are FILE-ONLY by design
# (bug 94c176b part b) — plan-project.sh's render_plan() only ever emits
# Release/Landed. The caller logs each returned line so the drop is explicit,
# never silent.
plan_frontmatter_extra() {
    awk '
        /^---[[:space:]]*$/ { exit }
        /^## / { exit }
        /^> \*\*(Release|Landed|Type):\*\*/ { next }
        /^> \*\*[A-Za-z][A-Za-z ]*:\*\*/ { print }
    ' "$1"
}

# plan_trailing_postamble <file> — content after the LAST `## Phase N` section's
# own body (e.g. "## Open Questions", "## Implementation History"), verbatim.
# import_one() does not store this anywhere (unlike plan-reimport.sh, which
# captures it into a dedicated postamble comment, bug 94c176b part a) — the
# bulk-import path only ever writes phase comments + the pre-phase preamble.
# The caller logs the drop so it is explicit, not silent; the content is NOT
# lost for good, because the plan's first plan-reimport.sh cycle (every actively
# worked plan goes through one) captures it correctly.
plan_trailing_postamble() {
    awk '
        /^## Phase [0-9]/ { in_phase = 1; in_post = 0; next }
        in_phase && /^## / { in_phase = 0 }
        in_phase { next }
        /^## / && !in_phase { in_post = 1 }
        in_post { print }
    ' "$1"
}

plan_preamble() {
    awk '
        /^## Phase / { exit }
        # Projector owns the glance table — do not store a duplicate.
        /^## Phases at a Glance/ { skip = 1; next }
        skip && /^## / { skip = 0 }
        skip { next }
        # Projector owns H1 + Release/Landed blockquote; skip until first ## section.
        /^# / && !seen_section { next }
        /^>/ && !seen_section { next }
        /^---[[:space:]]*$/ && !seen_section { next }
        /^[[:space:]]*$/ && !seen_section { next }
        /^## / { seen_section = 1 }
        { lines[n++] = $0 }
        END {
            end = n
            while (end > 0 && lines[end - 1] ~ /^[[:space:]]*$/) end--
            for (i = 0; i < end; i++) print lines[i]
        }
    ' "$1"
}

# phase_numbers <file> — every `## Phase <N>` heading's number token, in file
# order, one per line. N may be Dewey-decimal (e.g. 1.2).
phase_numbers() {
    sed -n 's/^## Phase \([0-9][0-9.]*\).*$/\1/p' "$1"
}

# phase_node_slug <N> — the kebab node slug for a phase number: dots → hyphens,
# prefixed `phase-` so it is always a valid phase-slug (^[a-z0-9]+(-[a-z0-9]+)*$).
phase_node_slug() {
    printf 'phase-%s' "${1//./-}"
}

# phase_title <file> <N> — the title text after the em-dash on the `## Phase N`
# heading (empty if the heading has no title).
phase_title() {
    local file="$1" n="$2"
    sed -n "s/^## Phase ${n//./\\.} *— *\(.*\)$/\1/p" "$file" | head -n1
}

# phase_block <file> <N> — the markdown of the `## Phase N` section: every line
# from its heading up to (but excluding) the next `## ` heading or EOF. Used both
# to build the phase-comment body and to read the section's checklist markers.
phase_block() {
    local file="$1" n="$2"
    awk -v h="## Phase ${n} " '
        $0 ~ "^"h"— " || $0 == "## Phase "n {inb=1; print; next}
        inb && /^## / {inb=0}
        inb {print}
    ' "$file"
}

# checklist_state <block-text> — the phase state derived from the checklist
# markers in a phase block (D4 status lattice). The rule, applied to the set of
# `- [ ]|[x]|[~]|[!]` markers in the section:
#   any [!]                       → blocked
#   any [~]                       → in-progress
#   all [x] (and ≥1 present)      → complete
#   otherwise (any [ ] present, or no checklist) → not-started
checklist_state() {
    local block="$1" markers
    markers="$(printf '%s\n' "$block" | grep -oE '^- \[[ x~!]\]' || true)"
    if [[ -z "$markers" ]]; then
        printf 'not-started'
        return 0
    fi
    if grep -qF '[!]' <<<"$markers"; then
        printf 'blocked'
    elif grep -qF '[~]' <<<"$markers"; then
        printf 'in-progress'
    elif grep -qF '[ ]' <<<"$markers"; then
        printf 'not-started'
    else
        printf 'complete'
    fi
}

# existing_plan_id <slug> — the id of a plan-bug already carrying slug:<slug>, or
# empty. Makes import idempotent per slug (a re-run skips an already-imported plan).
# The git-bug read runs under the shared store lock (D1).
_read_existing_plan_id() {
    local slug="$1"
    git bug bug --format json |
        jq -r --arg s "slug:$slug" \
            'map(select(any(.labels[]?; . == $s))) | .[].id' | head -n1
}
existing_plan_id() {
    with_store_lock _read_existing_plan_id "$1"
}

# --- import -----------------------------------------------------------------

# import_one <file> <dry-run?> — import a single plans/*.md file. On a dry run it
# prints the parsed plan and returns; otherwise it creates the plan-bug and its
# phase nodes (linear deps: each phase depends on the previous), then flips each
# phase's status to its checklist-derived state.
import_one() {
    local file="$1" dry="$2"
    [[ -f "$file" ]] || die "import: no such plan file '$file'"

    local base slug title release type landed
    base="$(basename "$file" .md)"
    slug="$base"
    # Only date-slug plan files are importable; a Dewey PlanN.md (none remain) or a
    # DRAFT is skipped so a bad slug never reaches plan-labels.sh.
    /opt/homebrew/bin/bash "$LABELS" emit slug "$slug" >/dev/null 2>&1 || {
        echo "SKIP $file (not a date-slug plan file)" >&2
        return 0
    }
    title="$(plan_title "$file")"
    [[ -n "$title" ]] || die "import: '$file' has no H1 title"
    release="$(plan_release "$file")"
    [[ -n "$release" ]] || release="patch"
    type="$(plan_type "$file")"
    landed="$(plan_landed "$file")"

    # Bug 94c176b part b: extra frontmatter (Spec:, Depends-on:, …) is
    # file-only by design — log the drop so it is never silent.
    local extra_line
    while IFS= read -r extra_line; do
        [[ -n "$extra_line" ]] || continue
        echo "import: WARN: '$file': dropping plan-level frontmatter line (file-only, never round-tripped): $extra_line" >&2
    done < <(plan_frontmatter_extra "$file")

    # Bug 94c176b part a: the bulk-import path does not capture trailing
    # postamble content (unlike plan-reimport.sh, which stores it in a
    # dedicated comment) — log the drop so it is never silent. The content is
    # not lost for good: this plan's first plan-reimport.sh cycle captures it.
    local postamble
    postamble="$(plan_trailing_postamble "$file")"
    if [[ -n "${postamble//[[:space:]]/}" ]]; then
        echo "import: WARN: '$file': dropping trailing postamble content (not captured by bulk import; run plan-reimport.sh --file $file after import to capture it): $(printf '%s' "$postamble" | head -n1)" >&2
    fi

    if [[ "$dry" == true ]]; then
        printf 'PLAN %s\n' "$slug"
        printf '  title:   %s\n' "$title"
        printf '  release: %s\n' "$release"
        printf '  type:    %s\n' "$type"
        [[ -n "$landed" ]] && printf '  landed:  %s\n' "$landed"
        local n node prev="" block state title_n
        while IFS= read -r n; do
            [[ -n "$n" ]] || continue
            node="$(phase_node_slug "$n")"
            block="$(phase_block "$file" "$n")"
            state="$(checklist_state "$block")"
            title_n="$(phase_title "$file" "$n")"
            printf '  phase %s → node=%s deps=%s state=%s (%s)\n' \
                "$n" "$node" "${prev:-—}" "$state" "$title_n"
            prev="$node"
        done < <(phase_numbers "$file")
        return 0
    fi

    # Build temp files: phases-file (one line per phase) and body-file (preamble).
    # Both use process-scoped names and are cleaned up by an EXIT trap so they are
    # removed on any exit path.
    local phases_tmp body_tmp
    phases_tmp="${TMPDIR:-/tmp}/issue-create-phases-$$"
    body_tmp="${TMPDIR:-/tmp}/issue-create-body-$$"
    # shellcheck disable=SC2064  # variables intentionally expanded now to capture current values
    trap "rm -f '$phases_tmp' '$body_tmp' '$phases_tmp'.block.*" EXIT
    : >"$phases_tmp"

    # Phases-file: one line per `## Phase N` section. Each phase's markdown
    # block is written to its own file and passed as a 4th field so
    # plan-bug.sh's cmd_import can store header + markdown as the phase
    # comment body (bug 7b49bcc) — previously `block` was computed only to
    # derive `state` and then discarded, so every bulk-imported phase comment
    # carried the write-once header and nothing else. <deps> uses "-" as an
    # explicit placeholder once a 4th field follows, so cmd_import's
    # positional field parse never mistakes the block-file path for deps.
    local n node prev="" block state block_file
    while IFS= read -r n; do
        [[ -n "$n" ]] || continue
        node="$(phase_node_slug "$n")"
        block="$(phase_block "$file" "$n")"
        state="$(checklist_state "$block")"
        block_file="${phases_tmp}.block.${n}"
        # Strip phase_block()'s own leading "## Phase N — Title" heading before
        # storing: cmd_import concatenates the write-once <!-- node: --> header
        # with this content, and the heading would otherwise be duplicated in
        # the stored comment (and re-matched as a phase header by
        # plan-reimport.sh's old-format PHASE-state detection on a later
        # reimport, truncating the phase's own content at that point).
        printf '%s' "$block" | tail -n +2 >"$block_file"
        printf '%s %s %s %s\n' "$node" "$state" "${prev:--}" "$block_file" >>"$phases_tmp"
        prev="$node"
    done < <(phase_numbers "$file")

    # Body-file: pre-phase preamble so plan-bug.sh import stores it as the
    # create-message body and plan-project.sh can re-emit it in the projection.
    local preamble
    preamble="$(plan_preamble "$file")"
    if [[ -z "${preamble//[[:space:]]/}" ]]; then
        preamble="Imported from $file"
    fi
    printf '%s' "$preamble" >"$body_tmp"

    # Delegate store writes through the canonical create path (Decision D1).
    # issue-create.sh --kind plan calls plan-bug.sh import which batches all CRDT
    # ops under one with_gitbug_lock (Decision D2). Idempotent per slug: if a bug
    # with slug:<slug> already exists, plan-bug.sh import returns its id immediately.
    local id
    [[ -f "$ISSUE_CREATE" ]] || die "import: issue-create.sh not found at '$ISSUE_CREATE'"
    id="$(/opt/homebrew/bin/bash "$ISSUE_CREATE" --kind plan \
        --slug "$slug" \
        --plan-title "$title" \
        --phases-file "$phases_tmp" \
        --release "$release" \
        --type "$type" \
        --body-file "$body_tmp")"
    [[ -n "$id" ]] || die "import: could not create/find plan-bug for '$slug'"
    rm -f "$phases_tmp" "$body_tmp" "$phases_tmp".block.*
    trap - EXIT

    # Shipped plans carry a concrete Landed: version — stamp it so the projected
    # INDEX row shows the same version/tag the file recorded.
    if [[ -n "$landed" ]]; then
        local landed_label
        landed_label="$(/opt/homebrew/bin/bash "$LABELS" emit landed "$landed")"
        with_store_lock git bug bug label new "$id" "$landed_label" >/dev/null 2>&1 || true
    fi
    echo "[plan-import] Imported $slug" >&2
    printf '%s\n' "$id"
}

cmd_import() {
    local dry=false file=""
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --dry-run) dry=true && shift ;;
            --file) file="${2:-}" && shift 2 ;;
            *) die "import: unknown argument '$1'" ;;
        esac
    done

    if [[ -n "$file" ]]; then
        import_one "$file" "$dry"
        return 0
    fi

    local repo count=0 f
    repo="$(git rev-parse --show-toplevel)"
    while IFS= read -r f; do
        [[ -n "$f" ]] || continue
        import_one "$f" "$dry" || die "import: failed on '$f'"
        count=$((count + 1))
    done < <(find "$repo/plans" -maxdepth 1 -name '*.md' ! -name 'INDEX.md' -print | LC_ALL=C sort)
    printf '# imported %d plan file(s)%s\n' "$count" \
        "$([[ "$dry" == true ]] && printf ' (dry-run)' || true)"
}

# --- retro-label ------------------------------------------------------------
# Every real bug (a /log-bug issue or any pre-existing defect) must carry kind:bug
# so the plan/bug split is symmetric and unambiguous (D3). This stamps kind:bug on
# every bug that carries NEITHER kind:plan NOR kind:bug — idempotent, and it never
# touches a plan-bug.

# kindless_ids — every bug id that carries no kind:* label, one per line. The
# git-bug read runs under the shared store lock (D1).
_read_kindless_ids() {
    git bug bug --format json |
        jq -r 'map(select(all(.labels[]?; (startswith("kind:") | not)))) | .[].id'
}
kindless_ids() {
    with_store_lock _read_kindless_ids
}

cmd_retro_label() {
    local dry=false
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --dry-run) dry=true && shift ;;
            *) die "retro-label: unknown argument '$1'" ;;
        esac
    done

    local kind_bug count=0 id
    kind_bug="$(/opt/homebrew/bin/bash "$LABELS" emit kind bug)"
    # Drain the read (under its lock) into an array FIRST so the read-lock is fully
    # released before any per-id write reacquires it — no self-deadlock window.
    local ids=()
    while IFS= read -r id; do
        [[ -n "$id" ]] && ids+=("$id")
    done < <(kindless_ids)
    for id in ${ids[@]+"${ids[@]}"}; do
        if [[ "$dry" == true ]]; then
            printf 'WOULD-LABEL %s → %s\n' "$id" "$kind_bug"
        else
            with_store_lock git bug bug label new "$id" "$kind_bug" >/dev/null ||
                die "retro-label: labelling $id failed"
        fi
        count=$((count + 1))
    done
    printf '# %d bug(s) %s kind:bug\n' "$count" \
        "$([[ "$dry" == true ]] && printf 'would get' || printf 'labelled')"
}

# --- round-trip -------------------------------------------------------------
# The pre-cutover gate (D9): each imported plan's projection must faithfully
# represent its original file. A SEMANTIC diff (not byte diff — the projection is a
# regenerated, normalised view) compares the invariants that must survive import:
#   - the title,
#   - the set of phase numbers → node slugs,
#   - each phase's derived state.

# file_signature <file> — a normalised, sorted signature of a plan FILE: its
# title, then one `node=<slug> state=<state>` line per phase, sorted. Comparing two
# signatures is the semantic round-trip check.
file_signature() {
    local file="$1" n node block state
    printf 'title=%s\n' "$(plan_title "$file")"
    while IFS= read -r n; do
        [[ -n "$n" ]] || continue
        node="$(phase_node_slug "$n")"
        block="$(phase_block "$file" "$n")"
        state="$(checklist_state "$block")"
        printf 'node=%s state=%s\n' "$node" "$state"
    done < <(phase_numbers "$file") | LC_ALL=C sort
}

# bug_signature <id> — the same signature reconstructed from the plan-bug's
# projection: the projected title and each phase's node/state, read back from the
# Phases-at-a-glance table the projector renders.
bug_signature() {
    local id="$1" md
    md="$(/opt/homebrew/bin/bash "$PROJECT" plan "$id" --stdout)"
    printf 'title=%s\n' "$(sed -n 's/^# \(.*\)$/\1/p' <<<"$md" | head -n1)"
    # The glance table rows are `| <node> | <marker> <state> |`; pull node+state.
    sed -n 's/^| \([a-z0-9-]*\) | \[[ x~!]\] \([a-z-]*\) |$/node=\1 state=\2/p' \
        <<<"$md" | LC_ALL=C sort
}

cmd_round_trip() {
    local file=""
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --file) file="${2:-}" && shift 2 ;;
            *) die "round-trip: unknown argument '$1'" ;;
        esac
    done

    local repo files=() f
    repo="$(git rev-parse --show-toplevel)"
    if [[ -n "$file" ]]; then
        files=("$file")
    else
        while IFS= read -r f; do
            [[ -n "$f" ]] && files+=("$f")
        done < <(find "$repo/plans" -maxdepth 1 -name '*.md' ! -name 'INDEX.md' -print | LC_ALL=C sort)
    fi

    local ok=0 bad=0 slug id fsig bsig
    for f in "${files[@]}"; do
        slug="$(basename "$f" .md)"
        /opt/homebrew/bin/bash "$LABELS" emit slug "$slug" >/dev/null 2>&1 || continue
        id="$(existing_plan_id "$slug")"
        if [[ -z "$id" ]]; then
            printf 'PLAN %s: MISMATCH (not imported)\n' "$slug"
            bad=$((bad + 1))
            continue
        fi
        fsig="$(file_signature "$f")"
        bsig="$(bug_signature "$id")"
        if [[ "$fsig" == "$bsig" ]]; then
            printf 'PLAN %s: OK\n' "$slug"
            ok=$((ok + 1))
        else
            printf 'PLAN %s: MISMATCH\n' "$slug"
            diff <(printf '%s\n' "$fsig") <(printf '%s\n' "$bsig") | sed 's/^/    /' || true
            bad=$((bad + 1))
        fi
    done
    printf '# round-trip: %d OK, %d mismatch\n' "$ok" "$bad"
    ((bad == 0))
}

main() {
    local sub="${1:-}"
    shift || true
    case "$sub" in
        import) cmd_import "$@" ;;
        retro-label) cmd_retro_label "$@" ;;
        round-trip) cmd_round_trip "$@" ;;
        "" | -h | --help)
            sed -n '2,60p' "$0" | sed 's/^# \{0,1\}//'
            exit 1
            ;;
        *)
            die "unknown subcommand '$sub' (expected: import|retro-label|round-trip)"
            ;;
    esac
}

# Run only when executed directly; a `source` (bats) leaves the functions
# callable for direct unit testing (mirrors plan-bug.sh / plan-project.sh).
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    main "$@"
fi
