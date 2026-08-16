#!/usr/bin/env bash
# when: run a full-vault markdown lint health check (structure + prose) outside per-commit gates
# usage: markdown-lint-all.sh [vault_root]
# approved: yes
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
# Full-pass markdown lint over the whole wiki vault.
#
# Runs under brew-supplied bash 5 (/opt/homebrew/bin/bash) — the project standard.
# Stock macOS /bin/bash is 3.2 and lacks mapfile/readarray and other bash-5 builtins.
#
# REPORT-ONLY: never runs markdownlint --fix and never stages. It surfaces the
# structural + prose backlog across content that per-ingest / per-commit gates
# (which only see changed files) do not touch. Use it as a health check.
#
# Two tools, two surfaces (mirrors the git-commit markdown gate):
#   - markdownlint-cli2 : structure over all pages incl. skill docs (respects the
#     ignore globs in .markdownlint-cli2.jsonc — .obsidian/, .grok/, .git/).
#   - vale (error-level) : prose over .claude/skills/** only, matching .vale.ini
#     (content pages are intentionally vale-ungated).
#
# Usage (from vault root, or pass the vault root as the first argument):
#   markdown-lint-all.sh [VAULT_ROOT]
#
# Exit codes:
#   0 — clean (or tools unavailable, which degrades to an advisory)
#   1 — at least one markdownlint violation or vale error-level finding
#
# Belt-and-suspenders: a while-read loop instead of `mapfile` so the script is
# correct even if it is accidentally invoked via stock /bin/bash (3.2).

ROOT="${1:-$(git rev-parse --show-toplevel)}"
cd "$ROOT"

fail=0

# --- Structure: markdownlint over all content (no --fix, report-only) ---
if command -v markdownlint-cli2 >/dev/null 2>&1; then
  echo "== markdownlint-cli2 (structure, all content) =="
  # The '**/*.md' glob plus .markdownlint-cli2.jsonc ignores scopes this to
  # content + skill/root pages and excludes .obsidian/, .grok/, .git/.
  if ! markdownlint-cli2 "**/*.md"; then
    fail=1
  fi
else
  echo "Should fix: markdownlint-cli2 not installed (brew install markdownlint-cli2); structure pass skipped" >&2
fi

# --- Prose: vale error-level over the skills tree (where .vale.ini has rules) ---
if command -v vale >/dev/null 2>&1 && command -v jq >/dev/null 2>&1; then
  echo "== vale (prose, .claude/skills/**) =="
  skill_md=()
  while IFS= read -r f; do
    [ -n "$f" ] && skill_md+=("$f")
  done < <(find .claude/skills -name '*.md' -type f 2>/dev/null | sort)
  if [ "${#skill_md[@]}" -gt 0 ]; then
    json="$(vale --output=JSON "${skill_md[@]}" 2>/dev/null || true)"
    errors="$(printf '%s' "$json" | jq '[.[][] | select(.Severity == "error")] | length' 2>/dev/null || echo 0)"
    if [ "${errors:-0}" -gt 0 ]; then
      vale "${skill_md[@]}" || true
      echo "vale: $errors error-level finding(s)" >&2
      fail=1
    fi
  fi
else
  echo "Should fix: vale or jq not installed (brew install vale jq); prose pass skipped" >&2
fi

if [ "$fail" -eq 0 ]; then
  echo "markdown-lint-all: clean"
fi
exit "$fail"
