#!/opt/homebrew/bin/bash
# when: a land operation (tag, push as bot, plan-tag-on-merge) must run under the
#   non-admin bot `gh` identity and then restore the previous active account.
# usage: with-bot-identity.sh [--bot LOGIN] -- <command> [args…]
# approved: yes
# with-bot-identity.sh — switch `gh` to the bot, run a command, always restore.
#
# assert-bot-identity.sh HALTs when the maintainer account is active. Operators
# often keep admin `gh` logged in. This wrapper:
#   1. Records the previous active github.com account (if any).
#   2. Switches to EXPECTED_BOT_LOGIN (default rvsrvs-reduced) when needed.
#   3. Runs the command.
#   4. On EXIT (success or failure) restores the previous account when it differed.
#
# Never leaves the shell session on the bot after the wrapped command returns.
set -euo pipefail

EXPECTED_BOT="${EXPECTED_BOT_LOGIN:-rvsrvs-reduced}"
BOT_LOGIN="$EXPECTED_BOT"

usage() {
    echo "Usage: with-bot-identity.sh [--bot LOGIN] -- <command> [args…]" >&2
    exit 2
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        --bot)
            BOT_LOGIN="${2:-}"
            [[ -n "$BOT_LOGIN" ]] || usage
            shift 2
            ;;
        --)
            shift
            break
            ;;
        -h | --help)
            usage
            ;;
        *)
            # Allow: with-bot-identity.sh cmd args  (implicit --)
            break
            ;;
    esac
done

[[ $# -gt 0 ]] || usage

command -v gh >/dev/null 2>&1 || {
    echo "Error: gh is not installed" >&2
    exit 1
}

PREV_LOGIN=""
if PREV_LOGIN="$(gh api user --jq .login 2>/dev/null)"; then
    :
else
    PREV_LOGIN=""
fi

RESTORE_NEEDED=false
if [[ -n "$PREV_LOGIN" && "$PREV_LOGIN" != "$BOT_LOGIN" ]]; then
    RESTORE_NEEDED=true
elif [[ -z "$PREV_LOGIN" ]]; then
    # Not authenticated as readable user — still try to switch to bot.
    RESTORE_NEEDED=false
fi

# shellcheck disable=SC2329 # invoked via EXIT trap
restore_identity() {
    local rc=$?
    if $RESTORE_NEEDED && [[ -n "$PREV_LOGIN" ]]; then
        gh auth switch --user "$PREV_LOGIN" >/dev/null 2>&1 || {
            echo "Warning: with-bot-identity: failed to restore gh user '$PREV_LOGIN' (was bot '$BOT_LOGIN')" >&2
        }
    fi
    return "$rc"
}
trap restore_identity EXIT

if [[ "$PREV_LOGIN" != "$BOT_LOGIN" ]]; then
    if ! gh auth switch --user "$BOT_LOGIN" >/dev/null 2>&1; then
        echo "Error: could not switch gh to bot '$BOT_LOGIN' (is it logged in? gh auth status)" >&2
        exit 1
    fi
fi

ACTIVE="$(gh api user --jq .login 2>/dev/null || true)"
if [[ "$ACTIVE" != "$BOT_LOGIN" ]]; then
    echo "Error: after switch, active gh user is '${ACTIVE:-none}', expected '$BOT_LOGIN'" >&2
    exit 1
fi

# Run the payload; EXIT trap restores identity and propagates status.
set +e
"$@"
rc=$?
set -e
exit "$rc"
