#!/usr/bin/env bash
# when: you are about to commit or push and want to run the CLI-runnable pre-flight subset
#   (butler check + examples + swiftformat + swiftlint + project rules) up front — the shared
#   gate git-commit and git-push both invoke — rather than re-deriving those checks by hand.
# usage: cli-preflight.sh   (runs butler-check + examples + format + lint + project-rules; no args)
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
# Example executables are read from README.md's "Example Executables"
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

# Collect staged Swift files in Sources/ and Tests/ once; used by butler and the project-rules linter.
# Scoped to staged files so existing violations in untouched files never block unrelated commits.
staged_swift_files=()
while IFS= read -r f; do
    staged_swift_files+=("$f")
done < <(/opt/homebrew/bin/bash "$REPO/.claude/scripts/staged-swift-files.sh")

# --- Syntax pre-screen: butler check (file-level, fast, no build required) ---
# butler check requires explicit file paths, not directories.
if command -v butler >/dev/null 2>&1; then
    if [[ ${#staged_swift_files[@]} -gt 0 ]]; then
        if ! butler check "${staged_swift_files[@]}" 2>&1; then
            echo "Error: butler check reported syntax errors" >&2
            exit 1
        fi
    fi
else
    echo "Should fix: butler not installed (brew install cocoanetics/tap/swiftbutler); syntax check skipped" >&2
fi

# --- Examples: each listed executable must run to a zero exit (public-API smoke) ---
# Read the bulleted targets under the "## Example Executables" heading in README.md.
readme_md="$REPO/README.md"
examples=()
if [[ -f "$readme_md" ]]; then
    while IFS= read -r line; do
        examples+=("$line")
    done < <(
        awk '
            /^##[[:space:]]+Example Executables/ { in_section = 1; next }
            in_section && /^##[[:space:]]/       { in_section = 0 }
            in_section && /^-[[:space:]]/ {
                gsub(/^-[[:space:]]+/, "")
                gsub(/`/, "")
                gsub(/[[:space:]]+$/, "")
                if (length($0) > 0) print $0
            }
        ' "$readme_md"
    )
fi

if [[ ${#examples[@]} -eq 0 ]]; then
    echo "cli-preflight: no example executables listed in README.md; skipping examples" >&2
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

# --- Project rules: AST-level enforcement of coding standards (no-Any, no-@escaping, etc.) ---
# Delegates to run-project-rules.sh so .lintignore filtering is applied consistently.
# staged_swift_files collected above; swift run not blocked (only swift build/test are);
# cached after first build so fast on repeat.
if [[ -f "$REPO/.claude/scripts/run-project-rules.sh" ]]; then
    if [[ ${#staged_swift_files[@]} -gt 0 ]]; then
        if ! /opt/homebrew/bin/bash "$REPO/.claude/scripts/run-project-rules.sh" "${staged_swift_files[@]}" 2>&1; then
            echo "Error: project-rules linter reported violations in staged files (see output above)" >&2
            exit 1
        fi
    fi
else
    echo "Should fix: run-project-rules.sh not found; project-rules check skipped" >&2
fi

# --- yq: fail-closed (Phase 7). ---
if ! command -v yq >/dev/null 2>&1; then
    echo "Error: yq not installed (brew install yq)" >&2
    exit 1
fi

exit 0
