#!/usr/bin/env bash
# preflight.sh — verify autonomous-run.md §6 is done. Exit 0 = launchable.
# Usage: preflight.sh <path-to-harness-run.env>
# Read-only except for creating $HR_WORK/state and $HR_WORK/census. Every failure names the §6 item.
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
set -uo pipefail

ENV_FILE="${1:-}"
FAILS=0
ok()   { printf '  ok   %s\n' "$*"; }
fail() { printf '  FAIL %s\n' "$*"; FAILS=$((FAILS + 1)); }
warn() { printf '  warn %s\n' "$*"; }

load_env() {
    [ -n "$ENV_FILE" ] && [ -f "$ENV_FILE" ] || { echo "usage: preflight.sh <harness-run.env>  (§6.4)"; exit 2; }
    set -a; # shellcheck disable=SC1090
    . "$ENV_FILE"; set +a
    for v in HR_REPO HR_WORK HR_GIT_BASE HR_BOT_NAME HR_BOT_EMAIL; do
        [ -n "${!v:-}" ] && ok "$v=${!v}" || fail "$v is empty in $ENV_FILE (§6.4)"
    done
    : "${HR_REPO_MONO:=harness}" "${HR_REPO_CORE:=harness-core}" "${HR_PFW_UPSTREAM:=$HOME/.pfw/skills}"
}

check_dirs() {
    echo "== dirs"
    [ -d "$HR_REPO/.claude/HarnessRefactoring/05-steps" ] && ok "plan found under HR_REPO" || fail "HR_REPO has no .claude/HarnessRefactoring/05-steps (§6.4)"
    case "$HR_WORK" in "$HR_REPO"*) fail "HR_WORK must be outside HR_REPO (§6.4)";; *) ok "HR_WORK is outside HR_REPO";; esac
    mkdir -p "$HR_WORK/state" "$HR_WORK/census" 2>/dev/null && ok "HR_WORK writable ($HR_WORK)" || fail "cannot create $HR_WORK/state (§6.4)"
    if [ -n "$(git -C "$HR_REPO" status --porcelain 2>/dev/null)" ]; then
        fail "HR_REPO has uncommitted changes — commit or stash first (§6.3)"
    else ok "HR_REPO is clean"; fi
}

check_tools() {
    echo "== tools (§6.3)"
    local t
    for t in claude grok gh git yq bats git-filter-repo node swift; do
        command -v "$t" >/dev/null 2>&1 && ok "$t → $(command -v "$t")" || fail "$t not on PATH"
    done
    [ -x /opt/homebrew/bin/bash ] && ok "bash 5 at /opt/homebrew/bin/bash ($(/opt/homebrew/bin/bash -c 'echo $BASH_VERSION'))" || fail "no /opt/homebrew/bin/bash"
    yq --version 2>/dev/null | grep -q mikefarah && ok "yq is mikefarah v4" || fail "yq is not mikefarah yq (brew install yq)"
    case ":$PATH:" in *":$HOME/.local/bin:"*) ok "~/.local/bin on PATH";; *) fail "~/.local/bin not on PATH — add 'export PATH=\"\$HOME/.local/bin:\$PATH\"' to ~/.zshrc (B0)";; esac
    local cv; cv=$(claude --version 2>/dev/null | awk '{print $1}')
    [ -n "$cv" ] && ok "claude $cv" || fail "claude --version failed"
    grok --version >/dev/null 2>&1 && ok "grok $(grok --version 2>/dev/null | head -1)" || fail "grok --version failed"
}

check_github() {
    echo "== bot account (§6.1)"
    local login
    login=$(gh api user --jq .login 2>/dev/null) && ok "gh active login: $login" || fail "gh not logged in (gh auth login --web, as the bot)"
    export GIT_TERMINAL_PROMPT=0
    if [ -n "${HR_BOT_SSH_KEY:-}" ]; then
        [ -r "$HR_BOT_SSH_KEY" ] && ok "bot SSH key readable: $HR_BOT_SSH_KEY" || fail "HR_BOT_SSH_KEY not readable: $HR_BOT_SSH_KEY (§6.1)"
        export GIT_SSH_COMMAND="ssh -F /dev/null -i $HR_BOT_SSH_KEY -o IdentitiesOnly=yes"
        local fp; fp=$(ssh-keygen -lf "$HR_BOT_SSH_KEY.pub" 2>/dev/null | awk '{print $2}')
        ssh-add -l 2>/dev/null | grep -q "$fp" && ok "bot key is loaded in ssh-agent ($fp)" \
            || fail "bot key is NOT in ssh-agent — it is passphrase-protected, so non-interactive git cannot use it. Run: ssh-add --apple-use-keychain $HR_BOT_SSH_KEY  (§6.1)"
        local who; who=$(ssh -F /dev/null -i "$HR_BOT_SSH_KEY" -o IdentitiesOnly=yes -o BatchMode=yes -T git@github.com 2>&1 | sed -n 's/^Hi \([^!]*\)!.*/\1/p')
        [ -n "$who" ] && ok "that key authenticates to GitHub as: $who" || fail "ssh with only the bot key failed (agent not loaded, or key not registered on GitHub) (§6.1)"
        [ -n "$who" ] && [ "$who" != "$HR_BOT_NAME" ] && warn "GitHub greets '$who', not HR_BOT_NAME='$HR_BOT_NAME' — the key is registered on that account; pushes are attributed to it"
    fi
    if [ -n "${HR_BOT_SIGNING_KEY:-}" ] && [ ! -r "$HR_BOT_SIGNING_KEY" ]; then fail "HR_BOT_SIGNING_KEY not readable (§6.1)"; fi
    local r url
    for r in "$HR_REPO_MONO" "$HR_REPO_CORE"; do
        url="$HR_GIT_BASE/$r.git"
        if git ls-remote "$url" >/dev/null 2>&1; then
            ok "git ls-remote $url (non-interactive, via ${GIT_SSH_COMMAND:-default credentials})"
            [ -z "$(git ls-remote --heads "$url" 2>/dev/null)" ] && ok "$r is empty (no branches) — first push will be clean" || warn "$r already has branches; B4 will push into it (must be fast-forward)"
        else fail "git ls-remote $url failed or prompted — repo missing, no access, or credentials not set up (§6.1)"; fi
        if gh api "repos/${HR_GITHUB_ORG:-ComputeCycles}/$r" --jq '.permissions.push' 2>/dev/null | grep -q true; then ok "gh: $login can push to $r"
        else warn "gh as $login cannot see $r (404) — add $login as a collaborator with Write (§6.1 step 2) so gh-based checks work; git over SSH is what B4–B10 actually use"; fi
    done
}

check_home() {
    echo "== ~/.claude and ~/.grok (§6.2)"
    local n; n=$(find "$HOME/.claude/skills" -maxdepth 1 -name 'pfw-*' -type l 2>/dev/null | wc -l | tr -d ' ')
    [ "$n" = 0 ] && ok "no pfw-* symlinks in ~/.claude/skills" || fail "$n pfw-* symlinks still in ~/.claude/skills — remove them (§6.2)"
    [ -d "$HR_PFW_UPSTREAM" ] && ok "vendor upstream present: $HR_PFW_UPSTREAM ($(ls "$HR_PFW_UPSTREAM" | wc -l | tr -d ' ') skills) — B11 will run" || warn "$HR_PFW_UPSTREAM absent — B11 will be skipped"
    [ -f "$HOME/.claude/plugins/installed_plugins.json" ] && ok "installed_plugins.json present" || warn "no installed_plugins.json yet"
    [ -f "$HOME/.grok/config.toml" ] && ok "~/.grok/config.toml present" || warn "~/.grok/config.toml absent — B7 creates the [plugins] table"
}

main() {
    load_env; check_dirs; check_tools; check_github; check_home
    echo
    if [ "$FAILS" = 0 ]; then echo "PREFLIGHT OK — launch per autonomous-run.md §7"; exit 0; fi
    echo "PREFLIGHT: $FAILS failure(s). Fix the §6 items named above and re-run."; exit 1
}
main "$@"
