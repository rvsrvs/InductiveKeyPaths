#!/opt/homebrew/bin/bash
# when: you need to emit or validate a git-bug plan-tracking label, or parse/validate a phase
#   comment's write-once node/deps header — the single grammar source every other plan-tracking
#   script reuses, so touch the vocabulary here rather than re-deriving it.
# usage: plan-labels.sh {emit|validate-label|header|parse-header|validate-comment} [args…]
# portability: any
# approved: yes
# plan-labels.sh — the single source for the git-bug plan-tracking grammar
# (Plan 2026-07-28-plans-as-a-git-bug-backed-crdt-dag, Phase 1).
#
# This script is the deterministic grammar mechanism every later plan-tracking
# script reuses. It owns two things and nothing else:
#
#   1. The reserved LABEL vocabulary — emit each well-formed label from its
#      parts, and validate an arbitrary label string against the grammar.
#   2. The phase-comment HEADER grammar — the write-once leading block
#      `<!-- node: <slug> --><!-- deps: <a>,<b> -->` that opens every phase
#      comment; parse it (extract node + deps) and validate a full comment body.
#
# Design constraints (Decision Log D3/D4/D8 of the plan):
#   - Encoding is labels + comments + status only; no git-bug metadata-set.
#   - Per-node status is a LABEL (`phase/<slug>:<state>`), never in the comment
#     body — so a status flip is a pure label op that never rewrites markdown.
#   - `node`/`deps` in the comment header are write-once; only status changes.
#
# Reserved label vocabulary
# -------------------------
#   kind:plan | kind:bug                       — entity discriminator (D3)
#   type:swift-macro | type:tooling            — plan class; default swift-macro (D8)
#   slug:<YYYY-MM-DD-kebab>                     — the human plan label (Plan 3.8 slug)
#   release:<major|minor|patch>                — declared release kind (land input)
#   landed:<X.Y.Z>                             — stamped at land
#   priority:high | med | low                  — stop-cause triage priority (D3 of
#                                                the plan-DAG-hardening plan); carried
#                                                by an auto-filed kind:bug only
#   phase/<slug>:<state>                       — per-node status (D4), where
#                                                <state> ∈ not-started | in-progress
#                                                        | complete | blocked
# The <slug> in slug: and phase/ is a phase-slug (kebab): ^[a-z0-9]+(-[a-z0-9]+)*$
# The slug: label additionally requires the Plan 3.8 date-slug form.
#
# Usage
# -----
#   plan-labels.sh emit kind plan|bug
#   plan-labels.sh emit type swift-macro|tooling
#   plan-labels.sh emit slug <YYYY-MM-DD-kebab>
#   plan-labels.sh emit release major|minor|patch
#   plan-labels.sh emit landed <X.Y.Z>
#   plan-labels.sh emit priority high|med|low
#   plan-labels.sh emit phase <phase-slug> <state>
#       → prints the well-formed label to stdout; exits 1 on a bad part.
#
#   plan-labels.sh validate-label <label>
#       → exit 0 if <label> is a well-formed reserved label, else exit 1.
#
#   plan-labels.sh header <node-slug> [dep,dep,…]
#       → prints the canonical write-once header line to stdout.
#
#   plan-labels.sh parse-header --node|--deps <comment-body-or-file>
#       → prints the node slug (--node) or comma-joined deps (--deps, empty if
#         none) parsed from the FIRST line of the given body; exits 1 if the
#         body does not open with a well-formed header. The argument is treated
#         as a file path if it names a readable file, else as a literal body.
#
#   plan-labels.sh validate-comment <comment-body-or-file>
#       → exit 0 if the body opens with a well-formed header, else exit 1.
#
#   plan-labels.sh postamble-header
#       → prints the write-once marker line (`<!-- postamble -->`) that opens a
#         POSTAMBLE comment (bug 94c176b): trailing plan content after the last
#         phase's closing '---' (e.g. '## Open Questions'), stored as its own
#         comment so it round-trips instead of being silently dropped.
#
#   plan-labels.sh is-postamble <comment-body-or-file>
#       → exit 0 if the body's first line is exactly the postamble marker.

set -euo pipefail

# Locate the scripts directory so plan-import.sh can be sourced.
_PLAN_LABELS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# --- grammar fragments ------------------------------------------------------
# Sourceable: plan-cutover.sh / plan-migrate.sh `source` this file for
# DATE_SLUG_RE (Plan 2026-07-30-land-path-hardening Phase 6 / 2b206ff). Guard
# redefinition so a second source in one shell is a no-op on the readonlys.
if [[ -z "${PLAN_LABELS_GRAMMAR_SOURCED:-}" ]]; then
    # A phase-slug is a lowercase kebab token (also the slug used in phase/ labels).
    readonly PHASE_SLUG_RE='^[a-z0-9]+(-[a-z0-9]+)*$'
    # A plan slug is the Plan 3.8 date-slug: YYYY-MM-DD-<kebab>.
    readonly DATE_SLUG_RE='^[0-9]{4}-[0-9]{2}-[0-9]{2}-[a-z0-9]+(-[a-z0-9]+)*$'
    # A semver X.Y.Z (no pre-release / build metadata — release tags never carry it).
    readonly SEMVER_RE='^[0-9]+\.[0-9]+\.[0-9]+$'
    # The four phase states (D4 status lattice values + the orthogonal blocked flag).
    readonly PHASE_STATES='not-started in-progress complete blocked'
    # The write-once header that opens every phase comment. `deps` may be empty.
    readonly HEADER_RE='^<!-- node: ([a-z0-9]+(-[a-z0-9]+)*) --><!-- deps: ([a-z0-9,-]*) -->$'
    # The marker that opens a POSTAMBLE comment (bug 94c176b part a): trailing
    # plan content after the last phase's closing '---' (e.g. '## Open
    # Questions', '## Implementation History'), stored as its own comment so
    # plan-project.sh can re-emit it — distinct from a preamble-correction
    # comment (plan_preamble_body's "last non-phase comment" rule), which
    # carries no marker at all.
    readonly POSTAMBLE_HEADER='<!-- postamble -->'
    PLAN_LABELS_GRAMMAR_SOURCED=1
fi

die() {
    echo "Error: $1" >&2
    exit 1
}

# state_ok <state> — 0 if <state> is one of the reserved phase states.
state_ok() {
    local s="$1" st
    for st in $PHASE_STATES; do
        [[ "$s" == "$st" ]] && return 0
    done
    return 1
}

# --- emit -------------------------------------------------------------------
cmd_emit() {
    local kind="${1:-}"
    shift || true
    case "$kind" in
        kind)
            [[ "${1:-}" =~ ^(plan|bug)$ ]] || die "kind must be 'plan' or 'bug', got '${1:-}'"
            printf 'kind:%s\n' "$1"
            ;;
        type)
            [[ "${1:-}" =~ ^(swift-macro|tooling)$ ]] || die "type must be 'swift-macro' or 'tooling', got '${1:-}'"
            printf 'type:%s\n' "$1"
            ;;
        slug)
            [[ "${1:-}" =~ $DATE_SLUG_RE ]] || die "slug must be a date-slug (YYYY-MM-DD-kebab), got '${1:-}'"
            printf 'slug:%s\n' "$1"
            ;;
        release)
            [[ "${1:-}" =~ ^(major|minor|patch)$ ]] || die "release must be 'major', 'minor', or 'patch', got '${1:-}'"
            printf 'release:%s\n' "$1"
            ;;
        landed)
            [[ "${1:-}" =~ $SEMVER_RE ]] || die "landed must be a semver X.Y.Z, got '${1:-}'"
            printf 'landed:%s\n' "$1"
            ;;
        priority)
            [[ "${1:-}" =~ ^(high|med|low)$ ]] || die "priority must be 'high', 'med', or 'low', got '${1:-}'"
            printf 'priority:%s\n' "$1"
            ;;
        phase)
            local slug="${1:-}" state="${2:-}"
            [[ "$slug" =~ $PHASE_SLUG_RE ]] || die "phase slug must be a kebab token, got '$slug'"
            state_ok "$state" || die "phase state must be one of: $PHASE_STATES, got '$state'"
            printf 'phase/%s:%s\n' "$slug" "$state"
            ;;
        *)
            die "unknown emit kind '$kind' (expected: kind|type|slug|release|landed|priority|phase)"
            ;;
    esac
}

# --- validate-label ---------------------------------------------------------
# Exit 0 iff the single argument is a well-formed reserved label.
cmd_validate_label() {
    local label="${1:-}"
    [[ -n "$label" ]] || return 1
    case "$label" in
        kind:*) [[ "${label#kind:}" =~ ^(plan|bug)$ ]] ;;
        type:*) [[ "${label#type:}" =~ ^(swift-macro|tooling)$ ]] ;;
        slug:*) [[ "${label#slug:}" =~ $DATE_SLUG_RE ]] ;;
        release:*) [[ "${label#release:}" =~ ^(major|minor|patch)$ ]] ;;
        landed:*) [[ "${label#landed:}" =~ $SEMVER_RE ]] ;;
        priority:*) [[ "${label#priority:}" =~ ^(high|med|low)$ ]] ;;
        phase/*)
            # phase/<slug>:<state>
            local rest="${label#phase/}"
            local slug="${rest%%:*}" state="${rest#*:}"
            [[ "$rest" == *:* ]] || return 1
            [[ "$slug" =~ $PHASE_SLUG_RE ]] || return 1
            state_ok "$state"
            ;;
        *) return 1 ;;
    esac
}

# --- header -----------------------------------------------------------------
# Print the canonical write-once header for a node slug and optional deps.
cmd_header() {
    local slug="${1:-}" deps="${2:-}"
    [[ "$slug" =~ $PHASE_SLUG_RE ]] || die "node slug must be a kebab token, got '$slug'"
    if [[ -n "$deps" ]]; then
        local d
        while IFS= read -r d; do
            [[ "$d" =~ $PHASE_SLUG_RE ]] || die "dep '$d' must be a kebab token"
        done < <(printf '%s\n' "$deps" | tr ',' '\n')
    fi
    printf '<!-- node: %s --><!-- deps: %s -->\n' "$slug" "$deps"
}

# _read_body <arg> — echo the argument's file contents if it names a readable
# file, else echo the argument literally. Lets every body command take either.
_read_body() {
    if [[ -f "$1" ]]; then
        cat "$1"
    else
        printf '%s' "$1"
    fi
}

# _first_line <body> — the first physical line, with any trailing CR stripped.
_first_line() {
    local first
    first="$(printf '%s\n' "$1" | head -n1)"
    printf '%s' "${first%$'\r'}"
}

# --- parse-header -----------------------------------------------------------
cmd_parse_header() {
    local field="${1:-}" arg="${2:-}"
    [[ "$field" =~ ^--(node|deps)$ ]] || die "parse-header expects --node or --deps, got '$field'"
    local body first
    body="$(_read_body "$arg")"
    first="$(_first_line "$body")"
    [[ "$first" =~ $HEADER_RE ]] || die "comment does not open with a well-formed node header"
    if [[ "$field" == "--node" ]]; then
        printf '%s\n' "${BASH_REMATCH[1]}"
    else
        printf '%s\n' "${BASH_REMATCH[3]}"
    fi
}

# --- validate-comment -------------------------------------------------------
# Exit 0 iff the body opens with a well-formed header line.
cmd_validate_comment() {
    local arg="${1:-}" body first
    body="$(_read_body "$arg")"
    first="$(_first_line "$body")"
    [[ "$first" =~ $HEADER_RE ]]
}

# --- postamble-header --------------------------------------------------------
# Print the canonical marker line that opens a postamble comment.
cmd_postamble_header() {
    printf '%s\n' "$POSTAMBLE_HEADER"
}

# --- is-postamble -------------------------------------------------------------
# Exit 0 iff the body's first line is exactly the postamble marker.
cmd_is_postamble() {
    local arg="${1:-}" body first
    body="$(_read_body "$arg")"
    first="$(_first_line "$body")"
    [[ "$first" == "$POSTAMBLE_HEADER" ]]
}

# --- parse-plan-phases ------------------------------------------------------
# Print one "<N> <title>" line per `## Phase N` heading in a plan file.
# Sources plan-import.sh (guarded by its BASH_SOURCE check) for the private
# phase_numbers / phase_title helpers so the heading grammar stays in one place.
cmd_parse_plan_phases() {
    local file="${1:-}"
    [[ -n "$file" ]] || die "parse-plan-phases requires a plan file argument"
    [[ -f "$file" ]] || die "parse-plan-phases: file not found: $file"

    # Source plan-import.sh for phase_numbers + phase_title.
    # Its BASH_SOURCE guard makes this a no-op if already sourced in this shell.
    # shellcheck source-path=SCRIPTDIR source=plan-import.sh
    # shellcheck disable=SC1091
    source "$_PLAN_LABELS_DIR/plan-import.sh"

    local n title
    while IFS= read -r n; do
        title="$(phase_title "$file" "$n")"
        printf '%s %s\n' "$n" "$title"
    done < <(phase_numbers "$file")
}

main() {
    local sub="${1:-}"
    shift || true
    case "$sub" in
        emit) cmd_emit "$@" ;;
        validate-label) cmd_validate_label "$@" ;;
        header) cmd_header "$@" ;;
        parse-header) cmd_parse_header "$@" ;;
        validate-comment) cmd_validate_comment "$@" ;;
        parse-plan-phases) cmd_parse_plan_phases "$@" ;;
        postamble-header) cmd_postamble_header "$@" ;;
        is-postamble) cmd_is_postamble "$@" ;;
        "" | -h | --help)
            sed -n '2,60p' "$0" | sed 's/^# \{0,1\}//'
            exit 1
            ;;
        *)
            die "unknown subcommand '$sub' (expected: emit|validate-label|header|parse-header|validate-comment|parse-plan-phases|postamble-header|is-postamble)"
            ;;
    esac
}

# CLI entry only when executed; when sourced (for DATE_SLUG_RE / grammar) the
# functions and readonlys load and control returns to the caller (Phase 6).
if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
    main "$@"
fi
