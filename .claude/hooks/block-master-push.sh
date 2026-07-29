#!/opt/homebrew/bin/bash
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
    # shellcheck disable=SC2016  # backticks here are literal Markdown in the deny
    # reason string, not command substitution; single quotes are intentional.
    reason='Pushing to `master` is blocked in this project. Claude/the bot must never push to `master` and never merge — only the maintainer merges. After a merge the bot pushes only the annotated tag ref (refs/tags/*), never a branch. See CLAUDE.md and the scripted-master-safe-pr-landing design spec.'
    jq -cn --arg r "$reason" \
        '{hookSpecificOutput: {hookEventName: "PreToolUse", permissionDecision: "deny", permissionDecisionReason: $r}}'
    exit 0
fi

exit 0
