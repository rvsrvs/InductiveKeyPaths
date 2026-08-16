# A1 · Pilot the eviction, in place, before touching anything structural

*Track A, step 1. Was sequence step 0.* Up: [Steps](README.md) · [Map](../README.md)

**Why this early.** It closes a live defect — today the Rhai lets *the model* decide compliance from
prose — and it proves "scripts decide, workflows orchestrate" before you spend weeks on repo surgery
that delivers no behaviour change. If the project stalls anywhere in track B, this is the one thing
you will be glad you did first.

**Precondition** — [A0](a0-freeze-grammar.md): the grammar is frozen, so the spec you write here
survives.

**Action**

1. Write `scripts/issue-compliance-eval.sh` to the
   [§7.5](../06-reference-schemas.md#75-worked-example--a-workflow-spec) contract: one JSON object
   `{ bugId, state, hasOwner, hasResolution, hasHorizon, missing, reason }`, `state` ∈
   `already-flagged | already-ok | compliant | non-compliant | error`.
2. Give it a bats suite covering all five `state` values.
3. Cut `workflows/issue-compliance-check.js` from 4 agent calls to 2; it calls the script.
4. Re-port `.grok/workflows/issue-compliance-check.rhai` **against the same script** — 1 agent call
   becomes 2, and the 20 lines of prose rules become 1.
5. Write `workflows/issue-compliance-check.workflow.yaml` alongside them. Nothing consumes it yet —
   [A3](a3-emitters.md) will, and it is the fixture A3 is tested against.

**Done when**

```bash
bats "$REPO/.claude/scripts/tests/issue-compliance-eval.bats"
bash "$REPO/.claude/scripts/check-workflow-parity.sh"                     # still 13/13 green
# census (see the steps index for the one-time setup); this workflow's row must be regex=0
cd $HR_WORK/census && cp "$REPO/.claude/scripts/workflow-census.mjs" . \
  && node workflow-census.mjs "$REPO/.claude/workflows" | grep -E '^issue-compliance-check +regex=0 '
```

Today that row reads `regex=3 det=18`; the eviction is done when it reads `regex=0` and `det` has
fallen to the two or three calls that shape the script's JSON into the return block.

Plus, by inspection: both dialects make 2 agent calls, and neither contains a compliance rule.

**Back out by** — `git revert`. Nothing structural moved; the old JS and Rhai are one commit away.

**Size** — about a day.

---

**Reads:** [F2](../02-findings/02-divergent-hand-ports.md) ·
[Rec A](../03-recommendations/A-workflows-orchestrate.md) ·
[§7.5](../06-reference-schemas.md#75-worked-example--a-workflow-spec)
