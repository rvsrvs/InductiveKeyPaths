# skill-review-sweep

> **Release:** patch
> **Landed:** 0.4.34
>
> Generated projection of the `kind:plan` git-bug graph — do not edit by hand.
> Regenerate with `plan-project.sh plan <id>`; edit the bug, not the generated projection.

---

## Overview

Add `skill-review-sweep`: a one-skill-per-turn loop that dual-dispatches the
existing `skill-review` unit skill over either an explicit name list or
`--all` first-party skills. It is the `issue-fix-sweep` analog for reviews.
Enumeration is a script; resume is a checkpoint (reviews do not consume items).
There is no `skill-review-sweep` workflow.

The analog pair (`issue-fix`, `issue-fix-sweep`) and
`skill-creator/references/sweep-loop.md` already landed on this branch
(rewrap commit, rewritten across the wave-4 rebase). This plan consumes
them; it does not re-author them.

This branch is rebased onto wave-4 (`0.4.33`, slot-3). Wave-4 landed
bash-length extracts and the workflow-test `--dry-run`/`--fixture`
driver, and it also inlined `skill-creator` (deleted `sdo-audit`,
`verification-loop`, `scaffold-skill.sh`, and split skill-review rule
files). **D7** keeps the recut skill-creator / skill-review tree and
slot-3's testing/script work. Implementation assumes that overlay;
it does not re-litigate it.

### Delivered vs. deferred

| Area | Prior end state | This plan end state |
|---|---|---|
| Unit review | `skill-review` reviews one skill | Unchanged |
| Multi-skill review | Hand-rolled or one-off | `skill-review-sweep` (`--all` XOR names) |
| Sweep template | `issue-fix-sweep` + `sweep-loop.md` | Cited, not forked |
| skill-creator / skill-review | Recut job map + `sdo-audit` / `verification-loop`; scriptability + decomposition families | Unchanged (D7) |
| Workflow test runner | Wave-4 `run-tests.sh` + `run-tests-*-lib.sh` | Unchanged (D7) |
| `pfw-*` / fixtures | Not in first-party catalog | Never enumerated |
| Auto-apply Must-fixes | Not offered | Still not offered |

### Unchanged behaviors

- `skill-review` one-skill invocation, signals, **recut** rule families
  (`scriptability` + `decomposition`, not a single `complexity.md`), and
  workflow pair (`target` + `skillDir`; Rhai `when_to_use`)
- `issue-fix` / `issue-fix-sweep` analog pair and `enumerate-bugs.sh`
- Recut `skill-creator` (six-step map, `scaffold-skill.sh`, `anatomy.md`,
  `quality-dimensions.md`) plus standalone `sdo-audit` and
  `verification-loop`
- Wave-4 `run-tests.sh` `--dry-run` / `--fixture` driver and
  `run-tests-*-lib.sh` (sweep-retirement and `skillDir`/`projectDir`
  contracts already live there)
- `bash-length` and other wave-4 script extracts
- `sdo-audit` and `for-each`
- Public Swift optic API, macros, and operators
- `Package.swift` dependencies
- Open length bugs `fc8a01c8` and `72402e65`

---

## Non-Goals

- Auto-applying `skill-review` Must-fixes
- A `skill-review-sweep.js` / `.rhai` pair
- Reviewing `pfw-*` vendor skills or `skill-review/tests/fixtures`
- Silent default of `--all` when the invocation has no selection
- Changing `skill-review` rule families or its workflow (recut families
  stay; do not re-merge them into `complexity.md`)
- Re-inlining `skill-creator` or deleting `sdo-audit` / `verification-loop`
- Replacing the wave-4 workflow-test driver with a second `*-contracts.sh`
  suite
- Restoring `gh-pr-create --tag` / `parse-args.sh` (out of this plan)
- Folding `sdo-audit` into the sweep
- Closing bash-length bugs `fc8a01c8` / `72402e65`
- Staging `plans/INDEX.md` on the feature branch

---

## Risks & Mitigations

| Risk | Likelihood | Mitigation |
|---|---|---|
| `--all` is ~72 full reviews; timeout or context blow-up | High | List form is the iteration path; `--all` is audit-only; checkpoint resume |
| `skill-review` graphy-ness flags the turn loop | Med | One-sentence sequential-halt exception in the skill body citing `sweep-loop.md` |
| `--changed` is flaky vs worktree paths | Med | Stub `git` in bats; if it blocks Phase 1, drop `--changed` from that phase and record a follow-up |
| Later rebase onto master re-applies the wave-4 skill-creator inline | Med | Re-apply D7 (keep recut files + wave-4 runner); never take master's 275-line `skill-creator/SKILL.md` |

---

## Global Constraints

- Swift 6 strict concurrency — all types `Sendable` or explicitly isolated
- `-warnings-as-errors` on all targets — warnings are build failures
- No `Combine` — `async`/`await` only
- No force unwraps
- No `@escaping` closures outside macro targets (see `coding-standards`)
- Brew bash 5 only (`#!/opt/homebrew/bin/bash`); no `Package.swift` dependency changes
- Bundled scripts locate own resources via `BASH_SOURCE` (Bucket 2)
- Feature branch never stages `plans/INDEX.md`
- First-party skills only: never emit `pfw-*`, fixture skills, or `skill-review-sweep` itself

## Decision Log

| ID | Decision | Context | Options considered | Outcome |
|---|---|---|---|---|
| D1 | Selection XOR | 72 skills × ~15 agents | Silent `--all` / names only / `--all` XOR names | `--all` XOR a non-empty name list; neither or both fail closed |
| D2 | First-party universe | Vendor `pfw-*` and fixtures are not ours | Review everything / skip vendor only / skip vendor+fixtures+self | Skip `pfw-*`, fixtures, and `skill-review-sweep` |
| D3 | Checkpoint resume | Reviews do not consume items | Re-enumerate like bugs / checkpoint | `.claude/checkpoints/skill-review-sweep.md` |
| D4 | No sweep workflow | Nested workflow N/A on Grok; altitude | Mega-workflow / enumerate-only workflow / skill loop | Skill loop; dual-dispatch `skill-review` |
| D5 | Cite `sweep-loop.md` | Analog pair already landed | Fork protocol / cite | Cite; do not rewrite `issue-fix-sweep` |
| D6 | Release | Tooling-only; no library surface | major / minor / patch | `patch` |
| D7 | Recut + wave-4 overlay | Rebase onto slot-3 `0.4.33` conflicted | Take master's inline creator / take slot2 runner / overlay | Recut creator+review; wave-4 tests+scripts |

### D1 — Selection XOR

An empty invocation must not start a 72-skill run. `--all` plus names is
ambiguous. The enumerator exits non-zero in both cases. Optional
`--changed`, `--portable`, and `--skip` apply only to `--all`.

```bash
# fail closed
enumerate-skills.sh
enumerate-skills.sh --all issue-fix

# ok
enumerate-skills.sh --all
enumerate-skills.sh issue-fix skill-review
```

### D2 — First-party universe

`--all` walks `*/SKILL.md` under `--dir` (default: sibling of this skill).
Named skills that are missing, `pfw-*`, or fixtures fail closed — they are
not silently skipped.

### D3 — Checkpoint resume

`issue-fix-sweep` re-enumerates because closed bugs disappear. A reviewed
skill is still present. After each unit completion the name and verdict are
appended to `.claude/checkpoints/skill-review-sweep.md`. The next enumerate
passes `--done .claude/checkpoints/skill-review-sweep.md`. Delete the
checkpoint after the final table.

### D4 — No sweep workflow

`workflow-review` altitude rejects a workflow that never fans out. Grok
cannot nest workflows. The sweep skill launches `skill-review` (JS or Rhai)
and STOPs. That is a sequential-halt orchestrator, not a promote candidate.

### D5 — Cite the analog, do not fork it

Turn protocol lives in `skill-creator/references/sweep-loop.md`. Phase 4 may
tighten `sweep-loop.md` if implementation finds a gap. Do not copy the loop into a
second reference.

### D6 — Release kind

No public Swift surface. Land computes the concrete tag from `patch`.

### D7 — Recut skill-creator / skill-review; wave-4 tests and scripts

Wave-4 land (`#249`) extracted bash-length helpers and split
`.claude/workflows/tests/run-tests.sh` into a `--dry-run`/`--fixture`
driver plus `run-tests-*-lib.sh`. The same land also inlined
`skill-creator` and collapsed skill-review's `scriptability` +
`decomposition` families back into `complexity.md`.

This branch keeps **both** intended sides:

| Keep | Do not keep |
|---|---|
| Recut `skill-creator` job map, `scaffold-skill.sh`, `anatomy.md`, `quality-dimensions.md` | Master's 275-line inlined `skill-creator/SKILL.md` |
| Standalone `sdo-audit` and `verification-loop` | Deleting those skills again |
| Recut skill-review families + JS/Rhai keys + `skillDir` / `when_to_use` | `complexity.md` as the sole family |
| Wave-4 runner, `run-tests.bats`, `bash-length`, project-create lib split | A second immediate-execute `*-contracts.sh` suite |
| Analog-pair `skillDir`/`projectDir` and sweep-retirement contracts in `run-tests-contracts-lib.sh` | Contracts that still require `issue-fix-sweep.js` |

`gh-pr-create --tag` / `parse-args.sh` is **not** restored here.

Phase 1 scaffolds with `skill-creator/scripts/scaffold-skill.sh`. If that
script is missing, **stop** — do not invent a mkdir fallback; the D7
overlay is incomplete.

Phase 3 adds `skill-review-sweep` catalog rows **without** dropping
`sdo-audit`, `verification-loop`, or `bash-length`.

---

## Architectural Notes

- Selection is `--all` XOR names. Empty invocation fails closed.
- `--all` is first-party only: no `pfw-*`, no fixtures, no self.
- Checkpoint path is `.claude/checkpoints/skill-review-sweep.md`.
- Dual-dispatch `skill-review` with
  `skillDir: '${CLAUDE_SKILL_DIR}/../skill-review'` (recut Rhai/JS).
- No `skill-review-sweep` workflow pair.
- D7 overlay is the working-tree baseline: recut creator/review, wave-4
  workflow tests. New enumerator tests stay skill-local
  (`skill-review-sweep/tests/run-tests.sh`); do not fold them into
  `.claude/workflows/tests/`.

---

## Traceability

| Goal / requirement | Phase(s) | Key tasks | Verification |
|---|---|---|---|
| Enumerate `--all` XOR names | 1 | `enumerate-skills.sh` + bats | `enumerate-skills.bats` |
| First-party only | 1 | Skip `pfw-*` / fixtures / self | Same bats |
| Checkpoint subtract | 1–2 | `--done` + skill turn protocol | bats + skill-review |
| Thin sweep skill | 2 | SKILL.md citing `sweep-loop.md` | `skill-signals.sh` + `skill-review` |
| Catalog discoverability | 3 | AGENTS.md, categories.md, Related Skills (keep D7 rows) | grep / graph refresh |
| Docs + review | 4 | CHANGELOG, Evolution table, recut `skill-review`, `/context-review` | Exports checklist |
| Recut + wave-4 overlay | — (D7, pre-phase) | Restored creator/review; kept runner | `scaffold-skill.sh` present; `run-tests.sh --dry-run` |

---

## Phases at a Glance

| Phase | Status |
|---|---|
| phase-1 | [x] complete |
| phase-2 | [x] complete |
| phase-3 | [x] complete |
| phase-4 | [x] complete |
| phase-5 | [x] complete |

---

## Phase `phase-1` — [x]

> **Depends on:** _none (root)_

### Goal

Ship `enumerate-skills.sh` with bats that lock selection XOR, first-party
exclusion, and `--done`.

### Interfaces

- **Consumes:** `sweep-loop.md` enumerator rules; `issue-fix-sweep` script
  shape as analog; recut `skill-creator/scripts/scaffold-skill.sh` (D7)
- **Produces:**
  `.claude/skills/skill-review-sweep/scripts/enumerate-skills.sh`,
  `.claude/skills/skill-review-sweep/tests/enumerate-skills.bats`,
  `tests/run-tests.sh`

### Prerequisites

Analog pair on this branch. Recut `scaffold-skill.sh` present (D7).
No Phase 0.

### Judge

- `enumerate-skills.bats` — XOR: no args and `--all` plus a name both exit
  non-zero
- `enumerate-skills.bats` — `--all` omits `pfw-*`, fixtures, and
  `skill-review-sweep`
- `enumerate-skills.bats` — named `pfw-*` or missing name exits non-zero
- `enumerate-skills.bats` — `--done` subtracts names; remaining order is
  stable

> These must fail (RED) before the implementation steps begin and pass
> (GREEN) after.

### Steps

1. Scaffold `.claude/skills/skill-review-sweep/` via
   `skill-creator/scripts/scaffold-skill.sh skill-review-sweep --with-scripts`
   (D7 — halt if the scaffold script is missing).
2. Write `scripts/enumerate-skills.sh` (Bucket 2 `BASH_SOURCE`):

   ```bash
   enumerate-skills.sh [--all] [--dir DIR] [--done FILE] [--changed]
                      [--portable] [--skip NAME] [name ...]
   ```

   Stdout: `TOTAL<TAB>n` then `name<TAB>path`. `--changed` / `--portable` /
   `--skip` apply only with `--all`.
3. Write bats against a fixture skills tree (stub enumerator/`git` as
   needed). If `--changed` cannot be made hermetic, drop it from this phase
   and note the follow-up in Phase 4 Open Questions.
4. Run `tests/run-tests.sh`. Require green.

### Checklist

- [x] `enumerate-skills.sh` exists and implements D1–D2
- [x] `enumerate-skills.bats` covers XOR, first-party skip, named fail-closed,
      `--done`
- [x] Verified by — `.claude/skills/skill-review-sweep/tests/enumerate-skills.bats`
- [x] `tests/run-tests.sh` green
- [x] `/script-review` on the new scripts; zero Must-fix
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `code-review` skill (low effort) run; violations fixed

---

## Phase `phase-2` — [x]

> **Depends on:** phase-1

### Goal

Write the thin `skill-review-sweep` wrap: checkpoint turn protocol, dual-dispatch
`skill-review`, cite `sweep-loop.md`.

### Interfaces

- **Consumes:** Phase 1 enumerator; `sweep-loop.md`; recut `skill-review`
  workflow args `{ target, skillDir }` (D7)
- **Produces:** `.claude/skills/skill-review-sweep/SKILL.md`

### Prerequisites

Phase 1 checklist all `[x]`.

### Judge

- `skill-signals.sh skill-review-sweep` — blocking set clean
  (`FRONTMATTER_PRESENT`, `NAME_MATCHES_DIR`, `DESCRIPTION_PRESENT`,
  `DESC_THIRD_PERSON`, `DESC_NUANCE_HITS=0`, `DESC_CHARS≤500`,
  `BODY_WORDS≤3000`, `STEP_SEQUENCE_OK`, empty `UNREFERENCED_RESOURCES`,
  `VALE_ERRORS=0`)
- Description is WHEN-only and names sweep / `--all` / list triggers

> These must fail (RED) before the body is treated complete and pass
> (GREEN) after.

### Steps

1. Write `SKILL.md`: SDO description; cite
   `${CLAUDE_SKILL_DIR}/../skill-creator/references/sweep-loop.md`;
   one-sentence sequential-halt exception (D4).
2. Every turn: post last `{verdict, findings}` → run enumerator (pass
   `--all` or names and `--done` checkpoint) → announce → dual-dispatch
   `skill-review` → **STOP**.
3. Checkpoint: `.claude/checkpoints/skill-review-sweep.md`. Delete after
   the final aggregate table.
4. Args: `{ target, skillDir: '${CLAUDE_SKILL_DIR}/../skill-review' }`.
   Detect harness via Bucket 4 degrade-if-absent.

### Checklist

- [x] `SKILL.md` cites `sweep-loop.md` and does not inline 13 rule families
- [x] Dual-dispatch table for `skill-review` JS / Rhai
- [x] Checkpoint path and `--done` wiring documented
- [x] Verified by — `skill-review/scripts/skill-signals.sh skill-review-sweep`
- [x] `/script-review` if Phase 2 touches scripts; zero Must-fix
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `code-review` skill (low effort) run; violations fixed

---

## Phase `phase-3` — [x]

> **Depends on:** phase-2

### Goal

Make the skill discoverable and refresh local invocation graphs.

### Interfaces

- **Consumes:** Phase 2 `SKILL.md`
- **Produces:** catalog rows and `assets/graph.{mmd,png}`

### Prerequisites

Phase 2 checklist all `[x]`.

### Judge

- `AGENTS.md` orch table contains a `skill-review-sweep` row
- `skill-graph/references/categories.md` orch table contains
  `skill-review-sweep`
- `skill-review/SKILL.md` Related Skills points at the sweep

> These must fail (RED) before the catalog edits and pass (GREEN) after.

### Steps

1. Add `AGENTS.md` orch row (WHEN-only). Keep existing `sdo-audit`,
   `verification-loop`, and `bash-length` rows (D7).
2. Add `skill-graph/references/categories.md` orch row. Do not add a
   category. Keep `sdo-audit` / `verification-loop`.
3. Add Related Skills on the recut `skill-review` (scriptability +
   decomposition families).
4. Add `.grok/rules/02-skills.md` dual-dispatch _caller_ mention. Do not
   add a workflow README row. Keep the `sdo-audit` /
   `verification-loop` trigger rows.
5. Run `skill-review/scripts/refresh-graph.sh` for `skill-review-sweep`
   and `skill-review`.

### Checklist

- [x] `AGENTS.md` orch row present
- [x] `categories.md` orch row present
- [x] `skill-review` Related Skills updated
- [x] `.grok/rules/02-skills.md` updated
- [x] Local graphs refreshed
- [x] Verified by — grep of the three catalog files
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `code-review` skill (low effort) run; violations fixed

---

## Phase `phase-4` — [x]

> **Depends on:** phase-3

### Goal

Record the CHANGELOG entry, run `/skill-review` on the new skill, run
`/context-review`, and tighten `sweep-loop.md` only if implementation
found a gap.

### Prerequisites

Phase 3 checklist all `[x]`.

> Judge: exempt — documentation and export phase.

### Steps

1. No new public Swift symbols — skip DocC / Vision optic edits
   (checklist N/A lines below).
2. Run `/skill-review skill-review-sweep` against the **recut** families
   (scriptability + decomposition). Resolve Must-fix. Apply Should-fix
   that would be cloned by later sweeps. Do not "fix" `skill-creator`
   back to the inlined 275-line form.
3. Run `/context-review`; resolve all Must-fix items before proceeding.
   CLAUDE.md stays a map (no duplicated skill procedures). Phase 3
   writes AGENTS.md by construction — this review is not optional.
4. Confirm the new skill was created via `skill-creator` (Phase 1
   scaffold); update CLAUDE.md if the skill-map needs a row.
5. Remove any stale skill references from CLAUDE.md.
6. Add a CHANGELOG entry covering Phases 1–3.
7. Update the CHANGELOG "Evolution series — overall progress" table
   with a row for this plan (peer tooling plans add a row here).
8. If `--changed` was dropped in Phase 1, file or record the follow-up
   here — do not expand scope.

### Checklist

- [x] `/skill-review skill-review-sweep` Ready or only accepted Should-fix
- [x] New skills created (invoked `skill-creator`); CLAUDE.md updated if
      needed — Phase 1 scaffolds; this phase confirms the skill-map /
      CLAUDE.md obligation
- [x] `/context-review` run; all Must-fix items resolved
- [x] Stale skill references removed from CLAUDE.md
- [x] CHANGELOG entries added for all phases
- [x] Evolution series overall-progress table in CHANGELOG.md updated
- [x] All new public symbols have DocC comments — N/A: no public Swift API
- [x] Vision.md reflects current API — N/A: no Vision.md / Swift DocC edits
- [x] `sweep-loop.md` updated only if a real gap was found
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `code-review` skill (low effort) run; violations fixed

---

## Phase `phase-5` — [x]

> **Depends on:** phase-4

### Goal

Create the plan-final commit on the feature branch. The annotated release
tag is not created here — it is computed at land from the header `Release:`
kind and origin's max tag.

### Prerequisites

Phase 4 checklist all `[x]`.

> Judge: exempt — commit-and-tag phase has no testable unit.

### Steps

1. `git status` — confirm working tree is clean (or only intentional final
   files).
2. Stage any files not yet committed. Do not stage `plans/INDEX.md`.
3. Commit with message naming the plan **label**, not an invented version:

   ```text
   Plan 2026-08-14-skill-review-sweep · Phase 5 — Commit & Tag

   skill-review-sweep: --all XOR names, first-party only, checkpoint resume.
   Release kind: patch (concrete version assigned at land)
   ```

4. Do **not** run `git tag -a` on the feature branch. Land /
   `plan-tag-on-merge` stamps the version on the master merge commit and
   fills `> **Landed:** X.Y.Z`.

### Checklist

- [x] Working tree clean after final commit
- [x] Commit message names plan label and release kind
- [x] No release annotated tag created on this branch
- [x] Header still has `> **Release:** patch` and
      `> **Landed:** _assigned at land_`

---

## Open Questions

None from the interview. If Phase 1 drops `--changed`, record the follow-up
in the Phase 4 CHANGELOG note rather than expanding this plan.

`gh-pr-create --tag` is out of scope (D7). A later rebase that re-inlines
`skill-creator` is a D7 re-apply, not a new plan.
