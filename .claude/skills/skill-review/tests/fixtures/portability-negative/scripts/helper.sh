#!/opt/homebrew/bin/bash
# Fixture: anti-pattern — own-resource via git rev-parse toplevel
REPO=$(git rev-parse --show-toplevel)
source "${REPO}/.claude/skills/portability-negative/scripts/util.sh"
