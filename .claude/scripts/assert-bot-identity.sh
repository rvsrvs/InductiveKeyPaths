#!/opt/homebrew/bin/bash
# assert-bot-identity.sh — land-preflight identity + admin-bypass gate.
#
# The master-safe land model (plan 2026-07-29-scripted-master-safe-pr-landing-and-
# bot-commit-identity, D2) rests on Claude acting as a NON-ADMIN bot collaborator
# (`rvsrvs-reduced`) that cannot bypass the `master` branch ruleset. The `master`
# ruleset ("Linear History and PRs") is active, but a repo ADMIN can bypass it — so
# the identity itself is the security boundary, not attribution polish. This script
# is the mechanical proof that boundary holds: before ANY land operation it asserts
#
#   1. the active `gh` identity's login == the expected bot, AND
#   2. that identity's repo permission set reports  admin == false.
#
# If either fails it HALTs (exit 1) with a clear message. An admin identity is the
# specific failure the maintainer's "remove any master-bypass permission" directive
# forbids, so an admin login is reported as such even when the login matches the bot.
#
# ---------------------------------------------------------------------------
# Bot-identity SETUP (the git/`gh` config Phase 1 Steps 1–2 document — reproduce
# once the maintainer has created the bot account and provisioned its auth):
#
#   Human prerequisite (the maintainer performs these; Claude cannot):
#     1. Create the GitHub machine account `rvsrvs-reduced`.
#     2. Add it as a WRITE (not admin) collaborator on `rvsrvs/InductiveKeyPaths`.
#     3. Provision its auth (a token or SSH key) in this environment.
#
#   Repo-local commit identity (attributes COMMITS to the bot; never touch global):
#     git config --local user.name  "rvsrvs-reduced"
#     git config --local user.email "<uid>+rvsrvs-reduced@users.noreply.github.com"
#   The email is the account's GitHub-linked `<numeric-uid>+<login>@users.noreply.
#   github.com` noreply form (mirrors the maintainer's own `…@users.noreply.github.
#   com` address) so the commit links to the bot's GitHub profile. Read the uid once
#   the account exists:  gh api users/rvsrvs-reduced --jq .id  (run while the bot
#   credential is active), then substitute it for <uid>.
#
#   `gh`/PR identity (attributes PULL REQUESTS to the bot):
#     gh auth login       # authenticate the bot's token/SSH credential, OR
#     gh auth switch --user rvsrvs-reduced   # if both identities are stored
#   Confirm the active identity with:  gh api user --jq .login  (== rvsrvs-reduced).
#
# Until that human prerequisite is satisfied this preflight HALTs — which is the
# intended gate: no land op runs under the maintainer's admin identity.
# ---------------------------------------------------------------------------
set -euo pipefail

# The expected bot login. Overridable via env for the bats fixtures and for any
# future rename, but defaults to the plan's canonical bot name.
EXPECTED_BOT="${EXPECTED_BOT_LOGIN:-rvsrvs-reduced}"

# Resolve the repo slug (owner/name) so the permission probe targets the right repo.
# `gh repo view` reads it from the configured remote; overridable for the fixtures.
REPO_SLUG="${BOT_IDENTITY_REPO:-}"

fail() {
    echo "❌ HALT: $1" >&2
    echo "   The master-safe land requires the non-admin bot identity (see" >&2
    echo "   .claude/scripts/assert-bot-identity.sh header for the git/gh setup)." >&2
    echo "   Stop and await instructions — do not land under an admin identity." >&2
    exit 1
}

command -v gh >/dev/null 2>&1 || fail "'gh' is not installed — cannot verify the land identity."

LOGIN="$(gh api user --jq .login 2>/dev/null || true)"
[[ -z "$LOGIN" ]] && fail "could not read the active 'gh' identity ('gh api user' failed — not authenticated?)."

if [[ -z "$REPO_SLUG" ]]; then
    REPO_SLUG="$(gh repo view --json nameWithOwner --jq .nameWithOwner 2>/dev/null || true)"
fi
[[ -z "$REPO_SLUG" ]] && fail "could not resolve the repository slug ('gh repo view' failed)."

ADMIN="$(gh api "repos/${REPO_SLUG}" --jq '.permissions.admin' 2>/dev/null || true)"
[[ -z "$ADMIN" ]] && fail "could not read repo permissions for '${REPO_SLUG}' (active login: '${LOGIN}')."

if [[ "$LOGIN" != "$EXPECTED_BOT" ]]; then
    fail "active 'gh' login is '${LOGIN}', not the bot '${EXPECTED_BOT}' — land ops must run as the bot."
fi

if [[ "$ADMIN" == "true" ]]; then
    fail "'${LOGIN}' has admin on '${REPO_SLUG}' (permissions.admin == true) — an admin can bypass the master ruleset."
fi

echo "✅ Land identity verified: '${LOGIN}' on '${REPO_SLUG}' (admin == ${ADMIN}). Safe to land."
exit 0
