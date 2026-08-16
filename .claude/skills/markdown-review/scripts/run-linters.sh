#!/usr/bin/env bash
# run-linters.sh — deterministic markdown structure + prose lint.
#
# Resolves target files (explicit args, else the staged .md set), then runs the
# two deterministic linters that back markdown-review Steps 1-2:
#   - markdownlint-cli2 : structure (--fix in place, then verify)
#   - vale              : prose (canonical terminology, ambiguity, density)
#
# Exit non-zero when markdownlint violations remain or vale reports any
# error-level finding. vale warnings/suggestions are printed but do not fail the
# run — errors-only blocking keeps the gate strict without punishing advisory
# prose. The judgment checks (link resolution, LLM prose pass) stay in the
# skill body.
#
# Usage:
#   run-linters.sh [FILE.md ...]   # lint explicit files
#   run-linters.sh                 # default: staged .md files (ACM)
#
# Note: markdownlint-cli2's ".worktrees/**" ignore only matches when scanning
# from the repo root (worktrees appear as .worktrees/<name>/...); it does NOT
# ignore files linted from within a worktree (their paths start .claude/...,
# plans/..., etc.), so this runner lints normally inside a worktree.
#
# CALLER CAVEAT (CLAUDE.md hard rule — repeated corruption vector): the Claude
# Bash tool runs in zsh, which has no `mapfile`/`readarray`. Building this
# runner's argument list with `mapfile -t files < <(...)` in a raw Bash-tool
# call silently yields an EMPTY array (no error); a following
# `run-linters.sh "${files[@]}"` then expands to zero args, drops to the staged
# fallback, and — absent the guards below — could feed a repo-wide `--fix`. Any
# caller MUST build the list with `while IFS= read -r f; do files+=("$f"); done`
# (or invoke a bash-5 script), never `mapfile`, in a raw Bash-tool command.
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

REPO=$(git rev-parse --show-toplevel)
cd "$REPO"

# --- resolve target files -----------------------------------------------------
files=()
if [[ $# -gt 0 ]]; then
    files=("$@")
else
    while IFS= read -r f; do
        [[ -n "$f" ]] && files+=("$f")
    done < <(git diff --cached --name-only --diff-filter=ACM | grep '\.md$' || true)
fi

if [[ ${#files[@]} -eq 0 ]]; then
    echo "No markdown files to lint."
    exit 0
fi

status=0

# --- markdownlint (structure) -------------------------------------------------
# Belt-and-suspenders: the early guard (above) already exits on an empty list,
# so `files` is non-empty here. Re-assert it at the mutating `--fix` call site
# regardless, so a future refactor that drops or bypasses the early guard cannot
# silently reintroduce a repo-wide-glob `--fix` from an empty expansion.
if command -v markdownlint-cli2 >/dev/null 2>&1 && [[ ${#files[@]} -gt 0 ]]; then
    markdownlint-cli2 --fix "${files[@]}" >/dev/null 2>&1 || true
    if ! markdownlint-cli2 "${files[@]}"; then
        echo "markdownlint: violations remain (above)" >&2
        status=1
    fi
elif ! command -v markdownlint-cli2 >/dev/null 2>&1; then
    echo "markdownlint-cli2 not installed (brew install markdownlint-cli2) — skipping structure lint" >&2
fi

# --- vale (prose) -------------------------------------------------------------
if command -v vale >/dev/null 2>&1; then
    # Human-readable output for the reviewer (all levels).
    vale "${files[@]}" || true
    # Blocking decision: errors only. Capture JSON separately from vale's exit
    # code — vale exits non-zero precisely when it finds errors, so piping it
    # straight into jq under `set -o pipefail` would mask the count.
    if command -v jq >/dev/null 2>&1; then
        json=$(vale --output=JSON "${files[@]}" 2>/dev/null || true)
        errors=$(printf '%s' "$json" |
            jq '[.[][] | select(.Severity == "error")] | length' 2>/dev/null || echo 0)
        if [[ "${errors:-0}" -gt 0 ]]; then
            echo "vale: $errors error-level finding(s) — must fix" >&2
            status=1
        fi
    else
        echo "jq not installed (brew install jq) — cannot isolate vale errors; treating any finding as advisory" >&2
    fi
else
    echo "vale not installed (brew install vale) — skipping prose lint" >&2
fi

exit "$status"
