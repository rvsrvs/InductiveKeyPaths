# A5 · Evict the remaining deterministic logic

*Track A, step 5. Was sequence step 11 — moved out of the packaging chain, see
[SR-B6](../audit/07-second-review.md#b6--step-11-buries-the-value-delivering-work-behind-ten-steps-of-pure-structure).*
Up: [Steps](README.md) · [Map](../README.md)

**Precondition** — [A1](a1-pilot-eviction.md) established the pattern. Strictly, nothing else: this
can start any time after A1 and does not wait on the emitters.

**Action**

154 deterministic member-call sites and 20 regex literals move to bash-5-emitting-JSON scripts with
bats coverage. Regex literals cluster where the divergence hurts, so take them in that order:

| Workflow | Regex literals |
|---|---|
| `issue-triage` | 8 |
| `issue-fix` | 7 |
| `issue-compliance-check` | 3 (done in [A1](a1-pilot-eviction.md)) |
| `plan-implement` | 1 |
| `session-audit` | 1 |

**Interleave this with track B.** Do each pack's evictions immediately *before* extracting that pack
— `knowledge`'s before [B9](b9-extract-knowledge.md), the rest before
[B10](b10-extract-remaining-packs.md). That way every extraction step ships a behaviour improvement
alongside its structural churn, instead of ten consecutive steps that a user cannot observe.

**Done when**

```bash
node .claude/scripts/workflow-census.mjs --regex-literals   # 0
node .claude/scripts/workflow-census.mjs --member-calls     # only orchestration-shaped calls remain
bats .claude/scripts/tests/                                 # every new script has coverage
```

**Back out by** — per script. Each eviction is one script + one spec edit; revert individually.

**Size** — 2–3 weeks, spread across B9/B10 rather than taken as a block.

---

**Reads:** [Rec A, Move 1](../03-recommendations/A-workflows-orchestrate.md) ·
[C1 — the corrected census](../audit/03-corrected-facts.md#c1--complete-is-not-a-primitive-the-census-was-grep-derived)
