#!/opt/homebrew/bin/bash
# when: you added or edited a .claude/workflows/*.js file and must confirm it still parses before
#   committing (no JS linter understands the workflow dialect, so node --check is the gate); the
#   blocking parse gate git-commit and workflow-review both run.
# usage: js-syntax-gate.sh [file ...]   (no args → gate the staged .claude/workflows/*.js set)
# portability: any
# approved: yes
set -euo pipefail
# js-syntax-gate.sh — blocking parse gate for Workflow orchestration scripts
# (.claude/workflows/*.js). Shared by git-commit (pre-commit Step 6b) and the
# workflow-review skill.
#
# Workflow scripts are a bespoke dialect: a module-level `export const meta`
# header followed by an async-function body (top-level return/await plus
# harness-injected globals agent/parallel/pipeline/phase/log/args/budget). No
# off-the-shelf JS linter (biome, eslint) can parse that hybrid — an ESM parser
# rejects the top-level return, a script parser rejects the export. `node --check`
# accepts the files as-authored, so it is the parse gate.
#
# Usage:
#   js-syntax-gate.sh                 # gate the staged .claude/workflows/*.js set
#   js-syntax-gate.sh <file> [file…]  # gate an explicit file list (for tests)
#
# Exit codes:
#   0  — every checked file parses (or there is nothing to check)
#   1  — a file failed `node --check`, or node is unavailable. node is a required
#        dependency for the workflow gate (blocking, not degrade-to-advisory) —
#        see CLAUDE.md first-time setup.

REPO="$(git rev-parse --show-toplevel)"
cd "$REPO"

# Resolve the JS set: explicit args (tests), else the staged workflow scripts.
if [[ $# -gt 0 ]]; then
    js_files=("$@")
else
    js_files=()
    while IFS= read -r f; do
        js_files+=("$f")
    done < <(git diff --cached --name-only --diff-filter=ACM | grep -E '^\.claude/workflows/.*\.js$' || true)
fi

if [[ ${#js_files[@]} -eq 0 ]]; then
    exit 0
fi

if ! command -v node >/dev/null 2>&1; then
    echo "Error: node not found — required to gate Workflow scripts (brew install node)" >&2
    exit 1
fi

rc=0
for f in "${js_files[@]}"; do
    if node --check "$f"; then
        echo "ok: $f"
    else
        # node --check already printed the SyntaxError to stderr.
        echo "FAIL: $f did not parse (node --check)" >&2
        rc=1
    fi
done
exit "$rc"
