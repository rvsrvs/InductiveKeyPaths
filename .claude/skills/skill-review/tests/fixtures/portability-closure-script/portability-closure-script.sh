#!/opt/homebrew/bin/bash
# Fixture: project-bound shared script (no '# portability: any' declaration)
# This script uses a project-bound pattern and intentionally lacks the portability declaration.
REPO=$(git rev-parse --show-toplevel)
echo "repo: ${REPO}"
