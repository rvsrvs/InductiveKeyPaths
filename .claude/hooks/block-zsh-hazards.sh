#!/usr/bin/env bash
# block-zsh-hazards.sh — Claude Code PreToolUse(Bash) guardrail.
#
# The Claude `Bash` tool executes raw commands in zsh, not the brew bash-5 every
# project script assumes. zsh-hazardous bash-isms then mis-run *silently*:
#   - `mapfile`/`readarray` do not exist in zsh → the target array stays EMPTY
#     with no error, and a following `tool "${arr[@]}"` runs unscoped — a
#     repo-wide `--fix`/`rm`/`--restore` over the whole tree (bug ea4be97).
#   - `status=` / `path=` assign to zsh read-only specials → the assignment
#     aborts the surrounding loop/pipeline.
# The tool's shell cannot be changed from inside the repo, so this hook is the
# only enforcement point. It denies a NARROW, high-signal set of hazardous
# constructs in raw commands and points at the remedy (put the logic in a
# `#!/opt/homebrew/bin/bash` script, or wrap in `/opt/homebrew/bin/bash -c`).
#
# Reads the hook payload on stdin and, on a match, emits a PreToolUse "deny"
# decision on stdout; otherwise exits 0 (no opinion — the normal permission flow
# proceeds). Modeled on block-master-push.sh. Unattended, fail-closed but bounded.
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

# Extract the Bash command; empty for non-Bash tools (then we have no opinion).
cmd="$(printf '%s' "$input" | jq -r '.tool_input.command // ""')"
[[ -z "$cmd" ]] && exit 0

# deny <reason> — emit the PreToolUse deny decision and exit.
deny() {
    jq -cn --arg r "$1" \
        '{hookSpecificOutput: {hookEventName: "PreToolUse", permissionDecision: "deny", permissionDecisionReason: $r}}'
    exit 0
}

# shellcheck disable=SC2016  # backticks/`$…` here are literal Markdown in the deny
# reason string, not shell expansion; single quotes are intentional.
remedy='Put array/loop logic in a `#!/opt/homebrew/bin/bash` script, or wrap the command in `/opt/homebrew/bin/bash -c '"'"'…'"'"'`. See CLAUDE.md → Bash-5 block.'

# 1. `mapfile` / `readarray` invoked as a command (line start or after a shell
#    separator) — absent in zsh, silently yields an empty array.
mapfile_re='(^|[;&|(`]|[[:space:]])(mapfile|readarray)([[:space:]]|$)'
if printf '%s' "$cmd" | grep -Eq "$mapfile_re"; then
    deny "zsh has no \`mapfile\`/\`readarray\`; in the tool shell it silently yields an EMPTY array, then a following \`\"\${arr[@]}\"\` expansion runs unscoped (repo-wide --fix/rm). $remedy"
fi

# 2. Assignment to the zsh read-only specials `status` / `path` (assignment form
#    only — a bare `status` word, e.g. `git status`, is not a match). The name
#    must be at a command/assignment boundary and immediately followed by `=`.
readonly_re='(^|[;&|(`]|[[:space:]])(status|path)='
if printf '%s' "$cmd" | grep -Eq "$readonly_re"; then
    deny "\`status\`/\`path\` are read-only specials in zsh; assigning them aborts the surrounding loop/pipeline in the tool shell. Rename the variable, or $remedy"
fi

# 3. An array expansion `"${arr[@]}"` adjacent to (piped into or an argument of) a
#    mutating command (`--fix`, `rm`, `--restore`). Under zsh an unset array from a
#    failed `mapfile` expands to nothing, so the mutating command runs over the
#    whole tree. Deny unless the same command first guards a non-empty array
#    (`[[ ${#... -gt 0 ]]` / `-ne 0`), which is the sanctioned safe form.
array_expand_re='\$\{[A-Za-z_][A-Za-z0-9_]*\[@\]\}'
mutate_re='(--fix|--restore|(^|[;&|(`]|[[:space:]])rm([[:space:]]|$))'
guard_re='\$\{#[A-Za-z_][A-Za-z0-9_]*\[@\]\}[[:space:]]*(-gt|-ne)'
if printf '%s' "$cmd" | grep -Eq "$array_expand_re" &&
    printf '%s' "$cmd" | grep -Eq "$mutate_re" &&
    ! printf '%s' "$cmd" | grep -Eq "$guard_re"; then
    deny "An array expansion piped/adjacent to a mutating command (--fix/rm/--restore) with no non-empty guard: under zsh an empty array runs the mutation over the whole tree. Guard with \`[[ \${#arr[@]} -gt 0 ]]\` first, or $remedy"
fi

exit 0
