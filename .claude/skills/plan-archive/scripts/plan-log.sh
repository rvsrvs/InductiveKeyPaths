#!/usr/bin/env bash
# plan-log.sh — Append an Implementation History section to a plan file.
#
# Captures phase commits from the current branch and writes them as a
# Markdown section at the end of the plan file (Dewey plans/Plan<id>.md or a
# date-slug plans/<slug>.md). Call this BEFORE the squash merge so the history
# survives into the final commit.
#
# Post-cutover (Plan 2026-07-28-plans-as-a-git-bug-backed-crdt-dag, Phase 5, D6):
# when a `kind:plan` bug exists for the label, the plan file is a GENERATED
# projection — the per-phase comment nodes are the durable history, so this
# script regenerates the projection via .claude/scripts/plan-project.sh instead
# of appending a commit list to the file. The commit-scraping path below stays as
# the reversible fallback (D9) for a label with no plan-bug.
#
# Usage: plan-log.sh <plan-id> [--base <commit-ish>]
#   <plan-id>   Dual-form plan label (Plan 3.8): a Dewey-decimal id (e.g. 2.5) or
#               a date-slug (e.g. 2026-07-27-affine-traversal)
#   --base      Base commit to diff against (default: origin/master)
#
# Exits 0 whether or not commits are found; exits 1 on hard errors.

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

REPO=$(git rev-parse --show-toplevel)
plan_id="${1:-}"
base="origin/master"

shift || true
while [[ $# -gt 0 ]]; do
    case "$1" in
        --base)
            base="$2"
            shift 2
            ;;
        *)
            echo "Unknown option: $1" >&2
            exit 1
            ;;
    esac
done

[[ -z "$plan_id" ]] && {
    echo "Usage: plan-log.sh <plan-id> [--base <commit-ish>]" >&2
    exit 1
}

# Route: git-bug graph when a plan-bug exists, else the commit-scraping fallback.
resolve="$(/opt/homebrew/bin/bash "$REPO/.claude/scripts/plan-resolve.sh" "$plan_id")"
source="$(sed -n 's/^SOURCE=//p' <<<"$resolve")"
plan_bug_id="$(sed -n 's/^PLAN_BUG_ID=//p' <<<"$resolve")"
plan_file_name="$(sed -n 's/^PLAN_FILE=//p' <<<"$resolve")"

if [[ "$source" == "gitbug" ]]; then
    # The plan file is a projection; the phase comments are the history. Regenerate
    # so the committed file reflects the graph — no hand-appended commit list.
    /opt/homebrew/bin/bash "$REPO/.claude/scripts/plan-project.sh" plan "$plan_bug_id" >/dev/null
    echo "plans/${plan_file_name} regenerated from the kind:plan git-bug graph (history = phase nodes)"
    exit 0
fi

plan_file="$REPO/plans/${plan_file_name}"
[[ -f "$plan_file" ]] || {
    echo "ERROR: $plan_file not found" >&2
    exit 1
}

# Guard: skip if section already present (idempotent)
if grep -q "^## Implementation History" "$plan_file"; then
    echo "Implementation History already present in ${plan_file_name} — skipping" >&2
    exit 0
fi

# Collect all commits between base and HEAD, oldest first.
# `git log --oneline` emits `<short-sha> <subject>`; a phase subject reads
# `Plan <label> · Phase N — <Phase Title>` (the git-commit / phase-implement
# template). Anchor the match to the start-of-subject position (after the SHA and
# its separating space) so a bare Dewey id can never match inside the leading short
# SHA — an un-anchored match captured a wrong-plan commit whenever an interfering
# SHA ended in the plan-id's terminal digit (Plan 3.8 Phase 4 fix). The ·· (U+00B7
# middle dots) catch bullet-separated title styles.
#
# HARDENED anchor (Plan 2026-07-29-scripted-master-safe-pr-landing, Phase 3, D-plan
# Step 5): the subject label is frequently a SHORT TITLE — a *prefix* of the full
# date-slug — not the full slug (e.g. commits read `Plan
# 2026-07-29-scripted-master-safe-pr-landing · Phase 2 …` while the label is
# `2026-07-29-scripted-master-safe-pr-landing-and-bot-commit-identity`). The old
# anchor required the FULL slug immediately followed by a space/dot, so every such
# `Plan (short title) · Phase N` commit failed to match and the append silently
# no-op'd (0 commits). The hardened anchor therefore (a) requires the literal
# `Plan ` prefix for BOTH forms — the template always prints it — and (b) matches a
# slug PREFIX up to the ` · Phase N` marker rather than the exact full slug. A
# Dewey id keeps its exact `Plan <id> · Phase` match (no prefix ambiguity there).
# A phase subject reads `Plan <label> · Phase N — <Title>`. Both forms carry the
# literal `Plan ` prefix (the git-commit / phase-implement template), and both use
# the U+00B7 middle-dot ` · ` separator before `Phase`. To stay locale-independent
# — a bracketed multibyte `·` under bash ERE misbehaves in a byte (C) locale — the
# label token is isolated with GLOB parameter expansion, not a regex, then matched:
#
#   Dewey  → the token must EQUAL the id exactly (no prefix ambiguity for ids).
#   Slug   → the token must be a PREFIX of the full slug: subjects routinely carry a
#            SHORT TITLE (a leading run of the slug), e.g. `Plan
#            2026-07-29-scripted-master-safe-pr-landing · Phase 2` for the label
#            `2026-07-29-scripted-master-safe-pr-landing-and-bot-commit-identity`.
#            Requiring the full slug made every such commit miss → silent 0-commit
#            no-op (the bug this hardening fixes). Prefix-anchoring to the slug's
#            start still rejects a different plan's slug.
is_dewey=false
[[ "$plan_id" =~ ^[0-9]+(\.[0-9]+)*$ ]] && is_dewey=true
phase_commits=$(
    git -C "$REPO" log --reverse --oneline "${base}..HEAD" 2>/dev/null |
        while IFS= read -r line; do
            rest="${line#* }" # drop the leading short sha
            # Accept both subject shapes carrying the ` · Phase ` marker:
            #   `Plan <label> · Phase N — …`  (the git-commit / phase-implement template)
            #   `<label> · Phase N — …`       (bare-slug form; Plan 3.8 contract)
            # The `Plan ` prefix is OPTIONAL: the 0.3.11 hardening required it for
            # both forms, which broke the bare-slug commits the Plan 3.8 suite asserts
            # (masked until the fixture-lib fix let these cases reach this scan;
            # Plan 2026-07-29-verified-git-bug-store-migration, Phase 1). Stripping the
            # prefix only when present keeps the prefix-anchored slug matching intact.
            case "$rest" in
                *" · Phase "*) ;;
                *) continue ;;
            esac
            mid="${rest#Plan }"        # strip a leading `Plan ` if present
            token="${mid%% · Phase *}" # label token, up to ` · Phase `
            if $is_dewey; then
                [[ "$token" == "$plan_id" ]] && printf '%s\n' "$line"
            else
                [[ "$plan_id" == "$token"* ]] && printf '%s\n' "$line"
            fi
        done ||
        true
)

if [[ -z "$phase_commits" ]]; then
    echo "No phase commits found for Plan ${plan_id} between ${base} and HEAD" >&2
    exit 0
fi

{
    printf '\n---\n\n## Implementation History\n\n'
    while IFS= read -r line; do
        sha="${line%% *}"
        msg="${line#* }"
        # SC2016: backticks are literal markdown, not command substitution
        # shellcheck disable=SC2016
        printf -- '- `%s` %s\n' "$sha" "$msg"
    done <<<"$phase_commits"
} >>"$plan_file"

echo "Appended Implementation History to plans/${plan_file_name}"
