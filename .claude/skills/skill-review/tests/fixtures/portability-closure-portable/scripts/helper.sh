#!/opt/homebrew/bin/bash
# Fixture: closure test — this bundled script calls a shared script that lacks portability: any
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CLAUDE_SCRIPTS="${CLAUDE_CONFIG_DIR:-$HOME/.claude}/scripts"
bash "${CLAUDE_SCRIPTS}/portability-closure-script.sh"
