#!/usr/bin/env bash
# when: you need to create a new kind:bug or kind:plan entry in the git-bug store — always
#   use this script instead of calling file-bug.sh or plan-bug.sh directly for creation.
# usage: issue-create.sh --kind bug  --title <title> [--body <body>] [--label <k>]...
#                        --owner <owner> --resolution-path <path> --defer-horizon <horizon>
#                        [--priority <P0|P1|P2|P3>] [--force-create] [--most-recent <N>]
#        issue-create.sh --kind plan --slug <slug> --phases-file <path>
#                        --release <kind> --type <type>
#
# kind:bug required actionability flags:
#   --owner TEXT            who is responsible for resolution
#   --resolution-path TEXT  how this gets fixed
#   --defer-horizon VALUE   when: next-session|next-plan|next-minor|next-major|open
# approved: yes
#
# Canonical create path for both kind:bug and kind:plan (Decision D1, Phase 2).
#
# For kind:bug: delegates to scripts/file-bug.sh (co-located) unchanged — no new
#   git-bug logic here; file-bug.sh owns the locked create + label stamp.
#
# For kind:plan: calls plan-bug.sh import which batches all CRDT ops under one
#   with_gitbug_lock acquisition (Decision D2, Phase 1).
#
# Agents must NOT call file-bug.sh or plan-bug.sh directly for creation.
# This script is the single documented entry point.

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

# Resolve sibling scripts relative to this script's own location so the paths
# remain correct regardless of which git repo is the CWD (important: the bats
# hermetic test repos do not contain .claude/).  issue-create.sh lives at:
#   .claude/skills/issue-create/scripts/issue-create.sh
# file-bug.sh lives at:
#   .claude/skills/issue-create/scripts/file-bug.sh     (same directory)
# plan-bug.sh lives at:
#   .claude/scripts/plan-bug.sh                         (../../../scripts)
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

FILE_BUG="$DIR/file-bug.sh"
PLAN_BUG="$DIR/../../../scripts/plan-bug.sh"
PLAN_BUG_ENUMERATE="$DIR/../../../scripts/plan-bug-enumerate.sh"
TRIAGE_DEDUP="$DIR/../../../scripts/triage-dedup-check.sh"

die() {
    echo "Error: $1" >&2
    exit 1
}

KIND=""
# kind:bug args
TITLE=""
BODY=""
LABELS_EXTRA=()
PRIORITY=""
FORCE_CREATE=0
MOST_RECENT=50
# kind:bug actionability fields (required for kind:bug)
OWNER=""
RESOLUTION_PATH=""
DEFER_HORIZON=""
# kind:plan args
SLUG=""
PLAN_TITLE=""
PHASES_FILE=""
RELEASE=""
TYPE=""
BODY_FILE=""

while [[ $# -gt 0 ]]; do
    case "$1" in
        --kind)
            KIND="${2:?}"
            shift 2
            ;;
        --title)
            TITLE="${2:?}"
            shift 2
            ;;
        --body)
            BODY="${2:?}"
            shift 2
            ;;
        --label)
            LABELS_EXTRA+=("${2:?}")
            shift 2
            ;;
        --priority)
            PRIORITY="${2:?}"
            shift 2
            ;;
        --force-create)
            FORCE_CREATE=1
            shift
            ;;
        --most-recent)
            MOST_RECENT="${2:?}"
            shift 2
            ;;
        --owner)
            OWNER="${2:?}"
            shift 2
            ;;
        --resolution-path)
            RESOLUTION_PATH="${2:?}"
            shift 2
            ;;
        --defer-horizon)
            DEFER_HORIZON="${2:?}"
            shift 2
            ;;
        --slug)
            SLUG="${2:?}"
            shift 2
            ;;
        --plan-title)
            PLAN_TITLE="${2:?}"
            shift 2
            ;;
        --phases-file)
            PHASES_FILE="${2:?}"
            shift 2
            ;;
        --release)
            RELEASE="${2:?}"
            shift 2
            ;;
        --type)
            TYPE="${2:?}"
            shift 2
            ;;
        --body-file)
            BODY_FILE="${2:?}"
            shift 2
            ;;
        -h | --help)
            sed -n '2,10p' "$0" | sed 's/^# \{0,1\}//'
            exit 0
            ;;
        *)
            die "unknown argument: $1"
            ;;
    esac
done

[[ -n "$KIND" ]] || die "--kind is required (bug or plan)"

case "$KIND" in
    bug)
        [[ -n "$TITLE" ]] || die "--kind bug requires --title"
        [[ -f "$FILE_BUG" ]] || die "file-bug.sh not found at '$FILE_BUG'"

        # Validate priority value. The convention was updated in
        # Plan 2026-08-09-issue-triage-persistence-design Phase 1:
        # only P0|P1|P2|P3 are accepted; high|med|low are rejected with
        # a clear migration message.
        if [[ -n "$PRIORITY" ]]; then
            case "$PRIORITY" in
                P0 | P1 | P2 | P3) ;;
                high | med | low)
                    die "--priority '$PRIORITY' is no longer accepted. Use P0, P1, P2, or P3 instead (e.g. --priority P1)."
                    ;;
                *)
                    die "--priority '$PRIORITY' is not valid. Must be one of: P0 P1 P2 P3."
                    ;;
            esac
        fi

        # Validate actionability fields (required for kind:bug).
        [[ -n "$OWNER" ]] || die "kind:bug requires --owner (who is responsible for resolution)"
        [[ -n "$RESOLUTION_PATH" ]] || die "kind:bug requires --resolution-path (how this gets fixed)"
        [[ -n "$DEFER_HORIZON" ]] || die "kind:bug requires --defer-horizon (next-session|next-plan|next-minor|next-major|open)"
        case "$DEFER_HORIZON" in
            next-session | next-plan | next-minor | next-major | open) ;;
            *) die "--defer-horizon '$DEFER_HORIZON' is not valid. Must be one of: next-session next-plan next-minor next-major open" ;;
        esac

        # Prepend actionability lines to the bug body.
        BODY="Owner: ${OWNER}
Resolution: ${RESOLUTION_PATH}

${BODY:-$TITLE}"

        # Add horizon label for filterability (D3 hybrid: label + body lines).
        LABELS_EXTRA+=("horizon:${DEFER_HORIZON}")

        # Build the file-bug.sh argument list.
        file_bug_args=(--title "$TITLE" --body "$BODY")
        for lab in "${LABELS_EXTRA[@]+"${LABELS_EXTRA[@]}"}"; do
            [[ -n "$lab" ]] && file_bug_args+=(--label "$lab")
        done
        if [[ -n "$PRIORITY" ]]; then
            file_bug_args+=(--label "priority:$PRIORITY")
        fi

        export FORCE_CREATE MOST_RECENT

        # Dedup check — fuzzy jq title match before filing (Decision D2).
        # Skipped when --force-create is set or triage-dedup-check.sh is absent.
        # Exit 2 from the check means a similar bug already exists; the caller must
        # pass --force-create to bypass (documented in SKILL.md Duplicate check flow).
        if [[ "$FORCE_CREATE" -eq 0 && -x "$TRIAGE_DEDUP" ]]; then
            dedup_exit=0
            /opt/homebrew/bin/bash "$TRIAGE_DEDUP" --title "$TITLE" >&2 || dedup_exit=$?
            if [[ "$dedup_exit" -eq 2 ]]; then
                echo "Duplicate bug detected — pass --force-create to bypass." >&2
                exit 2
            fi
        fi

        /opt/homebrew/bin/bash "$FILE_BUG" "${file_bug_args[@]}"
        ;;

    plan)
        [[ -n "$SLUG" ]] || die "--kind plan requires --slug"
        [[ -n "$PHASES_FILE" ]] || die "--kind plan requires --phases-file"
        [[ -n "$RELEASE" ]] || die "--kind plan requires --release"
        [[ -n "$TYPE" ]] || die "--kind plan requires --type"
        [[ -f "$PLAN_BUG" ]] || die "plan-bug.sh not found at '$PLAN_BUG'"

        plan_import_args=(--slug "$SLUG" --phases-file "$PHASES_FILE"
            --release "$RELEASE" --type "$TYPE")
        [[ -z "$PLAN_TITLE" ]] || plan_import_args+=(--title "$PLAN_TITLE")
        [[ -z "$BODY_FILE" ]] || plan_import_args+=(--body-file "$BODY_FILE")

        plan_id="$(/opt/homebrew/bin/bash "$PLAN_BUG" import "${plan_import_args[@]}")"
        [[ -n "$plan_id" ]] || die "plan-bug.sh import returned no id"

        # Verify via refs path (bleve index may be stale). Diagnostic only — goes
        # to stderr so this script's stdout contract stays exactly one line (the
        # plan-bug id, matching the kind:bug path's single-line file-bug.sh id),
        # regardless of kind. A caller capturing `$(issue-create.sh ...)` used to
        # get this line appended after the id, corrupting every downstream use
        # of the captured value (root cause of the id-pollution defect noted in
        # bug 0e2d247 — plan-import.sh's import_one captures this combined
        # output as its own `id`).
        if [[ -f "$PLAN_BUG_ENUMERATE" ]]; then
            if /opt/homebrew/bin/bash "$PLAN_BUG_ENUMERATE" --kind plan 2>/dev/null | grep -qF "$SLUG"; then
                printf 'verified: %s present in plan store\n' "$SLUG" >&2
            else
                printf 'warning: %s not found in plan store after import (refs path; check git-bug)\n' "$SLUG" >&2
            fi
        fi

        printf '%s\n' "$plan_id"
        ;;

    *)
        die "unknown --kind '$KIND' (expected: bug or plan)"
        ;;
esac
