#!/opt/homebrew/bin/bash
# when: you are about to commit or push and want to run the CLI-runnable pre-flight subset
#   (examples, swiftformat, swiftlint) up front — the shared gate git-commit and git-push both
#   invoke — rather than re-deriving those checks by hand.
# usage: cli-preflight.sh   (runs examples + format + lint; no args)
# approved: yes
set -euo pipefail
# cli-preflight.sh — the shared CLI-only pre-flight gate for git-commit and git-push.
#
# Extracted from the duplicated pre-flight prose in git-commit (Steps 3–5) and
# git-push (Step 6 sub-steps 3–5) (Plan 2.16 Phase 4). Behavior-preserving: it
# runs exactly the CLI-runnable subset both skills shared — examples, swiftformat,
# swiftlint — with the same pass/fail semantics.
#
# The MCP-backed build and test steps (BuildProject, RunAllTests) are the MCP
# disqualifier: bash cannot invoke them, so they stay as prose in each skill and
# are NOT part of this gate.
#
# Side effects: `swiftformat .` rewrites files in place (its documented mechanism).
# The gate does NOT stage, commit, or otherwise touch git — the caller owns that
# decision (git-commit re-stages reformatted files; git-push commits them). That
# keeps the gate report-only apart from swiftformat's own in-place rewrite.
#
# Example executables are read from .claude/PROJECT.md's "Example executables"
# section — one bulleted target per line. If the section is absent or empty, the
# examples step is skipped (matching the skills' portability note).
#
# Usage:
#   cli-preflight.sh                 # run examples + format + lint
#
# Exit codes:
#   0  — all CLI checks passed (or were skipped because a tool is unavailable)
#   1  — a blocking failure (example crashed, or swiftlint reported a violation)

REPO="$(git rev-parse --show-toplevel)"
cd "$REPO"

# --- Examples: each listed executable must run to a zero exit (public-API smoke) ---
# Read the bulleted targets under the "## Example executables" heading in PROJECT.md.
project_md="$REPO/.claude/PROJECT.md"
examples=()
if [[ -f "$project_md" ]]; then
    mapfile -t examples < <(
        awk '
            /^##[[:space:]]+Example executables/ { in_section = 1; next }
            in_section && /^##[[:space:]]/       { in_section = 0 }
            in_section && /^-[[:space:]]/ {
                gsub(/^-[[:space:]]+/, "")
                gsub(/`/, "")
                gsub(/[[:space:]]+$/, "")
                if (length($0) > 0) print $0
            }
        ' "$project_md"
    )
fi

if [[ ${#examples[@]} -eq 0 ]]; then
    echo "cli-preflight: no example executables listed in PROJECT.md; skipping examples" >&2
else
    for target in "${examples[@]}"; do
        if ! swift run "$target"; then
            echo "Error: example executable '$target' failed (non-zero exit)" >&2
            exit 1
        fi
    done
fi

# --- Format: swiftformat rewrites in place; the caller stages/commits the result ---
if command -v swiftformat >/dev/null 2>&1; then
    swiftformat .
else
    echo "Should fix: swiftformat not installed (brew install swiftformat); format step skipped" >&2
fi

# --- Lint: swiftlint must report zero violations ---
if command -v swiftlint >/dev/null 2>&1; then
    if ! swiftlint; then
        echo "Error: swiftlint reported violations" >&2
        exit 1
    fi
else
    echo "Should fix: swiftlint not installed (brew install swiftlint); lint step skipped" >&2
fi

exit 0
