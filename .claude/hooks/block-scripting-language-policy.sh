#!/usr/bin/env bash
# block-scripting-language-policy.sh — Claude Code PreToolUse guardrail.
#
# Enforces the scripting-language policy at authoring time (the commit-gate guard
# `.claude/scripts/check-scripting-language-policy.sh` is the second, later line of
# defense). Facets blocked here (Plan 2026-07-30-coding-standards-split Phase 11 / D5,
# plus tool-shell hardening — never zsh / never stock bash 3.2):
#
#   (b) JavaScript is harness-only — an Edit/Write to a `.js` file outside
#       `.claude/workflows/` is denied.
#   (b2) Rhai is Grok-harness-only — an Edit/Write to a `.rhai` file outside
#       `.grok/workflows/` is denied.
#   (c) no other interpreters — a Bash command invoking `python`/`python3`/`perl`
#       as a command is denied.
#   (d) brew bash-5 only for project shell logic — deny bare `bash`, `/bin/bash`,
#       `zsh`/`/bin/zsh` as command tokens; deny `mapfile`/`readarray` unless the
#       command re-enters `/opt/homebrew/bin/bash` (agent tool shell is often zsh;
#       bash-5 builtins there fail silently or empty).
#
# Facet (a) is now the bash-5 *guarantee*, not a hardcoded shebang: every tracked
# shell script starts with `#!/usr/bin/env bash` and carries the re-exec guard
# preamble before any other executable line, so it asserts bash 5 at runtime instead
# of inferring it from an interpreter path (F6 — a hook or MCP server can carry a
# stripped PATH with no /opt/homebrew/bin on it). That is a whole-file property best
# checked at the commit gate over the tracked set, not per keystroke, so it is not
# enforced here. Facet (d) is unchanged and orthogonal: it governs what the *raw
# agent tool shell* may invoke, where no shebang and no guard is in play.
#
# Reads the hook payload on stdin and, on a match, emits a PreToolUse "deny" decision
# on stdout; otherwise exits 0 (no opinion). A genuinely required exception goes
# through the documented governance/ path, not around this hook.
#
# Modeled on block-raw-build.sh / block-master-push.sh.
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
        if [[ "$fp" == *.rhai && "$fp" != *.grok/workflows/*.rhai ]]; then
            # shellcheck disable=SC2016
            deny 'Rhai is Grok-harness-only in this project. A `.rhai` file is permitted only under `.grok/workflows/` (Grok Build workflow tool). Mechanism scripting is bash-5 only. If this is genuinely required, request a governance/ exception.'
        fi
        exit 0
        ;;
    Bash)
        cmd="$(printf '%s' "$input" | jq -r '.tool_input.command // ""')"
        [[ -z "$cmd" ]] && exit 0

        # Facet (c): no python/perl invocation as a *command*.
        # Strip quoted strings first so a message/arg mention
        # (`git commit -m "add python support"`, `grep python file`) is not a false positive
        # (bug ec8c04c). Match only at true command position: start of the string, or after a
        # shell separator — never a bare mid-line whitespace word.
        # shellcheck disable=SC2001  # deliberate quote-strip for command-position matching
        unquoted="$(printf '%s' "$cmd" | sed -e 's/"[^"]*"//g' -e "s/'[^']*'//g")"
        interp_re='(^|&&|\|\||[;&|(`])[[:space:]]*(python3?|perl)([[:space:]]|$)'
        if printf '%s' "$unquoted" | grep -Eq "$interp_re"; then
            # shellcheck disable=SC2016
            deny 'Python/Perl are not used for scripting or ad-hoc terminal commands in this project. Mechanism scripting is bash-5 only (`#!/usr/bin/env bash` + the bash-5 guard preamble); JavaScript is harness-only. If an interpreter is genuinely required, request a governance/ exception. See references/bash/01-ScriptDevelopment.md § Bash-Only Mechanism-Scripting Mandate.'
        fi

        # Facet (d): never zsh / never stock macOS bash 3.2 / never bare `bash`.
        # Strip brew bash-5 absolute path so remaining "bash" tokens are bare/3.2.
        # shellcheck disable=SC2001  # deliberate global strip of the allowed interpreter path
        stripped="$(printf '%s' "$cmd" | sed 's|/opt/homebrew/bin/bash||g')"

        zsh_re='(^|[;&|(`]|[[:space:]])(/bin/zsh|zsh)([[:space:]]|$)'
        if printf '%s' "$cmd" | grep -Eq "$zsh_re"; then
            # shellcheck disable=SC2016
            deny 'zsh is forbidden for project mechanism and ad-hoc agent commands. The agent tool shell may start in zsh — re-enter brew bash 5 immediately (`/opt/homebrew/bin/bash -c '\''…'\''` or run a checked-in script directly, which re-execs itself under bash 5 via its guard preamble). See CLAUDE.md → Bash-5 only.'
        fi

        bin_bash_re='(^|[;&|(`]|[[:space:]])/bin/bash([[:space:]]|$)'
        if printf '%s' "$cmd" | grep -Eq "$bin_bash_re"; then
            # shellcheck disable=SC2016
            deny 'Stock macOS `/bin/bash` is 3.2 and is forbidden. Use `/opt/homebrew/bin/bash` (brew bash 5), or run a checked-in script directly — every one carries `#!/usr/bin/env bash` plus the bash-5 guard preamble and re-execs itself under bash 5. See CLAUDE.md → Bash-5 only.'
        fi

        bare_bash_re='(^|[;&|(`]|[[:space:]])bash([[:space:]]|$)'
        if printf '%s' "$stripped" | grep -Eq "$bare_bash_re"; then
            # shellcheck disable=SC2016
            deny 'Bare `bash` is forbidden (PATH may resolve to stock 3.2). Invoke `/opt/homebrew/bin/bash` explicitly, or run a checked-in script directly and let its bash-5 guard preamble re-exec it. See CLAUDE.md → Bash-5 only.'
        fi

        # bash-5-only builtins are unsafe in the raw tool shell (often zsh → empty array).
        mapfile_re='(^|[;&|(`]|[[:space:]])(mapfile|readarray)([[:space:]]|$)'
        if printf '%s' "$cmd" | grep -Eq "$mapfile_re"; then
            if ! printf '%s' "$cmd" | grep -Fq '/opt/homebrew/bin/bash'; then
                # shellcheck disable=SC2016
                deny '`mapfile`/`readarray` require brew bash 5. Do not run them in the raw agent tool shell (often zsh — silent empty array). Put the logic in a checked-in script (its `#!/usr/bin/env bash` + guard preamble guarantees bash 5) or wrap: `/opt/homebrew/bin/bash -c '\''…'\''`. See CLAUDE.md → Bash-5 only.'
            fi
        fi

        exit 0
        ;;
    *)
        exit 0
        ;;
esac
