# Flex-Style Structural Mutation for Skill Optimization — Design

**Date:** 2026-08-06
**Status:** draft (brainstorm output; not yet a plan)
**Author:** brainstorm session (slot3)
**Origin:** Review of Flex / ["let the model write the code"](https://www.cmpnd.ai/blog/let-the-model-write-the-code.html)
and DSPy/GEPA; transplants Flex's *implementation-in-the-search-space* idea onto the
project's existing validation-gated skill-optimize loop.
**Extends:** `docs/specs/2026-07-23-validation-gated-skill-optimize-design.md`
**Relates:** `docs/specs/2026-07-31-skill-improvement-design.md`

---

## Motivation

The validation-gated skill-optimize track (2026-07-23) already runs a deep-learning-shaped
loop — rollout, reflect, score, select — and accepts a candidate **only when it improves a
held-out score**. But its candidate move set is **prose-only**: bounded `add | delete | replace`
edits to a single `SKILL.md` hunk. The optimizer can reword *how the model is instructed*; it
cannot change *whether a step is done by the model at all*.

Separately, the skill-improvement system (2026-07-31) already recognizes the other axis — the
**code-vs-model split** — through `decision-signals.sh` (`promote | extract | keep`) and the
drain-plan transforms `script-extract` / `workflow-promote`. But that axis is decided by a
**prose-phrase heuristic** and realized by **human judgment** in a drain plan. Nothing scores it
against a held-out reward.

Flex is precisely the bridge. Its contribution over plain GEPA is that the **structure of the
implementation is in the search space**, so the optimizer can route easy cases through
deterministic code and reserve model calls for genuine ambiguity — on its location example,
eliminating ~75% of model calls at equal accuracy. This design transplants that one idea: make
the structural transform a **scored candidate** of the existing skill-optimize loop, so the
held-out metric — not `decision-signals`' heuristic — decides the split.

Consistent with the SkillOpt transplant, we take the **discipline, not the framework**: no DSPy
runtime, no weight training, no autonomy. The 2026-07-31 rejection of DSPy/GEPA for meta-tooling
stands — we adopt Flex's *search-space idea* natively, gated by the same held-out reward and
human-approval commit the project already mandates.

---

## Relationship to prior designs

| Prior design | This design's relationship |
|---|---|
| `2026-07-23-validation-gated-skill-optimize` | **Extends.** Adds a structural move class to the candidate set; reuses its corpus, held-out gate, mutation oracle (I1), token tiebreak (I2), pass-rate ledger (I3), and human-approval commit (D3). |
| `2026-07-31-skill-improvement` | **Complements.** Promotes `decision-signals` (`promote/extract/keep`) from an advisory heuristic into a *scored* optimizer move; the drain plan's `script-extract` / `workflow-promote` become the **realization mechanism** for an accepted structural candidate, not the decider. |
| DSPy / GEPA / weight training | **Idea only, not runtime.** We adopt Flex's "code in the search space" concept. No DSPy dependency, no gradient, no auto-apply — the 2026-07-31 non-goal is preserved. |

---

## Decisions (proposed)

| # | Decision | Choice |
|---|---|---|
| D1 | **Candidate classes** | Two: **prose** candidates (unchanged, per 2026-07-23) and **structural** candidates (new): `extract-to-script`, `inline-script-to-prose`, `promote-to-workflow`, `demote-workflow-to-skill`. |
| D2 | **Reward for structural moves** | Accuracy-gated cost objective. A structural candidate is accepted iff held-out accuracy **holds within noise** *and* a **cost** term (LM-call count first, then tokens, then wallclock) **strictly improves**. Prose candidates keep the strict-accuracy-improvement rule. |
| D3 | **`decision-signals` role** | Demoted from decider to **proposer prior**: it orders which structural move the reflect step tries first; the held-out score confirms or refutes it. A `keep` recommendation means "propose no structural candidate this round." |
| D4 | **Realization mechanism** | An accepted structural candidate is realized only through the existing gated transforms (`script-extract` → `script-review`; `workflow-promote` → `workflow-review`), never by a raw optimizer write. |
| D5 | **Admissibility vs objective** | `skill-review` (and, for extracts, `route-verify`) is a **fail-closed admissibility constraint** on every candidate — an `Assert`, not a term in the reward. A candidate that scores well but fails the constraint is rejected outright. |
| D6 | **Scope / staging** | Deterministic-metric skills first (`law-verify`, `route-verify` targets), then the 2026-07-23 code-producing set (`inductive-keypath`, `swift-testing-pro`); judgment-only skills stay out until a judge-panel outcome metric exists (future). |
| D7 | **Autonomy** | None added. Winning composed diff (prose + structural) is presented for **human approval**; PR-gated; no auto-apply, no auto-merge — as D3 (2026-07-23) and the no-autonomy non-goal stated in 2026-07-31. |

---

## Section 1 — The candidate move set

The reflect step (2026-07-23 Section 2) gains a second move class. Each candidate is still **one
bounded logical change**, single-purpose, presented as a structured op.

| Class | Op | Meaning |
|---|---|---|
| Prose (existing) | `add \| delete \| replace` | Edit one `SKILL.md` hunk (unchanged). |
| Structural (new) | `extract-to-script` | Move a repeatable, deterministic sub-step out of prose into a `scripts/*.sh` the skill calls — the Flex "route the easy case through code" move. |
| Structural | `inline-script-to-prose` | The inverse: a script that adds ceremony without carrying its weight folds back into prose (guards against over-extraction). |
| Structural | `promote-to-workflow` | A skill that has grown genuine fan-out / durable-state / repair-route shape becomes a `workflows/*.js` program. |
| Structural | `demote-workflow-to-skill` | The inverse: a workflow that never fans out collapses back to a single-agent skill. |

The proposer reads `decision-signals.sh` output (D3) as its prior for **which** structural move
to attempt, and the dev-set failure/cost transcripts for **where**. It never sees the held-out
set (2026-07-23 discipline preserved).

Structural candidates are **realized, not written** (D4): the optimizer emits the intended move
plus its anchor; a scratch application invokes `script-extract` / `workflow-promote` to produce
the actual scratch artifact that scoring runs against. This keeps every structural change on the
same mechanism a human drain would use.

---

## Section 2 — Reward: the accuracy-gated cost objective

Flex's payoff is measured in **calls saved at equal accuracy**, so the reward gains a cost term
the prose track never needed. Scoring reuses the 2026-07-23 rollout harness (N subagent samples
per held-out item) and adds a cost meter over the same rollouts.

**Per held-out item, a rollout records:**

- `passes_correct` — compiles, zero warnings, oracle tests pass, laws hold (2026-07-23 reward).
- `fails_broken` — the mutation-oracle check (I1): emitted tests must fail on a deliberately
  broken input.
- `lm_calls` — number of predictor/agent invocations the skill made on this item.
- `tokens`, `wallclock` — secondary cost terms.

Step 1 (`fails_broken`) is a hard gate — not a term the optimizer maximizes — so a mutation-oracle regression rejects a candidate before cost is read.

**Reward precedence (deterministic conflict resolution), most-decisive first:**

```text
1. fails_broken (mutation oracle)      — regress → REJECT outright, any cost win ignored
2. passes_correct held-out pass-rate   — must hold within noise (structural) / strictly improve (prose)
3. lm_calls over the held-out set       — structural candidate must strictly reduce
4. tokens, then wallclock               — secondary cost tiebreak
5. SKILL.md token size (I2)             — final tiebreak
```

The single new rule (D2): a **structural** candidate wins on **step 3** only after clearing step
2 — it must not buy fewer model calls with lost accuracy. A **prose** candidate enters the table
at steps 1–2 only: it wins or loses on strict accuracy improvement at step 2; steps 3–5 are not
evaluated for prose moves. This is what makes "let the metric choose the split" safe: the metric
can only remove a model call when the deterministic replacement is provably as accurate on held-out
data.

---

## Section 3 — Admissibility constraint vs objective

The intrinsic/extrinsic distinction is load-bearing and must not collapse into one score.

- **Objective (extrinsic):** held-out task outcome — the reward of Section 2. This is what the
  optimizer maximizes.
- **Constraint (intrinsic, fail-closed):** `skill-review`'s enforceable-rule verdict. A candidate
  that raises the reward but violates SDO / structure / body rules is **inadmissible** — rejected
  before it can be selected, never averaged into the score. This is `dspy.Assert` composed with
  the optimizer, not a metric term.

**Extract-specific constraint — route contract.** An `extract-to-script` candidate must ship a
`route-verify` `.contract` fixture set that enumerates the branch boundary: which inputs the new
deterministic path handles versus which it defers back to the model. Per `route-verify`'s D4
("assert the label, not the answer"), this makes the extracted split **verifiable** — it proves
the code path's coverage rather than trusting that it silently handles out-of-corpus inputs. An
extract with no route contract, or one whose contract fails, is inadmissible.

This is the guard against the Flex failure mode: an extracted branch that scores 100% on the
corpus by memorizing it and mishandles everything else. Held-out accuracy (Section 2, step 2)
plus the route contract (this section) together bound that risk.

**Admissibility for other structural ops.** For `promote-to-workflow` candidates, `workflow-review`
(already part of the realization gate in D4) additionally serves as an admissibility constraint:
a candidate whose realized workflow fails review is inadmissible regardless of score.
`inline-script-to-prose` and `demote-workflow-to-skill` candidates are gated by `skill-review`
alone, which covers SDO structure, body rules, and absence of over-scripted boilerplate.

---

## Section 4 — Components and script/prose split

Extends `.claude/skills/skill-optimize/` (2026-07-23 §3); no new top-level skill.

| Component | Role | New / reused |
|---|---|---|
| `SKILL.md` | Adds the structural move class to the reflect prose and the accuracy-gated selection rule to the score-reading prose. | Reused, amended |
| `scripts/score.sh` | Gains a **cost meter**: emits `lm_calls`, `tokens`, `wallclock` alongside `passes_correct` / `fails_broken`. | Reused, amended |
| `scripts/propose-structural.sh` | Given a skill, runs `decision-signals.sh`, and emits the ranked structural-move prior (which op to try, at which anchor). Deterministic; advisory. | New |
| `scripts/realize-candidate.sh` | Applies a structural op to a scratch copy via `script-extract` / `workflow-promote`, producing the artifact `score.sh` runs against. | New |
| `corpus/<skill>/{dev,heldout}` | Unchanged — same held-out gate. | Reused |
| `corpus/<skill>/ledger.md` | Records structural moves and their **cost deltas** (calls saved), not only pass-rate (I3 extended). | Reused, amended |

Per the repeatable-process principle: `decision-signals`, cost metering, scratch realization, and
scoring are **deterministic scripts**; only the reflect *judgment* (which move, why) lives in
prose and the subagent.

---

## Section 5 — Scope and staging

| Stage | Skills | Metric character | Gate |
|---|---|---|---|
| S1 | `law-verify`, `route-verify` targets | Exact (label / law holds); cost clean to meter | Prove the structural-candidate loop closes where accuracy is unambiguous and Goodhart is impossible. |
| S2 | `inductive-keypath`, `swift-testing-pro` (2026-07-23 set) | Objective Swift oracle | Extend structural moves to the code-producing skills once S1 validates the cost objective. |
| S3 (future) | Judgment-only skills | Judge-panel outcome metric (repeated sampling + variance) | Deferred until an extrinsic judgment metric exists; **not** in this design. |

Staging first on deterministic metrics is deliberate: the accuracy gate (Section 2, step 2) is
only trustworthy where accuracy is exactly measurable, so the code-vs-model rebalance is proven
where a false accuracy hold cannot hide a real regression.

---

## Innovations (all in scope)

| # | Innovation | Rationale |
|---|---|---|
| I5 | **Structural move class** | The Flex transplant: `extract-to-script` / `promote-to-workflow` and inverses become scored candidates, not heuristic recommendations. |
| I6 | **Accuracy-gated cost objective** | Adds `lm_calls`/`tokens`/`wallclock` to the reward under a strict accuracy-first precedence, capturing Flex's "fewer calls at equal accuracy" as a selection rule. |
| I7 | **Route-contract admissibility for extracts** | Every `extract-to-script` candidate must carry a `route-verify` contract enumerating its branch boundary — makes the split verifiable, blocks corpus-memorizing extracts. |
| I8 | **`decision-signals` as proposer prior** | Reuses the existing heuristic as the reflect step's ordering prior while the held-out score becomes the decider — no new detector, promoted role. |

(Numbering continues from the 2026-07-23 innovations I1–I4, which this design reuses unchanged.)

---

## Risks

| Risk | Mitigation |
|---|---|
| **Cost-metric Goodhart** — skill drops a *necessary* model call to win on `lm_calls`. | Accuracy-first precedence (Section 2, step 2) rejects it: the held-out pass-rate falls and the candidate loses before cost is even read. |
| **Corpus-memorizing extract** — deterministic branch overfits the corpus. | Held-out gate + mandatory route contract (I7); the contract's fixtures must cover the boundary, not just corpus rows. |
| **Cost-meter noise** — `lm_calls` varies across stochastic rollouts. | Meter over the same N samples the reward uses; require the cost win to exceed a per-item stderr band, mirroring the strict-improvement bar. |
| **Structural churn** — optimizer oscillates extract↔inline across rounds. | `inline-script-to-prose` and `demote-workflow-to-skill` require a *strict* cost win too; ties reject (2026-07-23 anti-churn precedent); ledger records prior moves to detect oscillation. |
| **Token cost of rollouts** — structural scoring adds realize + re-score per candidate. | Reuse 2026-07-23 defaults (`N=3`, `--rounds=3`, held-out ≤ ~5); structural candidates are opt-in per round, never all four ops at once. |
| **Interaction with the drain gate** — two systems mutating skills. | This loop only *proposes and scores*; realization routes through the same `script-extract`/`workflow-promote` a drain uses, and the winning diff still goes to human approval (D7). No new write path. |

---

## Prior art (anti-NIH record)

| Source | What we take | What we leave |
|---|---|---|
| **Flex** (cmpnd.ai) | Implementation structure in the search space; route easy cases to code, reserve model calls for ambiguity; measure calls-saved at equal accuracy. | Its sandboxed-interpreter auto-rewrite and inner optimizer autonomy — we realize through gated transforms + human approval. |
| **DSPy / GEPA** | The reflect-from-traces framing behind the proposer. | The runtime, the gradient, weight training — rejected for meta-tooling (2026-07-31), unchanged here. |
| **SkillOpt** (2026-07-23 base) | Bounded edit, held-out reward, mutation oracle, token tiebreak, ledger, human commit. | Nothing — this design is a strict superset of its loop. |
| **`decision-signals`** (2026-07-31) | The `promote/extract/keep` cue set as a proposer prior. | Its role as *decider* — now the held-out score decides (D3). |

**What transfers:** the code-vs-model split belongs in the search space, scored, not fixed by a
heuristic. **What does not:** autonomous apply, opaque compilation, or trading accuracy for cost.

---

## Open questions (plan-create, not design blockers)

1. Cost-win threshold: absolute `lm_calls` delta versus a per-item stderr band — pick at plan time
   against S1 measurements.
2. Route-contract authoring burden for extracts — can `script-extract` session-mode emit a contract
   stub, or is it hand-authored per S1 skill?
3. Ledger schema for structural moves — extend `corpus/<skill>/ledger.md` in place or add a
   `moves.md` sibling.
4. Whether `promote-to-workflow` candidates are in S1 at all, or deferred to S2 (workflows raise the
   realization and scoring cost).
5. Composition order when a round yields both a prose and a structural winner — apply sequentially
   and re-score, or compose and re-score once.
6. Whether `route-verify` already carries a corpus suitable for S1, or whether building that
   corpus is itself a prerequisite S1 task.

---

## Handoff

Terminal state of brainstorming. After maintainer review, fold into the **skill-optimize track**:
invoke `plan-create` either as added phases on the 2026-07-23 implementation plan (if unlanded) or
as a follow-on plan depending on it. The plan must carry D5 (admissibility constraint), I7 (route
contract for extracts), and the Section 2 reward precedence as acceptance items so implementers do
not collapse the cost objective into an un-gated accuracy trade.

Do not implement the structural move class until a plan exists and is reviewed.
