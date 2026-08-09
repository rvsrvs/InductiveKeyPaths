#!/opt/homebrew/bin/bash
# when: session-audit Step 4 — check all scripts and workflow files modified since branch
#   divergence for language-policy violations (wrong shebang, banned interpreter, wrong
#   workflow extension). Delegates shebang/interpreter checking to check-scripting-language-policy.sh
#   and adds the workflow-extension check that the policy script does not cover.
# usage: session-language-compliance.sh
# approved: yes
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
