#!/opt/homebrew/bin/bash
# when: you are running (or debugging) the one-time additive migration of file-based plans into
#   git-bug — create plan-bugs from plans/*.md, retro-label existing real bugs, or prove the
#   file↔projection round-trip; the low-level steps plan-cutover.sh orchestrates.
# usage: plan-import.sh {import|reimport|retro-label|round-trip} [args…]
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
#   reimport      — operator bulk repair: re-run import per file with progress, then
#                   round-trip summary. --mismatched reimports only round-trip failures.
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
readonly PLANBUG="$DIR/plan-bug.sh"
readonly PROJECT="$DIR/plan-project.sh"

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
#   ## Phase <N> — <phase title>                — one per DAG node
#     ### Checklist / - [x]|[ ]|[~]|[!] …       — the section's status markers
# These readers extract each field with pure grep/sed so a plan file needs no
# YAML front-matter.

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

# phase_numbers <file> — every phase heading token in file order, one per line.
# Supports:
#   ## Phase <N> …          → N (Dewey-decimal ok, e.g. 1.2)
#   ## Phase `<slug>` …     → slug (projection / plan-create form, e.g. phase-1)
# Numeric tokens are later prefixed by phase_node_slug; backtick tokens are already
# final node slugs (do not double-prefix).
phase_numbers() {
    # Prefer backtick form first so "## Phase `phase-1`" is not also matched as empty.
    sed -n \
        -e 's/^## Phase `\([^`]*\)`.*/\1/p' \
        -e 's/^## Phase \([0-9][0-9.]*\).*/\1/p' \
        "$1"
}

# phase_node_slug <token> — final phase node slug.
# Numeric/Dewey tokens → phase-<token with dots as hyphens>.
# Non-numeric (backtick / named) tokens → returned as-is.
phase_node_slug() {
    local n="$1"
    if [[ "$n" =~ ^[0-9]([0-9.]*[0-9])?$ || "$n" =~ ^[0-9]+$ ]]; then
        printf 'phase-%s' "${n//./-}"
    else
        printf '%s' "$n"
    fi
}

# phase_title <file> <token> — the title text after the em-dash on the phase
# heading (empty if the heading has no title). Handles numeric and `slug` forms.
phase_title() {
    local file="$1" n="$2"
    if [[ "$n" =~ ^[0-9]([0-9.]*[0-9])?$ || "$n" =~ ^[0-9]+$ ]]; then
        sed -n "s/^## Phase ${n//./\\.} *— *\(.*\)$/\1/p" "$file" | head -n1
    else
        sed -n "s/^## Phase \`${n//\//\\/}\` *— *\(.*\)$/\1/p" "$file" | head -n1
    fi
}

# phase_block <file> <token> — markdown of the phase section from its heading up
# to (but excluding) the next real `## ` heading or EOF. Fenced code blocks are
# tracked so sample markdown that contains `## ` (e.g. CHANGELOG skeletons) does
# not truncate the section before the Checklist — that false early-stop made
# checklist_state return not-started and poisoned re-import / round-trip.
phase_block() {
    local file="$1" n="$2"
    if [[ "$n" =~ ^[0-9]([0-9.]*[0-9])?$ || "$n" =~ ^[0-9]+$ ]]; then
        awk -v h="## Phase ${n} " -v bare="## Phase ${n}" '
            BEGIN { fence = 0 }
            /^```/ {
                fence = 1 - fence
                if (inb) print
                next
            }
            !fence && ($0 ~ "^" h "— " || $0 == bare) { inb = 1; print; next }
            inb && !fence && /^## / { inb = 0 }
            inb { print }
        ' "$file"
    else
        # Backtick / named slug: heading is ## Phase `<slug>` …
        awk -v h="## Phase \`${n}\`" '
            BEGIN { fence = 0 }
            /^```/ {
                fence = 1 - fence
                if (inb) print
                next
            }
            !fence && index($0, h) == 1 { inb = 1; print; next }
            inb && !fence && /^## / { inb = 0 }
            inb { print }
        ' "$file"
    fi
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

    # Idempotent per slug: an already-imported plan is a no-op.
    local id preamble
    id="$(existing_plan_id "$slug")"
    if [[ -z "$id" ]]; then
        # Create-message body = pre-phase authoring preamble (Overview, Decision
        # Log, …) so the projector can re-emit it. Fall back to an import provenance
        # line when the file has no preamble (degenerate fixture).
        preamble="$(plan_preamble "$file")"
        if [[ -z "${preamble//[[:space:]]/}" ]]; then
            preamble="Imported from $file"
        fi
        id="$(/opt/homebrew/bin/bash "$PLANBUG" new --slug "$slug" --title "$title" \
            --type "$type" --release "$release" --body "$preamble")"
    fi
    [[ -n "$id" ]] || die "import: could not create/find plan-bug for '$slug'"

    # One phase-comment per `## Phase N`, linear deps (each on the previous), then
    # the checklist-derived status. phase-add and phase-status are both idempotent,
    # so a partially-applied import is safe to re-run.
    local n node prev="" block state
    while IFS= read -r n; do
        [[ -n "$n" ]] || continue
        node="$(phase_node_slug "$n")"
        block="$(phase_block "$file" "$n")"
        state="$(checklist_state "$block")"
        if [[ -n "$prev" ]]; then
            /opt/homebrew/bin/bash "$PLANBUG" phase-add --plan "$id" --node "$node" --deps "$prev" --body "$block"
        else
            /opt/homebrew/bin/bash "$PLANBUG" phase-add --plan "$id" --node "$node" --body "$block"
        fi
        /opt/homebrew/bin/bash "$PLANBUG" phase-status --plan "$id" --node "$node" --state "$state"
        prev="$node"
    done < <(phase_numbers "$file")

    # Shipped plans carry a concrete Landed: version — stamp it so the projected
    # INDEX row shows the same version/tag the file recorded.
    if [[ -n "$landed" ]]; then
        local landed_label
        landed_label="$(/opt/homebrew/bin/bash "$LABELS" emit landed "$landed")"
        with_store_lock git bug bug label new "$id" "$landed_label" >/dev/null 2>&1 || true
    fi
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
    local file="" quiet=false
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --file) file="${2:-}" && shift 2 ;;
            --quiet) quiet=true && shift ;;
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
    ROUND_TRIP_MISMATCHED=()
    for f in "${files[@]}"; do
        slug="$(basename "$f" .md)"
        /opt/homebrew/bin/bash "$LABELS" emit slug "$slug" >/dev/null 2>&1 || continue
        id="$(existing_plan_id "$slug")"
        if [[ -z "$id" ]]; then
            $quiet || printf 'PLAN %s: MISMATCH (not imported)\n' "$slug"
            ROUND_TRIP_MISMATCHED+=("$f")
            bad=$((bad + 1))
            continue
        fi
        fsig="$(file_signature "$f")"
        bsig="$(bug_signature "$id")"
        if [[ "$fsig" == "$bsig" ]]; then
            $quiet || printf 'PLAN %s: OK\n' "$slug"
            ok=$((ok + 1))
        else
            $quiet || {
                printf 'PLAN %s: MISMATCH\n' "$slug"
                diff <(printf '%s\n' "$fsig") <(printf '%s\n' "$bsig") | sed 's/^/    /' || true
            }
            ROUND_TRIP_MISMATCHED+=("$f")
            bad=$((bad + 1))
        fi
    done
    $quiet || printf '# round-trip: %d OK, %d mismatch\n' "$ok" "$bad"
    ((bad == 0))
}

# cmd_reimport — bulk operator repair (session audit P2). Re-runs import_one with
# progress; --mismatched first round-trips and only reimports failures.
cmd_reimport() {
    local file="" all=false mismatched=false dry=false
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --file) file="${2:-}" && shift 2 ;;
            --all) all=true && shift ;;
            --mismatched) mismatched=true && shift ;;
            --dry-run) dry=true && shift ;;
            *) die "reimport: unknown argument '$1'" ;;
        esac
    done

    local repo files=() f
    repo="$(git rev-parse --show-toplevel)"
    if [[ -n "$file" ]]; then
        files=("$file")
    elif $mismatched; then
        # Collect mismatches without dying on non-zero round-trip.
        ROUND_TRIP_MISMATCHED=()
        cmd_round_trip --quiet || true
        files=("${ROUND_TRIP_MISMATCHED[@]+"${ROUND_TRIP_MISMATCHED[@]}"}")
        if [[ ${#files[@]} -eq 0 ]]; then
            echo "# reimport: nothing mismatched"
            return 0
        fi
        echo "# reimport: ${#files[@]} mismatched plan(s)"
    else
        # Default: all schedulable plan files (--all optional for clarity).
        while IFS= read -r f; do
            [[ -n "$f" ]] && files+=("$f")
        done < <(find "$repo/plans" -maxdepth 1 -name '*.md' ! -name 'INDEX.md' -print | LC_ALL=C sort)
        : "${all:=true}"
    fi

    local ok=0 fail=0 slug
    for f in "${files[@]}"; do
        slug="$(basename "$f" .md)"
        /opt/homebrew/bin/bash "$LABELS" emit slug "$slug" >/dev/null 2>&1 || {
            echo "SKIP $slug (not a date-slug plan file)"
            continue
        }
        echo "REIMPORT $slug"
        if $dry; then
            import_one "$f" true || true
            ok=$((ok + 1))
            continue
        fi
        if import_one "$f" false; then
            ok=$((ok + 1))
        else
            echo "FAIL $slug"
            fail=$((fail + 1))
        fi
    done
    echo "# reimport: ok=$ok fail=$fail"
    if $dry; then
        return 0
    fi
    echo "# reimport: final round-trip"
    cmd_round_trip || true
    ((fail == 0))
}

main() {
    local sub="${1:-}"
    shift || true
    case "$sub" in
        import) cmd_import "$@" ;;
        reimport) cmd_reimport "$@" ;;
        retro-label) cmd_retro_label "$@" ;;
        round-trip) cmd_round_trip "$@" ;;
        "" | -h | --help)
            sed -n '2,60p' "$0" | sed 's/^# \{0,1\}//'
            exit 1
            ;;
        *)
            die "unknown subcommand '$sub' (expected: import|reimport|retro-label|round-trip)"
            ;;
    esac
}

# Run only when executed directly; a `source` (bats) leaves the functions
# callable for direct unit testing (mirrors plan-bug.sh / plan-project.sh).
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    main "$@"
fi
