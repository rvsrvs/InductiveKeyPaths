#!/opt/homebrew/bin/bash
set -euo pipefail
# run-tests.sh — test entrypoint for the .claude/workflows/ subtree.
#
# SKELETON (git-bug f38d50b — the workflow-testing follow-on plan). Today this
# runner exercises the one workflow test that exists: the blocking parse gate
# (node --check) over every shipped workflow. The future plan fills in logic and
# coverage suites (pure route-helper unit tests, route-contract fixtures) — this
# file is their entrypoint so the wiring (git-commit / CI) does not move later.
#
# Usage: ./run-tests.sh

REPO="$(git rev-parse --show-toplevel)"

echo "== workflow parse gate (node --check over all workflows) =="
bash "$REPO/.claude/scripts/js-syntax-gate.sh" "$REPO"/.claude/workflows/*.js

# TODO(workflow-testing plan): logic + coverage suites go here — see the
# follow-on plan bug. Until then this runner is parse-gate only.
echo "== logic/coverage suites: pending (tracked by the workflow-testing plan) =="
