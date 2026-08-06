---
name: skill-optimize
description: This skill should be used when the user asks to optimize a skill, improve a skill's SKILL.md using held-out corpus items, run the validation-gated skill optimizer, or when the user says "run skill-optimize on <skill-name>".
---

# skill-optimize

Invoke as `/skill-optimize <skill-name> [--rounds R] [--samples N]`.

Defaults: `R=3`, `N=3`, held-out set capped at ~5 items.

The optimizer treats a skill's `SKILL.md` as a trainable artifact. Each round proposes an
edit, scores it against held-out items, applies an admissibility gate, and keeps the edit
only when held-out pass-rate strictly improves. Nothing is committed without human approval.

---

## Loop Overview

Six named steps in order: **Baseline → Reflect → Score → Select → Repeat → Present**. The admissibility gate runs between Score and Select as a required sub-step (see the Admissibility Gate section).

```text
Baseline  →  Reflect  →  Score  →  [Admissibility]  →  Select  →  Repeat (×R)  →  Present
```

---

## Step 1 — Baseline

Score the current `SKILL.md` against the held-out corpus items. Run:

```bash
REPO=$(git rev-parse --show-toplevel)
/opt/homebrew/bin/bash "$REPO/.claude/skills/skill-optimize/scripts/score.sh" \
  <skill-name> "$REPO/.claude/skills/<skill-name>/SKILL.md" 0
```

Record the baseline `passes_correct` pass-rate and `fails_broken` count from the resulting
`candidates/round-0/score.json`. This is the floor: every accepted candidate must strictly
exceed it.

If the held-out set is empty, run `mine-heldout.sh` first:

```bash
/opt/homebrew/bin/bash "$REPO/.claude/skills/skill-optimize/scripts/mine-heldout.sh" <skill-name>
```

---

## Step 2 — Reflect (D9 — Filesystem-Native Proposer)

Invoke the optimizer agent with `corpus/<skill-name>/candidates/` as its filesystem context
root. The agent reads prior rounds' artifacts directly via file tools — no context-assembled
transcript bundle is provided.

**What the agent reads (agent-decided scope):**

- `candidates/round-<N>/candidate.md` — the prior candidate SKILL.md text
- `candidates/round-<N>/score.json` — per-item scores for that round
- `candidates/round-<N>/traces/<item-id>/build.txt` — verbatim build output
- `candidates/round-<N>/traces/<item-id>/test.txt` — verbatim test output
- `candidates/round-<N>/traces/<item-id>/law-verify.txt` — law-verify output
- `candidates/round-<N>/traces/<item-id>/oracle.txt` — mutation oracle output

The agent decides which rounds and which files to read. No mandatory read list and no
parent-selection rules are imposed. (This mirrors the Meta-Harness validated architecture:
~82 file reads per iteration, agent-decided scope.)

The agent produces a `candidate.md` — a proposed revised `SKILL.md` — and writes it to
`candidates/round-<N>/candidate.md` for the current round.

---

## Step 3 — Score

Apply the candidate to a scratch path and run `score.sh`:

```bash
/opt/homebrew/bin/bash "$REPO/.claude/skills/skill-optimize/scripts/score.sh" \
  <skill-name> "$REPO/.claude/skills/skill-optimize/corpus/<skill-name>/candidates/round-<N>/candidate.md" <N>
```

`score.sh` calls `store-traces.sh` inline after each rollout for each artifact kind
(`build`, `test`, `law-verify`, `oracle`). Build and test execution are deferred to Phase 4
(Swift oracle integration); current traces contain scaffold output. Verbatim output is stored at:

```text
corpus/<skill-name>/candidates/round-<N>/traces/<item-id>/build.txt
corpus/<skill-name>/candidates/round-<N>/traces/<item-id>/test.txt
corpus/<skill-name>/candidates/round-<N>/traces/<item-id>/law-verify.txt
corpus/<skill-name>/candidates/round-<N>/traces/<item-id>/oracle.txt
```

After scoring, run `prune-traces.sh` to keep disk bounded:

```bash
/opt/homebrew/bin/bash "$REPO/.claude/skills/skill-optimize/scripts/prune-traces.sh" <skill-name>
```

---

## Step 4 — Admissibility Gate (D5 — Fail-Closed Assert)

Before selection, run `skill-review` on the candidate `SKILL.md`:

```bash
/opt/homebrew/bin/bash "$REPO/.claude/skills/skill-review/scripts/skill-signals.sh" <skill-name>
```

Point `skill-signals.sh` at the scratch candidate path when checking an in-progress candidate.

`skill-review` is a **fail-closed Assert**, not a metric term. A candidate that raises the
held-out pass-rate but fails `skill-review`'s enforceable-rule check is **rejected outright**.
Admissibility failure is not averaged into the score and is not overridable by a large score
gain.

---

## Step 5 — Select

Apply the reward precedence — deterministic, most-decisive first:

1. **`fails_broken`** (mutation oracle) — any regression rejects the candidate outright,
   regardless of `passes_correct` improvement.
2. **`passes_correct` held-out pass-rate** — must strictly improve over the current best.
   Ties are rejected.
3. **`SKILL.md` token size** (`token-count.sh`) — final tiebreak; prefer the smaller file.
   Run:

   ```bash
   /opt/homebrew/bin/bash "$REPO/.claude/skills/skill-optimize/scripts/token-count.sh" \
     "$REPO/.claude/skills/skill-optimize/corpus/<skill-name>/candidates/round-<N>/candidate.md"
   ```

Accept the candidate only when all three checks pass (no `fails_broken` regression,
`passes_correct` strictly improves, tiebreak resolved). Update the running best.

---

## Step 6 — Repeat

Run Steps 2–5 for `R` rounds (default 3), accumulating accepted edits. After each accepted
round, the accepted candidate becomes the base for the next Reflect step.

---

## Step 7 — Present

After all `R` rounds, present to the human:

- Composed diff from baseline `SKILL.md` to the final accepted candidate
- Per-round score deltas (`passes_correct` and `fails_broken` changes)
- Which held-out items flipped pass↔fail between baseline and final

**Nothing is committed without human approval.** After approval, call `ledger-append.sh`:

```bash
/opt/homebrew/bin/bash "$REPO/.claude/skills/skill-optimize/scripts/ledger-append.sh" \
  <skill-name> "$REPO/.claude/skills/skill-optimize/corpus/<skill-name>/candidates/round-<N>/score.json" "<summary>"
```

Then write the approved candidate content into `SKILL.md` in the actual skill directory.

---

## Script Reference

| Script | Role |
|---|---|
| `score.sh <skill> <candidate-path> [<N>]` | Deterministic scoring; calls `store-traces.sh` inline |
| `store-traces.sh <skill> <round> <item-id> <kind> <file>` | Writes one verbatim artifact |
| `prune-traces.sh <skill>` | Deletes `traces/` outside K window; preserves `score.json` + `candidate.md` |
| `token-count.sh <file>` | Line-count proxy for I2 token tiebreak |
| `mine-heldout.sh <skill>` | Regenerates `corpus/<skill>/heldout/` from test suite |
| `ledger-append.sh <skill> <score-json> <summary>` | Appends accepted-edit row to `ledger.md` |

All scripts are in `scripts/` and require `#!/opt/homebrew/bin/bash`.

---

`assets/graph.mmd` · `assets/graph.md` · `assets/graph.png` — invocation graph; generated by `refresh-graph.sh`.
