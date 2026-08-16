#!/usr/bin/env bash
# when: you added or edited a .claude/workflows/*.workflow.yaml spec and must confirm it is
#   structurally valid and every expression in it is inside the closed grammar before committing;
#   the blocking validation gate git-commit and workflow-review both run (the YAML spec analog of
#   js-syntax-gate.sh, which gates the generated .js).
# usage: spec-gate.sh [file ...]   (no args → gate the staged .claude/workflows/*.workflow.yaml set)
# portability: any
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
# spec-gate.sh — blocking validation gate for workflow specs
# (.claude/workflows/*.workflow.yaml). Shared by git-commit (pre-commit) and the
# workflow-review skill.
#
# Unlike js-syntax-gate.sh, which can only ask "does it parse", this gate validates
# *meaning*: it shells out to `workflow-emit --validate`, which runs
#
#   1. YAML parse,
#   2. the lexical rule that a ${…} may not sit in a plain scalar,
#   3. the JSON Schema at schemas/workflow.json,
#   4. the closed expression grammar of HarnessRefactoring Rec H on every expression string,
#   5. resolution of every path against the step DAG (no forward or self references).
#
# Resource resolution is relative to this script, so the gate works unchanged in the
# working tree (.claude/scripts + .claude/WorkflowSpec + .claude/schemas) and from an
# installed pack (core/scripts + core/WorkflowSpec + core/schemas).
#
# Usage:
#   spec-gate.sh                  # gate the staged .claude/workflows/*.workflow.yaml set
#   spec-gate.sh <file> [file…]   # gate an explicit file list (for tests)
#
# Exit codes:
#   0  — every checked spec validates (or there is nothing to check)
#   1  — a spec failed validation, or the Swift toolchain needed to build the validator
#        is unavailable. Blocking, not degrade-to-advisory: an unvalidated spec is the
#        exact defect this format exists to prevent.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PKG_DIR="$SCRIPT_DIR/../WorkflowSpec"
SCHEMA="$SCRIPT_DIR/../schemas/workflow.json"

# Resolve the spec set: explicit args (tests, workflow-review), else the staged specs.
if [[ $# -gt 0 ]]; then
    specs=("$@")
else
    specs=()
    while IFS= read -r f; do
        specs+=("$f")
    done < <(git diff --cached --name-only --diff-filter=ACM |
        grep -E '^\.claude/workflows/.*\.workflow\.yaml$' || true)
fi

if [[ ${#specs[@]} -eq 0 ]]; then
    exit 0
fi

if [[ ! -f "$SCHEMA" ]]; then
    echo "Error: schema not found at $SCHEMA" >&2
    exit 1
fi
if [[ ! -f "$PKG_DIR/Package.swift" ]]; then
    echo "Error: WorkflowSpec package not found at $PKG_DIR" >&2
    exit 1
fi

# Prefer a built release binary; otherwise drive the package directly, which builds it on
# demand. Both forms take the same arguments, so the loop below does not care which won.
emit=("$PKG_DIR/.build/release/workflow-emit")
if [[ ! -x "${emit[0]}" ]]; then
    if ! command -v swift >/dev/null 2>&1; then
        echo "Error: swift not found — required to build the workflow spec validator" >&2
        exit 1
    fi
    emit=(swift run --quiet --package-path "$PKG_DIR" workflow-emit)
fi

rc=0
for f in "${specs[@]}"; do
    # A path may be listed but not present (a deletion in a staged set) — skip it.
    [[ -f "$f" ]] || continue
    if "${emit[@]}" --validate "$f" --schema "$SCHEMA"; then
        : # workflow-emit already printed the ok line.
    else
        # workflow-emit already printed its diagnostics to stderr.
        echo "FAIL: $f did not validate (workflow-emit --validate)" >&2
        rc=1
    fi
done
exit "$rc"
