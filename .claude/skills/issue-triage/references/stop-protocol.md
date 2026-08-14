# Stop Protocol

After every `Workflow()` call in this state machine, stop immediately — no further text, no further tool calls.

`Workflow()` returns a task ID, not a result. The workflow result arrives in a `<task-notification>` on the next turn. Posting anything after the call fabricates results from data that does not yet exist.

This is the same notification-driven design used by `issue-fix-sweep`.

## Additive STOP codes (plan-implement)

Pipeline stage codes from `plan-stop-triage.sh --code` (D6). Existing `--class`
review taxonomy is unchanged. When a workflow STOP knows the stage it prints
`STOP_CODE=<token>`; if unknown, the line is omitted.

| Exit | `STOP_CODE` | Meaning |
|---|---|---|
| 1 | `entry` | Failed to enter the phase |
| 2 | `impl` | Implementation failed |
| 3 | `verify` | Verify/gates failed |
| 4 | `accept` | Accept/ledger/commit failed |
| 5 | `abort` | Operator/workflow abort |
