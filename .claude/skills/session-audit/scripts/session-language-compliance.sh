#!/usr/bin/env bash
# when: session-audit Step 4 — check all scripts and workflow files modified since branch
#   divergence for language-policy violations (wrong shebang, banned interpreter, wrong
#   workflow extension). Delegates shebang/interpreter checking to check-scripting-language-policy.sh
#   and adds the workflow-extension check that the policy script does not cover.
# usage: session-language-compliance.sh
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

REPO=$(git rev-parse --show-toplevel)
BASE=$(git merge-base HEAD origin/master 2>/dev/null || echo "HEAD~1")

echo "=== LANGUAGE COMPLIANCE ==="

diff_files=()
while IFS= read -r f; do
	[[ -f "$REPO/$f" ]] || continue
	diff_files+=("$REPO/$f")
done < <(git diff --name-only --diff-filter=ACM "$BASE" HEAD)

if [[ ${#diff_files[@]} -eq 0 ]]; then
	echo "(no files modified since branch divergence)"
else
	/opt/homebrew/bin/bash "$REPO/.claude/scripts/check-scripting-language-policy.sh" \
		"${diff_files[@]}" 2>&1 || true
	# Workflow extension check (must be .js or .ts): not covered by the policy script
	git diff --name-only --diff-filter=ACM "$BASE" HEAD \
		| grep '\.claude/workflows/' \
		| grep -vE '\.(js|ts)$' \
		| while IFS= read -r f; do printf 'WORKFLOW_LANG_VIOLATION\t%s\n' "$f"; done
	# Grok workflow extension check (must be .rhai, .js, or .ts)
	git diff --name-only --diff-filter=ACM "$BASE" HEAD \
		| grep '\.grok/workflows/' \
		| grep -vE '\.(rhai|js|ts)$' \
		| while IFS= read -r f; do printf 'WORKFLOW_LANG_VIOLATION\t%s\n' "$f"; done
fi

echo "=== END LANGUAGE COMPLIANCE ==="
