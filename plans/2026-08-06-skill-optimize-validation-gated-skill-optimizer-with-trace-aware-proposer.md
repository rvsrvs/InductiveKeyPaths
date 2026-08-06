# skill-optimize: Validation-Gated Skill Optimizer with Trace-Aware Proposer

> **Release:** patch
> **Landed:** 0.3.47
> **Depends on:** _none_
> **Spec:** docs/specs/2026-07-23-validation-gated-skill-optimize-design.md · docs/specs/2026-07-31-skill-improvement-design.md · docs/specs/2026-08-06-flex-structural-mutation-skill-optimize-design.md · docs/specs/2026-08-06-meta-harness-trace-integration-skill-optimize.md

---

## Overview

Implements the `skill-optimize` skill package — the validation-gated, trajectory-driven
optimizer that treats a skill's `SKILL.md` as a trainable artifact and improves it only
when a held-out pass-rate strictly improves. Delivers the scoring pipeline scripts (including
verbatim trace storage per Meta-Harness D8–D10), the `SKILL.md` prose encoding the
filesystem-native Reflect step (D9, I9), S1 corpus scaffolding for `law-verify` and
`route-verify`, and a low-N regression warn step in `skill-review`. Structural move candidates
(I5–I8, Flex spec) are designed but deferred to a follow-on plan.

> _This plan has no `## Architectural Notes` section. The Decision Log (D1–D5) below substitutes for Architectural Notes._

### Delivered vs. deferred

| | Prior state | This plan end state |
|---|---|---|
| skill-optimize SKILL.md | none | Authored via skill-creator; loop prose + D9 filesystem-native Reflect + D5 admissibility |
| Scoring scripts (score.sh, store-traces.sh, prune-traces.sh, token-count.sh) | none | Delivered (D8, D10) |
| Ledger and mining scripts (mine-heldout.sh, ledger-append.sh) | none | Delivered |
| S1 corpus scaffolding (law-verify, route-verify) | none | Dev seed items + heldout placeholder + ledger.md + retain.cfg (K=5) |
| Structural moves (I5–I8, Flex spec) | designed | Deferred — follow-on plan |
| skill-review regression warn step | none | Additive low-N warn step (warn, not block) |

### Unchanged behaviors

- `skill-review` existing steps, signal outputs, and Must-fix verdict semantics are unchanged;
  the new regression warn step is additive only
- `law-verify` and `route-verify` skill packages are not modified; only corpus scaffolding
  is added alongside them
- `decision-signals.sh` in `skill-review/scripts/` is not modified
- No Swift source files, no `Package.swift` changes, no `.claude/workflows/*.js` files

---

## Acceptance Criteria

The following items are mandatory; the plan is not complete until all are satisfied:

1. **D8** — `score.sh` writes `build.txt`, `test.txt`, `law-verify.txt`, and `oracle.txt`
   verbatim alongside `score.json` in `candidates/round-<N>/traces/<item-id>/` for every
   rollout. _Verified by: Phase 2 checklist item D8._
2. **D9** — `SKILL.md` specifies that the Reflect step agent is invoked with
   `corpus/<skill>/candidates/` as its filesystem context root and reads prior round trace
   files directly via file tools; no context-assembled transcript bundle is passed; the
   agent decides which rounds and which files to read. _Verified by: Phase 4 checklist item D9._
3. **D10** — `prune-traces.sh <skill>` deletes `traces/` subdirectories for all rounds
   older than the most recent K (default K=5, overridable by `retain.cfg`); `score.json`
   and `candidate.md` are preserved for all rounds. _Verified by: Phase 2 checklist item D10._
4. **D5 (Flex)** — `SKILL.md` specifies `skill-review` as a fail-closed admissibility
   constraint (an Assert): a candidate that raises the held-out score but fails
   `skill-review`'s enforceable-rule check is rejected outright, not averaged into the
   reward. _Verified by: Phase 4 checklist item D5._

---

## Non-Goals

- Structural move implementation (I5–I8): `extract-to-script`, `inline-script-to-prose`,
  `promote-to-workflow`, `demote-workflow-to-skill` — designed but follow-on plan
- S2 corpus (`inductive-keypath`, `swift-testing-pro`) — follow-on after S1 validates the loop
- Autonomous skill apply, auto-merge, or nightly scheduling — no autonomy layer added
- skill-improvement capture integration (2026-07-31 spec) — separate product; not in scope
- WebUI, dashboards, multi-backend
- New `Package.swift` targets or Swift source files — this plan is `.claude/`-only
- celld (denoland/celld) for trace persistence — evaluated and rejected; see D1

---

## Risks & Mitigations

| Risk | Likelihood | Mitigation |
|---|---|---|
| score.sh token cost (N rollouts × held-out items) | Med | Default N=3, held-out ≤ 5 items; opt-in only, never automatic |
| prune-traces.sh off-by-one in K window deletes wrong rounds | Low | bats fixtures test round-selection logic against a synthetic corpus tree |
| Corpus item oracle drift as test suite evolves | Low | mine-heldout.sh reruns when test suite changes; ledger stamps mining revision |
| score.sh + store-traces.sh inline call adds latency per rollout | Low | File I/O cost negligible vs LM call latency; verbatim output written once per rollout |
| skill-review admissibility gate (D5) blocks all candidates on trivial rule | Low | Gate uses enforceable structural rules only (skill-signals.sh), not advisory findings |
| Reflect agent file count exceeds workflow harness concurrency cap | Low | Estimated ~100 files (K=5 × 5 items × 4 artifacts); validate at first S1 run |

---

## Global Constraints

- Bash-5 only (`#!/opt/homebrew/bin/bash`); no zsh, no stock `/bin/bash` 3.2, no `mapfile` in raw tool shell
- No new Swift source files or `Package.swift` changes
- No new `.claude/workflows/*.js` files — all scripts are deterministic bash-5
- All new skill content authored via `skill-creator` (not hand-written `SKILL.md`)
- `score.sh` and related scripts must guard against empty arrays; use `while read` loops, not `mapfile`
- `prune-traces.sh` must check non-empty before any `rm -rf`

---

## Phases at a Glance

| # | Title | Delivers |
|---|---|---|
| 0 | Housekeeping | Clean tree, branch gate confirmed |
| 1 | Corpus Scaffolding | S1 corpus trees for law-verify and route-verify with dev seed items, heldout placeholder, ledger.md, retain.cfg |
| 2 | Scoring Pipeline Scripts | score.sh (D8), store-traces.sh, prune-traces.sh (D10), token-count.sh |
| 3 | Ledger and Mining Scripts | mine-heldout.sh, ledger-append.sh |
| 4 | SKILL.md Authoring | skill-optimize SKILL.md via skill-creator; D9 Reflect spec; D5 admissibility |
| 5 | skill-review Regression Warn | Additive low-N warn step in skill-review SKILL.md |
| 6 | Exports, Docs, CHANGELOG | CHANGELOG entry, context-review, skill registration |
| 7 | Commit & Tag | Plan-final commit; release kind recorded |

---

## Decision Log

| ID | Decision | Context | Options considered | Outcome |
|---|---|---|---|---|
| D1 | Trace persistence backend | Evaluated celld (denoland/celld) — self-hosted Durable Objects, SQLite per cell, S3 replication | celld (distributed SQLite + Cloudflare Workers); raw filesystem files | Filesystem: D9 requires file-tool access; celld contradicts D9; scripting-language policy prohibits Workers JS; ops footprint unacceptable |
| D2 | store-traces.sh integration with score.sh | OQ#3 from meta-harness spec: inline call vs separate SKILL.md step | (a) score.sh calls store-traces.sh inline after each rollout; (b) SKILL.md drives both as sequential steps | (a) inline: simpler; preserves boundary — score.sh is the deterministic half, trace storage is purely mechanical |
| D3 | Build output verbatim vs diagnostic-filtered | OQ#4 from meta-harness spec: full Swift compiler output vs errors+warnings only | Full verbatim; diagnostic-filtered (−60–80% size) | Full verbatim: Meta-Harness validated raw traces over summaries (15-pt accuracy gain); filtering is a form of summarization |
| D4 | Structural moves (I5–I8) scope | Flex spec I5–I8 are fully designed; implementing them requires propose-structural.sh and realize-candidate.sh | Implement in this plan; defer to follow-on plan | Deferred: S1 validation is first priority; structural moves are a separable unit that does not affect the base loop |
| D5 | S1 skill scope | Two candidates: law-verify + route-verify (exact metric) vs broader set | law-verify + route-verify only; inductive-keypath + swift-testing-pro deferred to S2 | S1 only: exact metric makes accuracy gate unambiguous; Flex spec §5 recommends exact-metric skills first |

### D1 — Filesystem-native trace storage (celld rejected)

celld (denoland/celld) is a self-hosted Durable Objects daemon — each cell is a SQLite
database replicated to an S3-compatible bucket, executing Cloudflare Workers (JavaScript)
code. Evaluated for the trace persistence layer on 2026-08-06. Rejected on four grounds:
(1) D9 specifies the Reflect agent reads trace files via Claude file tools (`XcodeRead`)
from the local filesystem — celld stores data in SQLite inside a running daemon,
inaccessible to file tools without a Worker HTTP frontend, directly contradicting D9;
(2) Workers are JavaScript outside `.claude/workflows/`, violating the project
scripting-language policy enforced by `block-scripting-language-policy.sh`;
(3) celld requires a running daemon + S3 bucket + esbuild, an ops dependency the skill
package cannot carry in a worktree;
(4) `prune-traces.sh` needs a plain `rm -rf round-<N>/traces/` — with celld this would
require a Durable Object API call. The filesystem-native layout (plain directories, JSON,
and text files) satisfies all persistence requirements without any middleware.

### D2 — store-traces.sh called inline from score.sh

OQ#3 from the meta-harness spec asked whether `score.sh` should call `store-traces.sh`
inline or whether `SKILL.md` should drive both as sequential steps. The inline option is
chosen: `score.sh` handles all deterministic work (rollout execution, scoring, trace
storage), and `SKILL.md`'s Reflect agent reads the resulting files without needing to
orchestrate multiple shell invocations per rollout. The separate-step option would give
`SKILL.md` finer-grained control at the cost of more prose ceremony and a more complex
judgment/mechanism boundary. Inline wins.

### D3 — Full verbatim build output

OQ#4 from the meta-harness spec asked whether `build.txt` should be full verbatim compiler
output or diagnostic-filtered (errors+warnings only). Full verbatim is chosen: Meta-Harness's
controlled ablation showed a 15-point accuracy gain from raw traces over summaries (50% vs
35%); filtering is a form of summarization that risks hiding diagnostics the proposer needs.
The K=5 retention cap and `prune-traces.sh` bound disk cost to ~200 MB worst case.

### D4 — Structural moves (I5–I8) out of scope

The Flex spec (2026-08-06) fully designs I5–I8 (`extract-to-script`, `inline-script-to-prose`,
`promote-to-workflow`, `demote-workflow-to-skill`) as a scored candidate class requiring
`propose-structural.sh` and `realize-candidate.sh`. These are a separable unit that does not
affect S1 corpus validation or the base loop. Deferring them keeps this plan to a reviewable,
independently deliverable scope — the base loop + trace infrastructure + corpus scaffolding.

### D5 — S1 scope: law-verify and route-verify

The 2026-08-06 Flex spec §5 recommends staging on skills with exact deterministic metrics
first, to prove the loop closes where accuracy is unambiguous and Goodhart risk is
impossible. `law-verify` (exact law-hold pass/fail) and `route-verify` (exact label
pass/fail) qualify. `inductive-keypath` and `swift-testing-pro` (the 2026-07-23 S2 set)
require Swift oracle scoring and are deferred to S2 after S1 validates the loop end-to-end.

---

## Phase 0 — Housekeeping

### Goal

Confirm the working tree is clean and the worktree is on its assigned branch before Phase 1.

### Prerequisites

None (first phase of plan).

### Steps

1. Run the branch pre-flight gate:

   ```bash
   bash "$(git rev-parse --show-toplevel)/.claude/scripts/enforce-worktree-branch.sh" --preflight --rebase
   ```

2. Run `git status` — list all modified or untracked files. If any leftover files from prior
   work are present, stage and commit them with a message naming this plan's label.

3. Read `.claude/learnings.md` for recent lessons before beginning implementation.

### Checklist

- [x] Working tree clean after any housekeeping commit
- [x] Branch gate reports `✅`
- [x] `.claude/learnings.md` read
- [x] No annotated release tag created in this phase

---

## Phase 1 — Corpus Scaffolding

### Goal

Create the `corpus/` directory tree for S1 skills (`law-verify`, `route-verify`) with seed
dev items, heldout placeholder, `ledger.md`, and `retain.cfg` with default K=5.

### Interfaces

- **Consumes:** none (new directory tree)
- **Produces:**
  - `.claude/skills/skill-optimize/corpus/law-verify/{dev/item-01/, dev/item-02/, heldout/.gitkeep, candidates/.gitkeep, ledger.md, retain.cfg}`
  - `.claude/skills/skill-optimize/corpus/route-verify/{dev/item-01/, dev/item-02/, heldout/.gitkeep, candidates/.gitkeep, ledger.md, retain.cfg}`

### Prerequisites

Phase 0 checklist all `[x]`.

### Steps

1. Create the skill-optimize directory skeleton:

   ```bash
   REPO=$(git rev-parse --show-toplevel)
   /opt/homebrew/bin/bash -c "
     mkdir -p '$REPO/.claude/skills/skill-optimize/scripts'
     mkdir -p '$REPO/.claude/skills/skill-optimize/tests'
   "
   ```

2. Create the corpus tree for `law-verify`. Each dev item contains `input.md` (a Swift Root
   type + intent) and `oracle.swift` (the law/test the emitted code must satisfy). The
   second item must include a mutation-oracle fixture — a deliberately broken optic whose
   emitted tests must fail:

   ```text
   dev/item-01/input.md     — minimal struct type + "add key paths via #inductive"
   dev/item-01/oracle.swift — law-verify call that must pass; emitted code correct
   dev/item-02/input.md     — enum type + "add case paths via #inductive"
   dev/item-02/oracle.swift — mutation oracle: broken optic supplied; emitted tests must fail
   ```

3. Create `ledger.md` with a header-only seed:

   ```markdown
   # skill-optimize corpus ledger — law-verify

   | Round | Accepted edit | Held-out pass-rate | Mining revision | Date |
   |---|---|---|---|---|
   ```

4. Create `retain.cfg`:

   ```text
   K=5
   ```

5. Add `.gitkeep` files so empty directories are tracked:

   ```bash
   REPO=$(git rev-parse --show-toplevel)
   touch "$REPO/.claude/skills/skill-optimize/corpus/law-verify/heldout/.gitkeep" \
         "$REPO/.claude/skills/skill-optimize/corpus/law-verify/candidates/.gitkeep"
   ```

6. Repeat steps 2–5 for `route-verify` (route-contract input + oracle fixtures). Use
   `$REPO`-anchored absolute paths for all `touch` commands:
   `"$REPO/.claude/skills/skill-optimize/corpus/route-verify/heldout/.gitkeep"` and
   `"$REPO/.claude/skills/skill-optimize/corpus/route-verify/candidates/.gitkeep"`.

7. Commit the corpus scaffolding (no scripts yet).

### Checklist

- [x] `corpus/law-verify/` tree present with 2 dev items (item-01, item-02)
- [x] `corpus/route-verify/` tree present with 2 dev items
- [x] `dev/item-02/oracle.swift` for each skill includes a mutation-oracle fixture (broken input must fail)
- [x] `retain.cfg` contains `K=5` for each skill
- [x] `heldout/.gitkeep` and `candidates/.gitkeep` present in each corpus tree
- [x] `ledger.md` header-only seed committed for each skill
- [x] Working tree clean after commit
- [x] `markdown-gate.sh` clean on all staged `.md` files
- [x] /code-review run; zero Must-fix findings

---

## Phase 2 — Scoring Pipeline Scripts

### Goal

Implement `score.sh`, `store-traces.sh`, `prune-traces.sh`, and `token-count.sh` — the
deterministic scoring pipeline satisfying D8 (verbatim trace storage) and D10 (K=5 retention).

### Interfaces

- **Consumes:** `corpus/<skill>/candidates/`, `corpus/<skill>/heldout/`, `corpus/<skill>/retain.cfg`
- **Produces:**
  - `scripts/score.sh <skill> <candidate-path> <N>` — emits `score.json` per held-out item; populates `candidates/round-<N>/traces/<item-id>/`
  - `scripts/store-traces.sh <skill> <round> <item-id> <artifact-kind> <content-file>` — writes one verbatim artifact file
  - `scripts/prune-traces.sh <skill>` — deletes `traces/` dirs outside K window
  - `scripts/token-count.sh <file>` — line-count proxy for I2 token tiebreak

### Prerequisites

Phase 1 checklist all `[x]`.

### Steps

1. Write `scripts/store-traces.sh`:

   ```bash
   #!/opt/homebrew/bin/bash
   set -euo pipefail
   # store-traces.sh <skill> <round> <item-id> <artifact-kind> <content-file>
   # Writes content-file into candidates/round-N/traces/item-id/kind.txt
   SKILL=$1 ROUND=$2 ITEM=$3 KIND=$4 CONTENT=$5
   REPO=$(git rev-parse --show-toplevel)
   DEST="$REPO/.claude/skills/skill-optimize/corpus/$SKILL/candidates/round-$ROUND/traces/$ITEM"
   mkdir -p "$DEST"
   cp "$CONTENT" "$DEST/$KIND.txt"
   ```

2. Write `scripts/prune-traces.sh`: reads `retain.cfg` (default K=5), enumerates
   `round-*/` directories sorted numerically, identifies all rounds outside the K-most-recent
   window, and removes their `traces/` subdirectories. Must guard non-empty before any
   `rm -rf`; `score.json` and `candidate.md` are never deleted:

   ```bash
   #!/opt/homebrew/bin/bash
   set -euo pipefail
   # prune-traces.sh <skill>
   # Deletes traces/ for rounds outside K window; preserves score.json + candidate.md
   SKILL=$1
   REPO=$(git rev-parse --show-toplevel)
   CORPUS="$REPO/.claude/skills/skill-optimize/corpus/$SKILL"
   K=5
   [[ -f "$CORPUS/retain.cfg" ]] && K=$(grep '^K=' "$CORPUS/retain.cfg" | cut -d= -f2)
   # Enumerate round dirs sorted numerically; prune all but the last K
   rounds=()
   while IFS= read -r d; do rounds+=("$d"); done < <(
     find "$CORPUS/candidates" -maxdepth 1 -name 'round-*' -type d | sort -t- -k2 -n
   )
   total=${#rounds[@]}
   keep=$K
   [[ $keep -gt $total ]] && keep=$total
   prune_count=$(( total - keep ))
   for (( i=0; i<prune_count; i++ )); do
     traces_dir="${rounds[$i]}/traces"
     [[ -n "${rounds[$i]}" && -d "$traces_dir" ]] && rm -rf "$traces_dir"
   done
   ```

3. Write `scripts/token-count.sh`: returns a JSON `{file, lines}` using `wc -l`.
   Line count is the deterministic proxy for I2 (token size tiebreak):

   ```bash
   #!/opt/homebrew/bin/bash
   set -euo pipefail
   # token-count.sh <file>
   FILE=$1
   LINES=$(wc -l < "$FILE" | tr -d ' ')
   printf '{"file":"%s","lines":%s}\n' "$FILE" "$LINES"
   ```

4. Write `scripts/score.sh`. This is the main orchestration script for the deterministic
   half of a scoring run. For each held-out item it:
   - Sets up a scratch context at a temp path
   - Invokes the subagent scoring mechanism (described in `SKILL.md` Phase 4; `score.sh`
     handles scratch-target setup, build invocation result capture, `law-verify` invocation,
     and mutation oracle invocation)
   - Calls `store-traces.sh` inline after each rollout for each artifact kind:
     `build`, `test`, `law-verify`, `oracle`
   - Aggregates per-item results into `candidates/round-<N>/score.json`

   `score.json` schema (per item): `{item, passes_correct, fails_broken, pass_rate, lm_calls, tokens}`.

   The script takes a positional `<N>` round argument matching the Interfaces block
   signature `score.sh <skill> <candidate-path> <N>`; if `<N>` is omitted it auto-detects
   the next round number from the `candidates/` directory. Build output is stored verbatim
   (D3 — full verbatim, not diagnostic-filtered).

5. Write bats tests in `tests/run-tests.sh` covering:
   - `prune-traces.sh`: K=2 prunes correctly, K=5 with only 3 rounds prunes nothing,
     boundary: last round is always preserved, non-empty guard fires on synthetic empty path
   - `store-traces.sh`: path construction from skill/round/item/kind, subsequent write
     overwrites cleanly

   Run tests with:

   ```bash
   /opt/homebrew/bin/bash "$(git rev-parse --show-toplevel)/.claude/skills/skill-optimize/tests/run-tests.sh"
   ```

6. Run `/script-review` on all four scripts; fix all Must-fix findings before continuing.

7. Commit.

### Checklist

- [x] **D8** — `score.sh` calls `store-traces.sh` for each of `build`, `test`, `law-verify`, `oracle` per rollout
- [x] **D10** — `prune-traces.sh` deletes `traces/` outside K window; `score.json` and `candidate.md` preserved for all rounds
- [x] `prune-traces.sh` guards non-empty before any `rm -rf`
- [x] `score.json` schema includes `passes_correct`, `fails_broken`, `pass_rate`, `lm_calls`, `tokens`
- [x] `retain.cfg` default K=5 used when file absent
- [x] bats tests pass for `prune-traces.sh` (K=2, K=5 boundary, prune-nothing) and `store-traces.sh`
- [x] `/script-review` clean (zero Must-fix findings) on all four scripts
- [x] All scripts have `#!/opt/homebrew/bin/bash` shebang
- [x] No `mapfile` or bare `bash` in any script
- [x] Working tree clean after commit

---

## Phase 3 — Ledger and Mining Scripts

### Goal

Implement `mine-heldout.sh` and `ledger-append.sh` — corpus maintenance and audit-trail scripts.

### Interfaces

- **Consumes:** `corpus/<skill>/heldout/`, test suite sources under `Tests/` and `Sources/`
- **Produces:**
  - `scripts/mine-heldout.sh <skill>` — regenerates `corpus/<skill>/heldout/` from the test suite
  - `scripts/ledger-append.sh <skill> <score-json-path> <summary>` — appends an accepted-edit row to `corpus/<skill>/ledger.md`

### Prerequisites

Phase 2 checklist all `[x]`.

### Steps

1. Write `scripts/mine-heldout.sh`: scans `Tests/` and example executable sources for Swift
   types that match the target skill's item shape (Root type + optic usage), extracts
   `input.md` / `oracle.swift` pairs, and writes them to `heldout/item-<N>/`. Stamps a
   `mining-revision` comment in `ledger.md` noting the git SHA of the test suite at mining
   time. Idempotent: existing items with the same signature are not duplicated.

2. Write `scripts/ledger-append.sh`: reads the `score.json` at the given path, formats a
   ledger row `| <round> | <summary> | <pass-rate> | <mining-rev> | <date> |`, and appends
   it to `corpus/<skill>/ledger.md` below the header. Validates that `score.json` is
   non-empty and contains the required fields before writing.

3. Write bats tests for `ledger-append.sh`: append produces exactly one new row, malformed
   `score.json` exits non-zero without modifying `ledger.md`.

4. Run `/script-review` on both scripts; fix all Must-fix findings.

5. Commit.

### Checklist

- [x] `mine-heldout.sh` writes `input.md` + `oracle.swift` pairs to `heldout/`
- [x] `mine-heldout.sh` stamps a `mining-revision` line in `ledger.md`
- [x] `mine-heldout.sh` is idempotent (re-run does not duplicate items)
- [x] `ledger-append.sh` appends a well-formed row to `ledger.md`
- [x] `ledger-append.sh` validates `score.json` before writing; exits non-zero on malformed input
- [x] bats tests pass for `ledger-append.sh` (append + malformed input guard)
- [x] `/script-review` clean (zero Must-fix findings) on both scripts
- [x] All scripts have `#!/opt/homebrew/bin/bash` shebang
- [x] Working tree clean after commit

---

## Phase 4 — SKILL.md Authoring

### Goal

Author `SKILL.md` for `skill-optimize` via `skill-creator`, encoding the full optimizer
loop prose including the D9 filesystem-native Reflect step, D5 admissibility constraint,
reward precedence, and human-approval gate.

### Interfaces

- **Consumes:** all scripts from Phases 2–3; corpus layout from Phase 1
- **Produces:** `.claude/skills/skill-optimize/SKILL.md`

### Prerequisites

Phase 3 checklist all `[x]`.

### Steps

1. Invoke `/skill-creator` to author `SKILL.md`. The skill `description:` field must be
   WHEN-only, third person, ≤ 500 chars.

2. `SKILL.md` must encode the following in prose (judgment half of the loop):

   a. **Invocation:** `/skill-optimize <skill-name> [--rounds R] [--samples N]`; defaults
      `R=3`, `N=3`, held-out set capped at ~5 items.

   b. **Loop steps (Baseline → Reflect → Score → Select → Repeat → Present):**
      - Baseline: score current `SKILL.md` on held-out set; record `baseline`
      - Reflect: filesystem-native proposer step (see below)
      - Score: apply candidate to scratch; run `score.sh`
      - Select: keep iff held-out pass-rate strictly improves (ties rejected)
      - Repeat: for R rounds, accumulating accepted edits
      - Present: show composed diff, per-round score deltas, flipped items; nothing committed without approval

   c. **D9 / I9 Reflect step spec:** the optimizer agent is invoked with
      `corpus/<skill>/candidates/` as its filesystem context root. The agent reads prior
      rounds' `candidate.md`, `score.json`, and trace files (`build.txt`, `test.txt`,
      `law-verify.txt`, `oracle.txt`) directly via file tools. No context-assembled transcript
      bundle is provided. The agent decides which rounds and which files to read — it is not
      given a mandatory read list or parent-selection rules. (Mirrors Meta-Harness's validated
      architecture: ~82 file reads per iteration, agent-decided scope.)

   d. **D5 admissibility constraint:** `skill-review` is a fail-closed Assert, not a metric
      term. After scoring, before selection, run `skill-review` on the candidate `SKILL.md`.
      A candidate that raises the held-out score but fails `skill-review`'s enforceable-rule
      check (from `skill-signals.sh`) is rejected outright. Admissibility failure is not
      averaged into the score and is not overridable by a large score gain.

   e. **Reward precedence (deterministic, most-decisive first):**
      1. `fails_broken` (mutation oracle) — regression → REJECT outright
      2. `passes_correct` held-out pass-rate — must strictly improve (ties rejected)
      3. `SKILL.md` token size (`token-count.sh`) — I2 final tiebreak

   f. **Human approval gate:** the composed diff, per-round score deltas, and which held-out
      items flipped pass↔fail are presented to the human. Nothing is committed without
      approval. Call `ledger-append.sh` only after human approval.

   g. **Script references by name:** `score.sh`, `store-traces.sh`, `prune-traces.sh`,
      `token-count.sh`, `mine-heldout.sh`, `ledger-append.sh`.

3. Run `/skill-review` on the authored `SKILL.md`; fix all Must-fix findings.

4. Run `skill-signals.sh` and confirm no blocking signals:

   ```bash
   /opt/homebrew/bin/bash "$(git rev-parse --show-toplevel)/.claude/skills/skill-review/scripts/skill-signals.sh" skill-optimize
   ```

5. Commit.

### Checklist

- [x] **D9** — `SKILL.md` specifies Reflect agent reads trace files via file tools from `corpus/<skill>/candidates/`; no context-assembled bundle passed
- [x] **D5** — `SKILL.md` specifies `skill-review` as fail-closed admissibility Assert; score-raising but inadmissible candidates are rejected outright
- [x] All six loop steps (Baseline, Reflect, Score, Select, Repeat, Present) present in prose
- [x] Reward precedence (`fails_broken` → `passes_correct` → token size) stated
- [x] Human approval gate specified; `ledger-append.sh` called only after approval; no auto-commit
- [x] Script references (`score.sh`, `store-traces.sh`, `prune-traces.sh`, `token-count.sh`, `mine-heldout.sh`, `ledger-append.sh`) present in prose
- [x] `/skill-creator` invoked (`SKILL.md` is not hand-written)
- [x] `/skill-review` run; zero Must-fix findings
- [x] `skill-signals.sh` exits 0 on `skill-optimize`
- [x] /code-review run; zero Must-fix findings
- [x] Working tree clean after commit

---

## Phase 5 — skill-review Regression Warn Step

### Goal

Add a low-N regression warn step to `skill-review` that runs `score.sh` at N=1 when a
covered skill's `SKILL.md` is in the staged diff, and warns (does not block) on regression.

### Interfaces

- **Consumes:** `.claude/skills/skill-review/SKILL.md` (existing); `score.sh` from Phase 2
- **Produces:** amended `.claude/skills/skill-review/SKILL.md` with new regression screen step

### Prerequisites

Phase 4 checklist all `[x]`.

### Steps

1. Read `.claude/skills/skill-review/SKILL.md` in full before editing.

2. Add a new step "Regression screen (covered skills)" after the existing dimension steps in the
   skill-review fast path. The step must:
   - Trigger only when a `SKILL.md` in the staged diff belongs to a skill that has a
     `skill-optimize` corpus directory (i.e., `corpus/<skill-name>/` exists)
   - Call `score.sh <skill> <candidate-path> 1` on the candidate at N=1
   - Emit a **warn** (not block) if the N=1 pass-rate is below the last recorded baseline
     in `corpus/<skill>/ledger.md`
   - Record the screen result in the review recommendation table under a "Regression screen"
     row (value: `pass` / `warn(<delta>)` / `skip (no corpus)`)
   - Consistent with "commit is ground truth, review warns" precedent
     (feedback-plan-implement-review-blocking)

3. Run `/skill-review` on the amended `SKILL.md`; fix all Must-fix findings.

4. Run `skill-signals.sh` on `skill-review`:

   ```bash
   /opt/homebrew/bin/bash "$(git rev-parse --show-toplevel)/.claude/skills/skill-review/scripts/skill-signals.sh" skill-review
   ```

5. Commit.

### Checklist

- [x] Regression screen step added to `skill-review` SKILL.md
- [x] Step is warn-not-block
- [x] Step triggers only for skills with a `skill-optimize` corpus directory
- [x] Recommendation table row documented (`pass` / `warn(<delta>)` / `skip (no corpus)`)
- [x] `/skill-review` run on amended `skill-review` SKILL.md; zero Must-fix findings
- [x] `skill-signals.sh` exits 0 on `skill-review`
- [x] /code-review run; zero Must-fix findings
- [x] Working tree clean after commit

---

## Phase 6 — Exports, Docs, CHANGELOG

### Goal

Add CHANGELOG entries, run context-review, and verify skill registration.

### Prerequisites

Phase 5 checklist all `[x]`.

### Steps

1. Run `/context-review`; resolve all Must-fix items.
   - `CLAUDE.md` must remain ≤ 100 lines; do not add `skill-optimize` unless it belongs in
     the map-level reference (skills are invoked by name; they do not all need entries).
   - All skill `description:` fields must be WHEN-only, third person, ≤ 500 chars.

2. Add a CHANGELOG entry for this plan describing: skill-optimize loop, D8–D10 trace
   infrastructure, D5 admissibility, S1 corpus scaffolding (law-verify, route-verify),
   and the skill-review regression warn step.

3. Confirm `skill-optimize` does not need an entry in `.claude/scripts/INDEX.md` — shared
   scripts go in INDEX, not skills. Add any shared helper scripts from this plan to INDEX
   if they are callable outside the skill package.

4. Run `markdown-gate.sh` on all staged `.md` files:

   ```bash
   /opt/homebrew/bin/bash "$(git rev-parse --show-toplevel)/.claude/skills/git-commit/scripts/markdown-gate.sh"
   ```

5. Run `check-doc-links.sh` on all staged `.md` files:

   ```bash
   REPO=$(git rev-parse --show-toplevel)
   /opt/homebrew/bin/bash "$REPO/.claude/scripts/check-doc-links.sh" \
     $(git diff --cached --name-only -- '*.md')
   ```

6. Commit.

### Checklist

- [x] CHANGELOG entry added for this plan
- [x] CHANGELOG entries verified for all prior phases (Phases 1–5) with missing entries added
- [x] Overall-progress tables in CHANGELOG.md updated
- [x] `/context-review` run; all Must-fix items resolved
- [x] Stale CLAUDE.md skill references reviewed and confirmed current or removed
- [x] `markdown-gate.sh` clean on all staged `.md` files
- [x] `check-doc-links.sh` clean on all staged `.md` files
- [x] /code-review run; zero Must-fix findings
- [x] Working tree clean after commit

---

## Phase 7 — Commit & Tag

### Goal

Create the plan-final commit on the feature branch. The annotated release tag is not
created here — it is computed at land from the header `Release:` kind.

### Prerequisites

Phase 6 checklist all `[x]`.

### Steps

1. `git status` — confirm working tree is clean.
2. Stage any files not yet committed.
3. Commit with message:

   ```text
   Plan 2026-08-06-skill-optimize-validation-gated-skill-optimizer-with-trace-aware-proposer · Phase 7 — Commit & Tag

   Delivers skill-optimize skill package: validation-gated optimizer loop with
   verbatim trace storage (D8), filesystem-native Reflect agent (D9, I9), K=5
   prune-traces rolling window (D10), S1 corpus scaffolding for law-verify and
   route-verify, and additive low-N regression warn step in skill-review.
   Structural moves (I5–I8) and S2 corpus (inductive-keypath, swift-testing-pro)
   are follow-on plans.
   Release kind: patch (version assigned at land)
   ```

4. Do **not** create a release annotated tag on this branch. The land path computes and
   stamps the version on the master merge commit.

### Checklist

- [x] Working tree clean after final commit
- [x] Commit message names plan label and release kind
- [x] No release annotated tag created on this branch
- [x] Header still has `> **Release:** patch` and `> **Landed:** _assigned at land_`

---

## Open Questions

1. **Trace retention K calibration for S1** — K=5 is the default; the first S1 run should
   measure whether five rounds of history is adequate for the proposer to detect oscillation
   in `law-verify` / `route-verify`. May warrant a `retain.cfg` override on first run.

2. **File count per Reflect iteration** — estimated ~100 files (K=5 × 5 items × 4 artifacts).
   Confirm the optimizer agent's performance and prompt budget fit within the workflow
   harness concurrency cap before scaling to S2.

3. **Structural moves scope in S1** — `promote-to-workflow` candidates deferred from S1;
   confirm at structural-moves follow-on plan whether S1 results justify including them in
   S2 alongside `extract-to-script`.

4. **Route-contract authoring burden for extracts (I7)** — can `script-extract` session-mode
   emit a `route-verify` contract stub, or must it be hand-authored per S1 skill? Resolved
   at structural-moves follow-on plan.

5. **Composition order for prose + structural winners in the same round** — apply
   sequentially and re-score, or compose and re-score once? Resolved at structural-moves
   follow-on plan against S1 empirical results.

6. **Cost-win threshold for structural moves (I6)** — absolute `lm_calls` delta vs
   per-item stderr band; measured at S1 plan time and resolved at structural-moves
   follow-on plan.

---

## Implementation History

- `aae1249d` Plan 2026-08-06-skill-optimize · Phase 0 — Housekeeping
- `709532d2` Plan 2026-08-06-skill-optimize · Phase 1 — Corpus Scaffolding
- `cb31aee6` Plan 2026-08-06-skill-optimize · Phase 2 — Scoring Pipeline Scripts
- `2e45f609` Plan 2026-08-06-skill-optimize · Phase 2 ledger — mark checklist [x]
- `759a3f15` Plan 2026-08-06-skill-optimize · Phase 3 — Ledger and Mining Scripts
- `95a049d6` Plan 2026-08-06-skill-optimize · Phase 3 ledger — mark checklist [x]
- `ed578768` Plan 2026-08-06-skill-optimize · Phase 4 — SKILL.md Authoring
- `2bc69c8a` Plan 2026-08-06-skill-optimize · Phase 4 — mark final checklist item complete
- `4676aa4f` Plan 2026-08-06-skill-optimize · Phase 5 — skill-review Regression Warn Step
- `bc601e25` Plan 2026-08-06-skill-optimize · Phase 6 — Exports, Docs, CHANGELOG
- `1ff72bdb` Plan 2026-08-06-skill-optimize · Phase 6 — checklist finalize (code-review gate)
- `b4333935` Plan 2026-08-06-skill-optimize-validation-gated-skill-optimizer-with-trace-aware-proposer · Phase 7 — Commit & Tag
