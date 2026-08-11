# Stop Protocol

After every `Workflow()` call in this state machine, stop immediately — no further text, no further tool calls.

`Workflow()` returns a task ID, not a result. The workflow result arrives in a `<task-notification>` on the next turn. Posting anything after the call fabricates results from data that does not yet exist.

This is the same notification-driven design used by `issue-fix-sweep`.
