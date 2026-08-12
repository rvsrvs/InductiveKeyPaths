#!/opt/homebrew/bin/bash
# Minimal script for the broken-suite fixture.
# Exists so SCRIPTS_WITHOUT_TESTS can be measured; the companion broken.bats
# deliberately fails so TESTS_PASS=0 is emitted for this fixture.
set -euo pipefail
echo "helper"
