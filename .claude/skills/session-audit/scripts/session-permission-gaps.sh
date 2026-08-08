#!/opt/homebrew/bin/bash
# when: session-audit Step 1 — list Bash commands and MCP tool calls from the current session
#   transcript, frequency-sorted, alongside the settings.json allowlist, so the audit agent
#   can identify un-allowlisted patterns as SCRIPT_CANDIDATE or ALLOWLIST_CANDIDATE.
# usage: session-permission-gaps.sh --transcript <path>
# approved: yes
set -euo pipefail

TRANSCRIPT=""
while [[ $# -gt 0 ]]; do
	case "$1" in
	--transcript) TRANSCRIPT="$2"; shift 2 ;;
	*) echo "Unknown option: $1" >&2; exit 1 ;;
	esac
done

if [[ -z "$TRANSCRIPT" || ! -f "$TRANSCRIPT" ]]; then
	echo "ERROR: --transcript <path> required and must exist" >&2
	exit 1
fi

if ! command -v jq >/dev/null 2>&1; then
	echo "ERROR: jq required (brew install jq)" >&2
	exit 1
fi

REPO=$(git rev-parse --show-toplevel)
SETTINGS="$REPO/.claude/settings.json"

echo "=== PERMISSION GAPS ==="
echo "--- Allowlist (settings.json) ---"
jq -r '(.permissions.allow // []) | .[]' "$SETTINGS" 2>/dev/null \
	|| echo "(none — settings.json not found)"
echo ""
echo "--- Bash commands this session (frequency sorted, first line only) ---"
jq -r '
  select(.message? != null and .message.role? == "assistant") |
  .message.content[]? |
  select(.type? == "tool_use" and .name? == "Bash") |
  (.input.command // "") | split("\n")[0] | ltrimstr(" ")
' "$TRANSCRIPT" 2>/dev/null | sort | uniq -c | sort -rn | head -50
echo ""
echo "--- MCP tool calls this session (frequency sorted) ---"
jq -r '
  select(.message? != null and .message.role? == "assistant") |
  .message.content[]? |
  select(.type? == "tool_use" and (.name? | startswith("mcp__"))) |
  .name
' "$TRANSCRIPT" 2>/dev/null | sort | uniq -c | sort -rn | head -20
echo "=== END PERMISSION GAPS ==="
