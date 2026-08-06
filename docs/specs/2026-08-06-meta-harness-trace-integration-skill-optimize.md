# Meta-Harness Trace Integration for Skill Optimize — Design

**Date:** 2026-08-06
**Status:** draft (pre-plan synthesis; addresses gaps identified from Meta-Harness paper)
**Author:** brainstorm session (slot3)
**Origin:** ["Meta-Harness: End-to-End Optimization of Model Harnesses"](https://arxiv.org/abs/2603.28052)
(Lee, Nair, Zhang, Lee, Khattab, Finn — March 2026)
**Amends:** `docs/specs/2026-07-23-validation-gated-skill-optimize-design.md`
**Extends:** `docs/specs/2026-08-06-flex-structural-mutation-skill-optimize-design.md`
**Related:** `docs/specs/2026-07-31-skill-improvement-design.md`

---

## Implementation status

**skill-optimize has not been implemented.** As of 2026-08-06:

- No `skill-optimize` plan file exists in `plans/INDEX.md`.
- No `.claude/skills/skill-optimize/` directory exists.
- The three predecessor specs (2026-07-23, 2026-07-31, 2026-08-06) are all in "approved
  design / pending plan" state.

This document is a **pre-plan synthesis** amendment: it closes three gaps in the predecessor
specs that the Meta-Harness paper resolves empirically. After maintainer review, invoke
`plan-create` referencing all four specs.

---

## Motivation

The 2026-07-23 base spec describes the Reflect step as an optimizer subagent that "reads the
current skill + the **dev-set transcripts** and their failures." It does not specify whether
those transcripts reach the agent as **raw files** or as **context-assembled summaries**.
The `score.sh` interface emits a scored JSON `{item, passes_correct, fails_broken, pass_rate}`
— which is scores only, with no trace artifact at all.

Meta-Harness answers this question with a controlled ablation on the same feedback-completeness
axis:

| Feedback form | Median optimizer accuracy |
|---|---|
| Scores only | 34.6% |
| LLM-generated summaries of traces | 34.9% |
| Raw execution traces (verbatim files, agent reads via file tools) | **50.0%** |

The 15-point swing between summaries and raw traces is not a marginal preference — it is the
single largest contributor to optimizer accuracy in the study. **Summaries of traces are nearly
as useless as scores alone.** The proposer needs the raw artifact.

Meta-Harness also validates the proposer architecture independently: its implementation is
Claude Code with filesystem access, median 82 files read per iteration, no parent-selection
rules, agent-decided inspection scope. This is structurally identical to what this project's
skill-optimize would use — making the transfer of the trace-format finding direct, not
analogical.

---

## Gaps in the predecessor specs

| Gap | Predecessor spec | What was unspecified | Meta-Harness resolution |
|---|---|---|---|
| **G1** | 2026-07-23 §2 Reflect | "reads transcripts" — raw or summary? | Raw verbatim files; summaries degrade to scores-only quality |
| **G2** | 2026-07-23 §3 `score.sh` | Emits score JSON only; no trace storage | Score JSON is necessary but not sufficient; verbatim artifact files must co-exist |
| **G3** | All three specs | No retention/rotation policy for trace data | At ~10M tokens per evaluation run, old traces must be pruned; proposer needs last K rounds, not all history |

---

## New decisions

Numbered to continue from the Flex spec (D1–D7, 2026-08-06):

| # | Decision | Choice |
|---|---|---|
| D8 | **Verbatim trace storage** | `score.sh` stores the full execution artifact for each rollout — Swift compiler output, test runner output, `law-verify` output, mutation oracle output — verbatim as files alongside the score JSON. Score JSON is kept for aggregation; verbatim files are kept for the proposer. |
| D9 | **Filesystem-native proposer access** | The Reflect step invokes the optimizer agent with a filesystem context root at `corpus/<skill>/candidates/`. The agent reads prior rounds' trace files directly via file tools. It is **not** given a context-assembled transcript bundle. The agent decides which prior candidates and which trace files to read. No parent-selection rules or mandatory read list. |
| D10 | **Trace retention policy** | Keep verbatim trace files for the last **K=5** candidate rounds per skill; older rounds retain the score JSON and `ledger.md` entry only, and their verbatim trace files are deleted by `prune-traces.sh`. K is configurable per skill via a `corpus/<skill>/retain.cfg` file; default K=5 balances proposer history depth against disk cost. |

---

## New innovation

Numbered to continue from the Flex spec (I1–I8):

| # | Innovation | Rationale |
|---|---|---|
| I9 | **Filesystem-native proposer** | The Reflect step agent is scoped to the `corpus/<skill>/candidates/` directory tree. It reads verbatim trace files, source code for prior candidates, and score JSON for each round it chooses to inspect — in any order, without a pre-loaded context bundle. This directly matches Meta-Harness's validated architecture (~82 file reads/iteration) and avoids the summary-layer accuracy penalty documented in G1. |

---

## Section 3 amendment — corpus directory layout

Extends 2026-07-23 §3 and 2026-08-06 §4. The `corpus/<skill>/` tree gains a `candidates/`
subtree alongside `dev/`, `heldout/`, and `ledger.md`:

```text
corpus/<skill>/
  dev/                    # Hand-authored optimizer-visible items (unchanged)
  heldout/                # Mined held-out items (unchanged; agent never reads)
  ledger.md               # Accepted edit history + scores (unchanged)
  retain.cfg              # Optional: override K for this skill (default K=5)
  candidates/
    round-<N>/
      candidate.md        # The proposed SKILL.md at this round
      score.json          # {item, passes_correct, fails_broken, pass_rate, lm_calls, tokens}
      traces/
        <item-id>/
          build.txt       # Swift compiler stdout+stderr verbatim
          test.txt        # Test runner (swift-testing / XCTest) output verbatim
          law-verify.txt  # law-verify per-path output verbatim
          oracle.txt      # Mutation oracle pass/fail log verbatim
```

**Pruning:** `prune-traces.sh <skill>` deletes `candidates/round-<N>/traces/` for all rounds
older than the most recent K (reading K from `retain.cfg`, defaulting to 5). Score JSON and
`candidate.md` are preserved for all rounds (small enough to keep indefinitely).

**Script additions to 2026-07-23 §3:**

| Script | Role |
|---|---|
| `scripts/store-traces.sh <skill> <round> <item> <artifact>` | Writes a single verbatim artifact file into `candidates/round-<N>/traces/<item-id>/`. Called by `score.sh` after each rollout. |
| `scripts/prune-traces.sh <skill>` | Deletes verbatim trace dirs older than K rounds. Run at the end of each optimize session. |

---

## Risks

| Risk | Mitigation |
|---|---|
| **Disk cost** | At ~10M tokens per evaluation run (~40MB text), the default K=5 cap bounds per-skill trace storage to ~200MB worst case. `prune-traces.sh` runs at session end. `retain.cfg` lets small skills set K=2. |
| **File count / permission prompts** | At ~82 file reads per Reflect iteration, the optimizer agent will trigger many Read/XcodeRead calls. Mitigate by adding `corpus/<skill>/candidates/` to the allow-list in `.claude/settings.json` so Read calls in that subtree are auto-approved during optimize sessions. |
| **Trace schema drift** | `oracle.txt`, `test.txt` format changes as the test suite evolves. The proposer reads them as unstructured text, so drift doesn't break parsing — it may reduce proposer accuracy. Mitigate by adding a `mine-heldout.sh` step that regenerates oracle fixtures when the test suite changes (already in 2026-07-23). |
| **K-too-small Goodhart** | If K=2, the proposer only sees two prior rounds and may re-propose already-rejected edits. K=5 default is chosen to give enough history to detect oscillation patterns without excess disk. The ledger provides score history for all rounds even when traces are pruned. |

---

## Open questions (plan-create, not design blockers)

Continues from Flex spec OQ 1–6:

1. **Trace retention K calibration.** What K gives adequate proposer history for the S1 skills
   (`law-verify`, `route-verify`) given their expected round count? Measure at plan time against
   the first S1 run.

2. **File count budget per Reflect iteration.** Meta-Harness reads ~82 files/iteration at scale;
   for this project's small corpus (~5 dev items, N=3 samples, K=5 rounds), the expected file
   count is ~`K × items × artifacts-per-item` = 5 × 5 × 4 = ~100 files. Confirm the optimizer
   agent's performance and prompt budget fit within the workflow harness's concurrency cap.

3. **`store-traces.sh` integration with `score.sh`.** Should `score.sh` call `store-traces.sh`
   inline (one script does both score + store), or should they be separate steps driven from
   `SKILL.md`? Inline is simpler; separate preserves the deterministic/judgment boundary.

4. **Verbatim vs filtered trace.** For Swift compiler output, should `build.txt` include all
    warnings/errors verbatim, or only diagnostics (errors + warnings, stripped of progress
    output)? Full verbatim maximizes proposer information; diagnostic-only reduces file size by
    ~60–80% in typical builds.

---

## Prior art record

| Source | What we take | What we leave |
|---|---|---|
| **Meta-Harness** (Lee et al. 2026) | Verbatim trace files over summaries or scores (50% vs 35%); filesystem-native proposer; agent-decided inspection scope; no parent-selection rules. | Its full multi-task eval harness, IMO-level math corpus, and TerminalBench-2 agentic task runner — not relevant to this project's Swift skill domain. |
| **2026-07-23 base spec** | Entire design: loop, corpus layout, mutation oracle (I1), token tiebreak (I2), ledger (I3), provenance (I4), reward precedence. | Nothing — this document is additive. |
| **2026-08-06 Flex spec** | Structural move class (I5), accuracy-gated cost objective (I6), route-contract admissibility (I7), `decision-signals` as proposer prior (I8). | Nothing — this document is additive. |

---

## Handoff

Terminal state. The four design docs (2026-07-23, 2026-07-31, 2026-08-06 Flex, this doc)
together constitute a complete, non-overlapping design for the skill-optimize track. The
2026-07-31 skill-improvement spec covers a separate but related capture/drain system; it does
not need to be implemented before skill-optimize.

Before invoking `plan-create`:

1. Confirm D8–D10 and I9 with the maintainer (trace layout, K default, allow-list entry).
2. Resolve OQ #9 (inline vs separate `store-traces.sh`) — determines how many new scripts
   to schedule.
3. The plan must carry D8 (verbatim artifact files), D9 (filesystem-native Reflect agent), and
   D10 (K=5 retention / `prune-traces.sh`) as explicit acceptance items so implementers do not
   collapse trace storage into score JSON only.

Do not implement without a plan.
