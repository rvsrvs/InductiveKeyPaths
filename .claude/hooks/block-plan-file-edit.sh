#!/usr/bin/env bash
# block-plan-file-edit.sh — Claude Code PreToolUse(Edit|Write|MultiEdit) guardrail.
#
# plans/*.md and plans/INDEX.md are GENERATED PROJECTIONS of the kind:plan git-bug
# graph (Decision D6 of Plan 2026-07-28-plans-as-a-git-bug-backed-crdt-dag) — the
# store is the source of truth, and any direct hand-edit of the file is silently
# reverted the next time plan-project.sh regenerates it (bug 0e2d247's whole
# "plan-projection race hardening" class). Denies a direct Edit/Write/MultiEdit
# against an EXISTING plans/*.md or plans/INDEX.md and points at the correct
# write path instead: edit the git-bug bug via plan-bug.sh / plan-reimport.sh,
# then let plan-project.sh re-render the file.
#
# Allowlisted by construction, not by special-casing here:
#   - plan-create's first-time file creation — a Write to a plans/*.md path that
#     does not yet exist is the plan-create skill authoring a brand-new plan and
#     is allowed (see the file-existence check below).
#   - migration tooling (plan-cutover.sh, plan-migrate.sh, retrofit-plan-names.sh)
#     — these mutate plans/*.md via raw file I/O (sed, git mv, `>`) run through
#     the Bash tool, never through Edit/Write/MultiEdit, so this Edit|Write|MultiEdit-
#     scoped hook never sees them at all.
#
# Reads the hook payload on stdin and, on a match, emits a PreToolUse "deny"
# decision on stdout; otherwise exits 0 (no opinion).
#
# Modeled on block-scripting-language-policy.sh / block-raw-build.sh.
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

input="$(cat)"

tool="$(printf '%s' "$input" | jq -r '.tool_name // ""')"
case "$tool" in
    Edit | Write | MultiEdit) ;;
    *) exit 0 ;;
esac

fp="$(printf '%s' "$input" | jq -r '.tool_input.file_path // ""')"
[[ -z "$fp" ]] && exit 0

# Match plans/*.md or plans/INDEX.md by path suffix (mirrors the existing hooks'
# style — e.g. block-scripting-language-policy.sh's *.claude/workflows/*.js check
# — rather than anchoring to an absolute project root).
case "$fp" in
    */plans/*.md | plans/*.md) ;;
    *) exit 0 ;;
esac

# MultiEdit only ever targets an existing file — always blocked for a plans/*.md
# match. Edit likewise requires an existing file. Write is the one case that can
# be first-time creation (plan-create authoring a brand-new plan): allow it when
# the target does not yet exist.
if [[ "$tool" == "Write" && ! -f "$fp" ]]; then
    exit 0
fi

reason='plans/*.md and plans/INDEX.md are generated projections of the kind:plan git-bug graph — a direct hand-edit is silently reverted on the next plan-project.sh regeneration (bug 0e2d247). Edit the bug instead: plan-bug.sh (new/phase-add/phase-status) for a status or content change, or plan-reimport.sh --file <path> to push a hand-drafted edit into git-bug, then run plan-project.sh plan <id> (or index) to re-render the file. See CLAUDE.md → Plan and phase numbering.'
jq -cn --arg r "$reason" \
    '{hookSpecificOutput: {hookEventName: "PreToolUse", permissionDecision: "deny", permissionDecisionReason: $r}}'
exit 0
