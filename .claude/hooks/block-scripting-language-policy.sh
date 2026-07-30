#!/opt/homebrew/bin/bash
# block-scripting-language-policy.sh — Claude Code PreToolUse guardrail.
#
# Enforces the scripting-language policy at authoring time (the commit-gate guard
# `.claude/scripts/check-scripting-language-policy.sh` is the second, later line of
# defense). Two facets are blocked here (Plan 2026-07-30-coding-standards-split,
# Phase 11 / D5):
#
#   (b) JavaScript is harness-only — an Edit/Write to a `.js` file outside
#       `.claude/workflows/` is denied.
#   (c) no other interpreters — a Bash command invoking `python`/`python3`/`perl`
#       as a command is denied.
#
# The bash-5 shebang facet (a) is a whole-file property best checked at the commit
# gate over the tracked set, not per keystroke, so it is not enforced here.
#
# Reads the hook payload on stdin and, on a match, emits a PreToolUse "deny" decision
# on stdout; otherwise exits 0 (no opinion). A genuinely required exception goes
# through the documented governance/ path, not around this hook.
#
# Modeled on block-raw-build.sh / block-master-push.sh.
set -euo pipefail

input="$(cat)"

tool="$(printf '%s' "$input" | jq -r '.tool_name // ""')"

deny() {
    jq -cn --arg r "$1" \
        '{hookSpecificOutput: {hookEventName: "PreToolUse", permissionDecision: "deny", permissionDecisionReason: $r}}'
    exit 0
}

case "$tool" in
    Edit | Write | MultiEdit)
        # Facet (b): a write to a `.js` file must be under .claude/workflows/.
        fp="$(printf '%s' "$input" | jq -r '.tool_input.file_path // ""')"
        [[ -z "$fp" ]] && exit 0
        if [[ "$fp" == *.js && "$fp" != *.claude/workflows/*.js ]]; then
            # shellcheck disable=SC2016  # backticks are literal Markdown in the deny
            # reason string, not command substitution; single quotes are intentional.
            deny 'JavaScript is harness-only in this project. A `.js` file is permitted only under `.claude/workflows/` (Workflow-tool harness code). Mechanism scripting is bash-5 only. If this is genuinely required, request a governance/ exception — do not write a non-harness `.js`. See references/workflow/01-WorkflowRouteDiscipline.md § JavaScript Is Harness-Only.'
        fi
        exit 0
        ;;
    Bash)
        # Facet (c): no python/perl invocation as a command.
        cmd="$(printf '%s' "$input" | jq -r '.tool_input.command // ""')"
        [[ -z "$cmd" ]] && exit 0
        # Match python/python3/perl invoked as a command (start of line or after a shell
        # separator), not merely mentioned inside a path or string.
        interp_re='(^|[;&|(`]|[[:space:]])(python3?|perl)([[:space:]]|$)'
        if printf '%s' "$cmd" | grep -Eq "$interp_re"; then
            # shellcheck disable=SC2016  # backticks are literal Markdown in the deny
            # reason string, not command substitution; single quotes are intentional.
            deny 'Python/Perl are not used for scripting or ad-hoc terminal commands in this project. Mechanism scripting is bash-5 only (`#!/opt/homebrew/bin/bash`); JavaScript is harness-only. If an interpreter is genuinely required, request a governance/ exception. See references/bash/01-ScriptDevelopment.md § Bash-Only Mechanism-Scripting Mandate.'
        fi
        exit 0
        ;;
    *)
        exit 0
        ;;
esac
