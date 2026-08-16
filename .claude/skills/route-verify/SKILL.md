---
name: route-verify
description: This skill should be used when a workflow's routing logic or an extracted script's decision function has been added or changed and its route/state-transition contracts need verifying against fixtures — asserting which branch runs for a given state, not the quality of any agent's answer.
metadata:
  type: skill
  tier: core
  pack: core
  invocation: discovered
---

# Route Verify

Verifies **route/state-transition contracts** against fixtures: given a state, does a
route function emit the expected branch label? This mirrors `law-verify` (which verifies
optic laws against the implementation) — `route-verify` verifies routing decisions against
the workflow/script implementation.

It asserts the deterministic routing decision, **not** the quality of any agent's answer
(D4). A route function is testable precisely because it is small and pure: state in, label
out, no judgment (`standards:coding-standards` → `references/workflow/01-WorkflowRouteDiscipline.md` §17.1).

## When to use — and when not to

Use `route-verify` when:

- A bash `scripts/*.sh` decision function (a `route_after_*`-shaped function) has been added
  or changed. Add or update a route-contract fixture and run the harness.
- A `.claude/workflows/*.js` route helper has been added or changed. Apply the JS route
  rubric (see below) — there is no JS test harness by mandate (D5).

Do **not** use `route-verify` for:

- Bash correctness, safety, or formatting review — that is `core:script-review`.
- A multi-dimensional phase verdict over a committed change — that is `core:verify`.
- Judging an agent's *answer* quality — route contracts assert labels, not content (D4).

## Bash harness

The harness is `scripts/assert-route.sh`. It sources a target script (making its route
functions callable), invokes a named route function with a fixture state, and asserts the
printed label. It fails closed (§17.3): any mismatch, a missing target, or an empty fixture
yields a non-zero exit.

### Fixture format

A contract file lists one contract per line. Blank lines and `#`-comments are ignored:

```text
<fn> | <positional args> | <expected label>
```

For example (`tests/fixtures/sample-route.contract`):

```text
route_after_validation |      | execute
route_after_validation | E 1  | retry
route_after_validation | E 3  | fail
```

The middle field is the argument list passed positionally to `<fn>` (empty = no args),
matching the §17.1 `route_after_validation "$error" "$attempts"` shape.

### Running

Drive a whole contract file from the CLI:

```bash
bash .claude/skills/route-verify/scripts/assert-route.sh <target-script> <fixture-file>
```

Or `source` the harness in a bats suite and use `assert_route` per contract:

```bash
source .claude/skills/route-verify/scripts/assert-route.sh
assert_route "$SCRIPT" "route_after_validation" "E 1" "retry"   # 0 on match, 1 on mismatch
```

The self-test suite (`tests/route-verify.bats`, run via `tests/run-tests.sh`) proves the
harness on a checked-in sample route function in both directions — a correct contract
passes, a wrong expected label fails.

## JS route rubric (workflows)

`.claude/workflows/*.js` route helpers are orchestration, not mechanism scripting, so they
get **no** JS test harness (D5 — the bash-only mandate). Instead, `meta:workflow-review` applies
this rubric to every route helper (the branch decision that selects the next step from
state):

- **Pure** — a function of its state argument only; no `Date.now()`, `Math.random()`, I/O,
  or hidden mutation.
- **Small** — a handful of branches, no embedded judgment (no scoring, content heuristics,
  or transforms). Judgment belongs in an `agent()` call (§17.1, §17.5).
- **Fixture-documented** — each branch is reachable from a documented state, so a reader can
  see which state yields which label.

A route helper that fails any of these is a `meta:workflow-review` **Should fix**.

## Wiring

- `core:script-review` invokes `route-verify` whenever a changed `scripts/*.sh` contains a
  decision function (a `route_after_*`-shaped function): run its route-contract fixture.
- `meta:workflow-review` applies the JS route rubric above to every route helper in a reviewed
  `.claude/workflows/*.js`.

## Post-completion audit (optional)

After this skill completes, run:

```bash
harness exec session-subagent-audit.sh \
  --since-minutes 90 --sidechains
```

to audit spawned subagent contexts and surface scriptability candidates.
