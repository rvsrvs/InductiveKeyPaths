#!/usr/bin/env bash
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
# markdown-gate.sh — the deterministic markdown gate for git-commit Step 10.
#
# Extracted from git-commit SKILL.md's inline markdownlint + vale bash (Plan 2.16
# Phase 2). Behavior-preserving: the exit-code semantics are byte-for-byte those
# the inline prose had.
#
#   structure sub-step: markdownlint-cli2 --fix on staged markdown, re-stage the
#     repaired files, then a final markdownlint-cli2 that must exit 0 — remaining
#     violations block the commit (fail-closed).
#   prose sub-step:     vale error-only. Only error-level findings (Terminology,
#     AmbiguousRefs) block; warnings and suggestions are advisory.
#
# Missing tools degrade gracefully (Should-fix advisory, non-blocking), matching
# the inline prose exactly.
#
# Usage:
#   markdown-gate.sh                 # gate the staged markdown set (default)
#   markdown-gate.sh <file> [file…]  # gate an explicit file list (for tests)
#
# Exit codes:
#   0  — gate passed (or no markdown to check, or tools unavailable)
#   1  — a blocking violation (unfixable markdownlint, or a vale error-level finding)

REPO="$(git rev-parse --show-toplevel)"
cd "$REPO"

# Resolve the markdown set: explicit args, else the staged ACM markdown files.
if [[ $# -gt 0 ]]; then
    md_files=("$@")
else
    mapfile -t md_files < <(git diff --cached --name-only --diff-filter=ACM | grep '\.md$' || true)
fi

if [[ ${#md_files[@]} -eq 0 ]]; then
    exit 0
fi

# --- Step 8: markdownlint structure gate (auto-fix + re-stage + fail-closed) ---
if command -v markdownlint-cli2 >/dev/null 2>&1; then
    markdownlint-cli2 --fix "${md_files[@]}" # auto-repairs style issues in place
    # Re-stage only files that are tracked in the index (skip ad-hoc test fixtures).
    for f in "${md_files[@]}"; do
        if git ls-files --error-unmatch "$f" >/dev/null 2>&1; then
            git add "$f"
        fi
    done
    markdownlint-cli2 "${md_files[@]}" # must exit 0 — remaining violations block
else
    echo "Should fix: markdownlint-cli2 not installed (brew install markdownlint-cli2); markdown structure gate skipped" >&2
fi

# --- Step 9: vale prose gate (error-level findings only) ---
if command -v vale >/dev/null 2>&1 && command -v jq >/dev/null 2>&1; then
    json="$(vale --output=JSON "${md_files[@]}" 2>/dev/null || true)" # vale exits non-zero on errors
    errors="$(printf '%s' "$json" | jq '[.[][] | select(.Severity == "error")] | length' 2>/dev/null || echo 0)"
    if [[ "${errors:-0}" -gt 0 ]]; then
        vale "${md_files[@]}" # print findings for the report
        echo "vale: $errors error-level finding(s) block the commit" >&2
        exit 1
    fi
else
    echo "Should fix: vale or jq not installed (brew install vale jq); prose gate skipped" >&2
fi

exit 0
