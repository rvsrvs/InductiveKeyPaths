#!/opt/homebrew/bin/bash
# git-bot-config.sh — set the bot's identity, SSH key and signing as REPO-LOCAL git config.
# Usage: git-bot-config.sh <repo-dir>    (reads HR_BOT_* from the environment; source harness-run.env first)
set -euo pipefail
repo="${1:?usage: git-bot-config.sh <repo-dir>}"
: "${HR_BOT_NAME:?}" "${HR_BOT_EMAIL:?}"
git -C "$repo" config user.name  "$HR_BOT_NAME"
git -C "$repo" config user.email "$HR_BOT_EMAIL"
if [ -n "${HR_BOT_SSH_KEY:-}" ]; then
    # -F /dev/null: ignore ~/.ssh/config (its IdentityFile for github.com would be offered first);
    # IdentitiesOnly: offer only this key. The key may be passphrase-protected — it must be in ssh-agent.
    git -C "$repo" config core.sshCommand "ssh -F /dev/null -i $HR_BOT_SSH_KEY -o IdentitiesOnly=yes"
fi
if [ -n "${HR_BOT_SIGNING_KEY:-}" ]; then
    git -C "$repo" config gpg.format ssh
    git -C "$repo" config user.signingkey "$HR_BOT_SIGNING_KEY"
    git -C "$repo" config commit.gpgsign true
    git -C "$repo" config tag.gpgsign true
fi
echo "bot config set in $repo:"; git -C "$repo" config --local --list | grep -E '^(user\.|core\.sshCommand|gpg\.|commit\.gpgsign|tag\.gpgsign)'
