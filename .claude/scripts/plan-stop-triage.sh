#!/usr/bin/env bash
# when: the plan-implement workflow STOPped on a genuine failure and its stop-cause must become a
#   prioritized, de-duplicated kind:bug — the judgment-free triage step the workflow invokes once
#   per STOP (never on clean completion).
# usage: plan-stop-triage.sh --plan <label> --phase <N> --class <cause> {--handoff <text>|--handoff-file <path>|--handoff-stdin}
# portability: any
# approved: yes
# plan-stop-triage.sh — auto-triage a plan-implement STOP into a prioritized,
# de-duplicated kind:bug (Plan 2026-07-29-plan-dag-hardening-self-triage, Phase 4,
# Decision D3).
#
# When the plan-implement workflow STOPs on a genuine failure it captures the phase
# agent's final handoff message (Phase 3, d9d2614). This script is the deterministic
# mechanism that turns that stop-cause into a filed bug — the workflow (judgment-free
# at this point) invokes it once per STOP; it never runs on clean completion.
#
# It does exactly three things and nothing else (Repeatable-process principle):
#   1. Maps the stop-cause CLASS to a bounded priority (priority:high|med|low, D3).
#   2. Computes a stable stop-cause SIGNATURE (plan + phase + class). De-dup keys off
#      the bug TITLE, which is a 1:1 function of those same three fields: if an open
#      kind:bug with that title already exists, files NOTHING (Risk "flood"). The
#      title (not a comment body) is used because it is the only per-bug field the
#      `git bug bug --format json` LIST view exposes — so de-dup is one list read, no
#      per-bug `show` (D1: minimise store reads under the lock).
#   3. Otherwise files one kind:bug carrying the mapped priority label, the signature
#      marker line (human context in the body), and the captured handoff.
#
# STOP-CAUSE CLASS → PRIORITY (D3). The class is the plan-implement STOP finding's
# `category` (its review-finding taxonomy), passed via --class:
#   test-failure  | test-validity | completeness → high  (a broken/incomplete gate)
#   scope                                        → med   (drifted from the phase spec)
#   anything else (incl. a bare warning)         → low
#
# LOCKING (D1): the git-bug read (de-dup scan) and the writes (new + label) all run
# under the ONE shared with_store_lock, so triage serializes on the same store lock
# as every other plan-tracking git-bug access and cannot deadlock the read path.
#
# Usage
# -----
#   plan-stop-triage.sh --plan <label> --phase <id> --class <category> \
#                       [--handoff <text> | --handoff-file <path> | --handoff-stdin]
#       → files (or, if a matching open bug exists, skips) the triage bug.
#         Prints one of:
#           FILED=<bug-id>            a new bug was filed
#           DEDUP=<bug-id>            an open bug with this signature already exists
#         Exit 0 in both cases; non-zero only on a bad argument or a git-bug failure.
#
#   plan-stop-triage.sh signature --plan <label> --phase <id> --class <category>
#       → prints the stop-cause SIGNATURE string and exits (no store access). Used
#         by tests and callers that want to inspect/scope the signature.
#
#   plan-stop-triage.sh priority --class <category>
#       → prints the mapped priority (high|med|low) and exits (pure mapping, no
#         store access).
#
# Exit: 0 on success (FILED or DEDUP); non-zero on bad arguments or a git-bug error.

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

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly LABELS="$DIR/plan-labels.sh"

die() {
    echo "Error: $1" >&2
    exit 1
}

# Sourced AFTER die so the helper keeps this script's own die. Provides
# with_store_lock / with_gitbug_lock for the de-dup read and the filing writes.
# shellcheck disable=SC1091  # sourced helper is followed under -x; plain gate cannot open it
source "${HARNESS_LIB_GITBUG_STORE_LOCK:=$(harness exec --path lib/gitbug-store-lock.sh)}"
export HARNESS_LIB_GITBUG_STORE_LOCK

# priority_for_class <category> — the D3 stop-cause CLASS → priority mapping. Pure;
# no store access. A blocking gate class is high, a scope drift is med, else low.
priority_for_class() {
    case "${1:-}" in
        test-failure | test-validity | completeness) printf 'high\n' ;;
        scope) printf 'med\n' ;;
        *) printf 'low\n' ;;
    esac
}

# signature_for <plan> <phase> <class> — the stable de-dup signature. Keyed on the
# plan label, the phase id, and the stop-cause class: the same failure class at the
# same phase of the same plan is ONE stop-cause, so a re-run of the workflow does not
# file a second bug for it. Embedded verbatim in the filed bug body as a machine
# marker line (human context) — the de-dup scan itself keys off the TITLE below,
# which is a 1:1 function of the same three fields.
signature_for() {
    if [[ -n "${4:-}" ]]; then
        printf 'stop-cause: plan=%s phase=%s class=%s code=%s\n' "$1" "$2" "$3" "$4"
    else
        printf 'stop-cause: plan=%s phase=%s class=%s\n' "$1" "$2" "$3"
    fi
}

# title_for <plan> <phase> <class> — the canonical bug title, a deterministic 1:1
# function of the de-dup key. Two STOPs with the same (plan,phase,class) produce the
# same title, so an exact-title match over OPEN kind:bug bugs is the de-dup test.
# The title (unlike a comment body) is present in the `git bug bug --format json`
# LIST view, so de-dup needs one list read — never a per-bug `show` (D1: fewer store
# reads under the lock).
title_for() {
    printf 'plan-implement STOP: %s Phase %s (%s)\n' "$1" "$2" "$3"
}

# find_open_by_title <title> — echo the id of an OPEN kind:bug bug whose title
# exactly matches, or nothing. Direct git-bug read; only ever called through
# with_store_lock (D1).
find_open_by_title() {
    local title="$1"
    git bug bug --format json 2>/dev/null |
        jq -r --arg t "$title" '
            .[]
            | select(.status == "open")
            | select(any(.labels[]?; . == "kind:bug"))
            | select(.title == $t)
            | .id' 2>/dev/null |
        head -n1
}

# gitbug_available — true iff a git-bug the script can drive is present.
gitbug_available() {
    command -v git-bug >/dev/null 2>&1 ||
        { command -v git >/dev/null 2>&1 && git bug version >/dev/null 2>&1; }
}

# _do_file <title> <kind_label> <priority_label> <body> — store-touching body:
# de-dup list + optional create/label. **atomic-multi (D5):** de-dup + create must
# stay one CS so two concurrent STOPs cannot double-file the same title.
# Pure prep (title/body/labels) is done by the caller outside the lock.
_do_file() {
    local title="$1" kind_label="$2" priority_label="$3" body="$4"

    local existing
    existing="$(find_open_by_title "$title")"
    if [[ -n "$existing" ]]; then
        printf 'DEDUP=%s\n' "$existing"
        return 0
    fi

    local id
    id="$(git bug bug new --non-interactive -t "$title" -m "$body" | head -n1 | awk '{print $1}')"
    [[ -n "$id" ]] || die "git-bug did not return a bug id"
    with_gitbug_lock git bug bug label new "$id" "$kind_label" "$priority_label" ||
        die "labelling the triage bug failed"
    printf 'FILED=%s\n' "$id"
}

_valid_stop_code() {
    case "${1:-}" in
        entry | impl | verify | accept | abort) return 0 ;;
        *) return 1 ;;
    esac
}

cmd_triage() {
    local plan="" phase="" class="" handoff="" handoff_file="" code="" handoff_stdin=false
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --plan) plan="${2:-}" && shift 2 ;;
            --phase) phase="${2:-}" && shift 2 ;;
            --class) class="${2:-}" && shift 2 ;;
            --code)
                code="${2:-}"
                _valid_stop_code "$code" || die "--code must be entry|impl|verify|accept|abort"
                shift 2
                ;;
            --handoff) handoff="${2:-}" && shift 2 ;;
            --handoff-file) handoff_file="${2:-}" && shift 2 ;;
            # B10: the workflow feeds the handoff on stdin rather than writing it to a temp file
            # first. A handoff is an agent's free text and may contain anything, including the
            # apostrophe that would end the quoting of an emitted `bash -c '…'`.
            --handoff-stdin) handoff_stdin=true && shift ;;
            *) die "unknown argument '$1'" ;;
        esac
    done
    [[ -n "$plan" ]] || die "--plan is required"
    [[ -n "$phase" ]] || die "--phase is required"
    [[ -n "$class" ]] || die "--class is required"
    gitbug_available || die "git-bug not available — cannot file a triage bug"

    if [[ -n "$handoff_file" ]]; then
        [[ -z "$handoff" ]] || die "give only one of --handoff / --handoff-file"
        [[ -f "$handoff_file" ]] || die "--handoff-file '$handoff_file' not found"
        handoff="$(cat "$handoff_file")"
    fi
    if [[ "$handoff_stdin" == true ]]; then
        [[ -z "$handoff" ]] || die "give only one of --handoff / --handoff-file / --handoff-stdin"
        handoff="$(cat)"
    fi
    [[ -n "$handoff" ]] || handoff="(no handoff message captured)"

    # Prep outside lock (pure): priority, signature, title, labels, body.
    local priority sig title kind_label priority_label body
    priority="$(priority_for_class "$class")"
    sig="$(signature_for "$plan" "$phase" "$class" "$code")"
    title="$(title_for "$plan" "$phase" "$class")"
    if [[ -n "$code" ]]; then
        printf 'STOP_CODE=%s\n' "$code"
    fi
    kind_label="$(/opt/homebrew/bin/bash "$LABELS" emit kind bug)" || die "bad kind label"
    priority_label="$(/opt/homebrew/bin/bash "$LABELS" emit priority "$priority")" || die "bad priority '$priority'"
    body="$(printf '%s\n\nAuto-filed by plan-stop-triage on a genuine plan-implement STOP (never on clean completion).\n\nPlan: %s\nPhase: %s\nStop-cause class: %s\nPriority: %s\n\n--- captured handoff ---\n%s\n' \
        "$sig" "$plan" "$phase" "$class" "$priority" "$handoff")"

    with_store_lock _do_file "$title" "$kind_label" "$priority_label" "$body"
}

main() {
    local sub="${1:-}"
    case "$sub" in
        signature)
            shift
            local plan="" phase="" class="" code=""
            while [[ $# -gt 0 ]]; do
                case "$1" in
                    --plan) plan="${2:-}" && shift 2 ;;
                    --phase) phase="${2:-}" && shift 2 ;;
                    --class) class="${2:-}" && shift 2 ;;
                    --code)
                        code="${2:-}"
                        _valid_stop_code "$code" || die "signature: --code must be entry|impl|verify|accept|abort"
                        shift 2
                        ;;
                    *) die "signature: unknown argument '$1'" ;;
                esac
            done
            [[ -n "$plan" && -n "$phase" && -n "$class" ]] ||
                die "signature: --plan, --phase, and --class are all required"
            signature_for "$plan" "$phase" "$class" "$code"
            ;;
        priority)
            shift
            local class=""
            while [[ $# -gt 0 ]]; do
                case "$1" in
                    --class) class="${2:-}" && shift 2 ;;
                    *) die "priority: unknown argument '$1'" ;;
                esac
            done
            [[ -n "$class" ]] || die "priority: --class is required"
            priority_for_class "$class"
            ;;
        -h | --help | "")
            sed -n '2,60p' "$0" | sed 's/^# \{0,1\}//'
            exit 1
            ;;
        --plan | --phase | --class | --code | --handoff | --handoff-file | --handoff-stdin)
            cmd_triage "$@"
            ;;
        *)
            die "unknown subcommand '$sub' (expected: <triage flags> | signature | priority)"
            ;;
    esac
}

# Run only when executed directly; a `source` (bats) leaves the functions callable
# for direct unit testing (mirrors plan-cutover.sh / plan-import.sh).
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    main "$@"
fi
