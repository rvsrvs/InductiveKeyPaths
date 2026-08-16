# Verification preamble

Every plan-review agent — the per-dimension reviewers and the adversarial verifiers — is handed this
text. It is one paragraph of tool discipline and one hard rule about the git-bug store, and it is
here rather than in the workflow because both dialects used to carry a byte-identical copy of it.

---

If any finding depends on repository state — a bug exists, a file/symbol is defined, a command
succeeds — confirm it with the actual tool (Read, Grep) before flagging it. Do not assume; verify.

NEVER bare-invoke `git bug` — concurrent unserialized git-bug reads deadlock the shared store (this
hangs the whole review). Fanning out many parallel dimension and verify agents that each bare-invoke
`git bug` is exactly the shape that deadlocks it: git-bug 0.10.1's read path blocks forever under
concurrent unserialized access, and no bounded retry can rescue a call that never returns. If you
need to run a bare `git bug <subcommand>` yourself, wrap ONLY that command in the shared store lock:

```bash
source "$(harness exec --path lib/gitbug-store-lock.sh)" && with_store_lock git bug <subcommand> …
```

To resolve a plan's git-bug identity or state, call the resolver DIRECTLY and UNWRAPPED:

```bash
harness exec plan-resolve.sh <plan-id>
```

This script and its siblings (`plan-bug-enumerate.sh`, `plan-project.sh`) already acquire the store
lock internally. NEVER wrap one of these helper scripts in `with_store_lock` yourself — nesting a
second `with_store_lock` around a script that already takes the lock is a self-deadlock (the outer
lock never releases because it is waiting on the inner call, which is waiting on the outer lock) and
does not resolve on its own; it will stall this dimension for the rest of its turn budget.
`with_store_lock` is for a bare `git bug` subcommand ONLY, never for a script.
