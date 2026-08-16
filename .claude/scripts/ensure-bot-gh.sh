#!/usr/bin/env bash
# when: you need a sticky bot `gh` session (switch to rvsrvs-reduced and leave it active) plus
#   assert-bot-identity — prefer with-bot-identity.sh for land ops that must restore the previous
#   account (gh-pr-create / gh-pr-merge / tag-after-merge).
# usage: ensure-bot-gh.sh [--assert-only]
# portability: any
# approved: yes
#
# Sticky bot preflight (does NOT restore the previous gh account):
#
#   1. Read active `gh` login.
#   2. If login != EXPECTED_BOT (default rvsrvs-reduced) and not --assert-only:
#        run `gh auth switch --user <bot>`; on failure HALT with setup instructions.
#   3. Always run assert-bot-identity.sh (login + admin==false + repo-local SSH signing).
#
# Prefer `.claude/scripts/with-bot-identity.sh -- <cmd>` for create/tag/land so the operator
# session returns to the maintainer account. Use this script only when the session must stay
# on the bot. Never opens PRs, pushes, or merges.
#
# Exit codes:
#   0  — active identity is the non-admin bot and signing is configured
#   1  — switch failed, bot not available, or assert-bot-identity HALTed
#
# Env (same as assert-bot-identity.sh):
#   EXPECTED_BOT_LOGIN   default rvsrvs-reduced
#   BOT_IDENTITY_REPO    optional owner/name override
#   BOT_SIGNING_KEY      default ~/.ssh/rvsrvs-reduced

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

readonly PROG_NAME="ensure-bot-gh"
EXPECTED_BOT="${EXPECTED_BOT_LOGIN:-rvsrvs-reduced}"
ASSERT_ONLY=0

usage() {
	cat <<'EOF' >&2
usage: ensure-bot-gh.sh [--assert-only]

Ensure the active gh identity is the non-admin bot (switch if needed), then run
assert-bot-identity.sh. --assert-only skips gh auth switch (assert only).
EOF
}

fail() {
	echo "❌ HALT (${PROG_NAME}): $1" >&2
	exit 1
}

while [[ $# -gt 0 ]]; do
	case "$1" in
	--assert-only)
		ASSERT_ONLY=1
		shift
		;;
	-h | --help)
		usage
		exit 0
		;;
	*)
		echo "${PROG_NAME}: unknown argument: $1" >&2
		usage
		exit 1
		;;
	esac
done

command -v gh >/dev/null 2>&1 || fail "'gh' is not installed — cannot ensure bot identity."

# assert-bot-identity configures repo-local git signing — must run inside a git work tree.
git rev-parse --show-toplevel >/dev/null 2>&1 || fail "not inside a git repository."

# Sibling of this script (do not derive from git toplevel — fixtures and worktrees
# must resolve the shared gate even when .claude/ is not re-copied into a temp repo).
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ASSERT_BOT="${SCRIPT_DIR}/assert-bot-identity.sh"
[[ -f "$ASSERT_BOT" ]] || fail "assert-bot-identity.sh not found at ${ASSERT_BOT}."

LOGIN="$(gh api user --jq .login 2>/dev/null || true)"
[[ -n "$LOGIN" ]] || fail "could not read the active 'gh' identity ('gh api user' failed — not authenticated?)."

if [[ "$LOGIN" != "$EXPECTED_BOT" ]]; then
	if [[ "$ASSERT_ONLY" -eq 1 ]]; then
		fail "active 'gh' login is '${LOGIN}', not the bot '${EXPECTED_BOT}' (--assert-only; no switch attempted)."
	fi
	echo "${PROG_NAME}: active login is '${LOGIN}'; switching to '${EXPECTED_BOT}'..." >&2
	if ! gh auth switch --user "$EXPECTED_BOT" >/dev/null 2>&1; then
		fail "active 'gh' login is '${LOGIN}', not '${EXPECTED_BOT}', and 'gh auth switch --user ${EXPECTED_BOT}' failed. Store both accounts then: gh auth switch --user ${EXPECTED_BOT}  (or gh auth login as the bot). Confirm with: gh api user --jq .login"
	fi
	LOGIN="$(gh api user --jq .login 2>/dev/null || true)"
	[[ "$LOGIN" == "$EXPECTED_BOT" ]] ||
		fail "after switch, login is '${LOGIN:-<empty>}', expected '${EXPECTED_BOT}'."
	echo "${PROG_NAME}: switched active gh account to '${LOGIN}'." >&2
fi

# Identity + admin + repo-local signing: single source of truth.
exec /opt/homebrew/bin/bash "$ASSERT_BOT"
