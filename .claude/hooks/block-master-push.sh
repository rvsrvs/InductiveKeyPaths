#!/usr/bin/env bash
# block-master-push.sh — Claude Code PreToolUse(Bash) guardrail.
#
# Denies any `git push` whose refspec resolves to `master`. Claude/the bot must
# never push to `master` — only the maintainer merges, and the bot pushes only an
# annotated tag ref post-merge (which targets refs/tags/*, not refs/heads/master).
# This is defense-in-depth: a companion to the non-admin bot identity and the
# narrowed push allow-list (design spec §B; plan Phase 2, D3). Reads the hook
# payload on stdin and, on a match, emits a PreToolUse "deny" decision on stdout;
# otherwise exits 0 (no opinion — the normal permission flow proceeds).
#
# Modeled on block-raw-build.sh. Unattended, no exceptions.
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

# Only opine on `git push` invocations (command start or after a shell separator),
# not a mere mention of "push" or "master" in some other command.
push_re='(^|[;&|(`]|[[:space:]])git[[:space:]]+push([[:space:]]|$)'
printf '%s' "$cmd" | grep -Eq "$push_re" || exit 0

# Match any refspec whose destination is `master`. Covers the forms the plan names:
#   git push origin master
#   git push origin HEAD:master
#   git push origin :master                 (delete — still a master ref write)
#   git push origin refs/heads/master
#   git push origin <src>:refs/heads/master
# with any --force / -f / --force-with-lease variant (those are just flags — the
# refspec match below is what decides). A `master` token is a destination only when
# it is a bare push target or the right-hand side of a `:` refspec; a branch merely
# named "master-safe" or a path containing "master" is not matched.
master_re='(^|[[:space:]:])(refs/heads/)?master([[:space:]]|$)'
if printf '%s' "$cmd" | grep -Eq "$master_re"; then
    # Wiki publish uses `git push origin HEAD:master` against the SEPARATE GitHub wiki
    # remote (*.wiki.git), not the code repo (bug 61253e3). Resolve the push remote's URL
    # and allow only when it is clearly a wiki remote; fail closed for the code repo and
    # when the remote cannot be resolved. Tests may inject BLOCK_MASTER_PUSH_REMOTE_URL.
    # This hook is brew bash-5 only (`#!/opt/homebrew/bin/bash`); tests must invoke it
    # with /opt/homebrew/bin/bash, never bare bash / 3.2.
    remote_name="origin"
    # `git push [options] <remote> <refspec…>` — first non-option token after `push`.
    # shellcheck disable=SC2206  # deliberate word-split of the Bash command text
    tokens=($cmd)
    saw_push=0
    for tok in "${tokens[@]}"; do
        if [[ $saw_push -eq 0 ]]; then
            [[ "$tok" == "push" ]] && saw_push=1
            continue
        fi
        case "$tok" in
            -*) continue ;;
            *)
                remote_name="$tok"
                break
                ;;
        esac
    done
    remote_url="${BLOCK_MASTER_PUSH_REMOTE_URL:-}"
    if [[ -z "$remote_url" ]]; then
        remote_url="$(git remote get-url "$remote_name" 2>/dev/null || true)"
    fi
    # GitHub project wiki remotes end in `.wiki` or `.wiki.git`.
    if printf '%s' "$remote_url" | grep -Eq '\.wiki(\.git)?/?$'; then
        exit 0
    fi

    # shellcheck disable=SC2016  # backticks here are literal Markdown in the deny
    # reason string, not command substitution; single quotes are intentional.
    reason='Pushing to `master` is blocked in this project. Claude/the bot must never push to `master` and never merge — only the maintainer merges. After a merge the bot pushes only the annotated tag ref (refs/tags/*), never a branch. (Wiki remotes ending in `.wiki` / `.wiki.git` are allowed — see wiki-maintenance push-wiki.sh.) See CLAUDE.md and the scripted-master-safe-pr-landing design spec.'
    jq -cn --arg r "$reason" \
        '{hookSpecificOutput: {hookEventName: "PreToolUse", permissionDecision: "deny", permissionDecisionReason: $r}}'
    exit 0
fi

exit 0
