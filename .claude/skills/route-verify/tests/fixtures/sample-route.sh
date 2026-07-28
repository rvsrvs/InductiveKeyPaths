#!/opt/homebrew/bin/bash
# Checked-in sample route function for the route-verify harness self-test.
# It is the canonical §17.1 example: a small, pure route function of state that
# emits a label and holds no judgment. The bats suite asserts its contract via
# the harness (match and mismatch directions).
#
# This file is sourced by the harness, never executed; it defines functions only.

# route_after_validation <error> <attempts>
#   ""    ...  -> execute   (no error: proceed)
#   err  <3   -> retry     (error, budget remains)
#   err  >=3  -> fail      (error, retry budget exhausted — fail closed, §17.3)
route_after_validation() {
    local error="${1:-}" attempts="${2:-0}"
    if [[ -z "$error" ]]; then
        echo "execute"
        return
    fi
    if [[ "$attempts" -lt 3 ]]; then
        echo "retry"
        return
    fi
    echo "fail"
}
