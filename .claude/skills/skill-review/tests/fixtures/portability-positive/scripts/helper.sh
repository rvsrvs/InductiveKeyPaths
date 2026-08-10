#!/opt/homebrew/bin/bash
# Fixture: correct pattern — own-resource via BASH_SOURCE
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/util.sh"
