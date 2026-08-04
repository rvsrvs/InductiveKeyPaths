# Audit criteria: Dispatch quality + Scout pattern

## Verifier independence (for skills whose name contains `verifier`, `checker`, `review`, or `audit`)

**Must fix** if:

- Frontmatter does not include `allowed-tools: [Agent]`.
- No `## Dispatch` section instructs the main agent to spawn a fresh Agent context.
- The skill body runs verification inline (e.g., calls `RunCodeSnippet` directly without a dispatch instruction).

## Dispatch context — Scout pattern (for any skill with a `## Dispatch` section)

**Must fix** if:

- The orchestrating agent reads ≥ 3 large reference documents inline before dispatch, and those documents drive what to implement or check. Apply the Scout pattern: a scout subagent reads them and returns a compact brief; the orchestrator uses the brief, not the raw documents.
- A dispatched subagent's prompt says "read [SKILL].md for the full checklist/criteria" with no embedded criteria at all — the subagent loads an entire skill body when targeted excerpts would suffice. (Telling an agent to read one specific targeted file is acceptable.)

**Should fix** if:

- A `for-each` or parallel dispatch loop reads a shared classification file inside each per-item iteration rather than once before the loop.
- A dispatched subagent is given ≥ 5 reference files covering distinct topics when the check only requires one or two.

**Informational** if:

- A skill dispatches a single subagent that reads one moderately large file — the overhead is acceptable.

**Scout pattern applies when ALL of these hold:** (1) orchestrator reads ≥ 3 large reference docs before dispatch, (2) content drives implementation or check behavior, (3) a compact brief gives the orchestrator everything it needs.
