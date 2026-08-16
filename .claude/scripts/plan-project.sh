#!/usr/bin/env bash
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

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DIR="$SCRIPT_DIR"
declare -rx LABELS="$DIR/plan-labels.sh"
declare -rx ENUMERATE="$DIR/plan-bug-enumerate.sh"

# The GitHub release-tag URL base for the INDEX Tag column (matches the existing
# hand-maintained INDEX rows and plan-index.sh's tag_url convention).
declare -rx TAG_URL_BASE="https://github.com/rvsrvs/InductiveKeyPaths/releases/tag"

die() {
    echo "Error: $1" >&2
    exit 1
}

# Reads use the shared snapshot (gitbug_snapshot_all) — one bulk git-bug call per
# session, ~90ms, replacing per-ref git bug bug show loops (~27s for 166 bugs).
# The snapshot lib sources gitbug-store-lock.sh so with_store_lock is still
# available (used by plan-bug.sh's write path which is separate). Sourced AFTER
# die so the helper keeps this script's own die.
# shellcheck disable=SC1091  # sourced helper is followed under -x; plain gate cannot open it
source "${HARNESS_LIB_GITBUG_SNAPSHOT:=$(harness exec --path lib/gitbug-snapshot.sh)}"
export HARNESS_LIB_GITBUG_SNAPSHOT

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

# shellcheck source-path=SCRIPTDIR source=lib/plan-project-lib.sh
# shellcheck disable=SC1091
source "$SCRIPT_DIR/lib/plan-project-lib.sh"
# shellcheck source-path=SCRIPTDIR source=lib/plan-project-render-lib.sh
# shellcheck disable=SC1091
source "$SCRIPT_DIR/lib/plan-project-render-lib.sh"

main() {
    local sub="${1:-}"
    shift || true
    case "$sub" in
        plan) cmd_plan "$@" ;;
        index) cmd_index "$@" ;;
        ready) cmd_ready "$@" ;;
        "" | -h | --help)
            sed -n "2,60p" "$0" | sed "s/^# \{0,1\}//"
            exit 1
            ;;
        *)
            die "unknown subcommand '$sub' (expected: plan|index|ready)"
            ;;
    esac
}

if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    main "$@"
fi
