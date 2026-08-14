#!/opt/homebrew/bin/bash
# when: after editing any .grok/workflows/*.rhai — structural contract suite
# usage: run-tests.sh
# portability: any
# approved: yes
set -euo pipefail
# Rhai workflow source-contract runner (mirror of .claude/workflows/tests/run-tests.sh).
# Asserts route/state contracts over .rhai source — not live agent quality.
# General live-harness coverage remains the deferred workflow-testing plan (f38d50b).

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
WF_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"

echo "== Rhai inventory + no-stub + parity =="
/opt/homebrew/bin/bats "$SCRIPT_DIR/common.bats"

echo "== issue-family contracts =="
/opt/homebrew/bin/bats "$SCRIPT_DIR/issue-family.bats"

echo "== plan-family contracts =="
/opt/homebrew/bin/bats "$SCRIPT_DIR/plan-family.bats"

echo "== other-family contracts =="
/opt/homebrew/bin/bats "$SCRIPT_DIR/other-family.bats"

echo "== all Rhai workflow contract suites passed ($WF_DIR) =="
