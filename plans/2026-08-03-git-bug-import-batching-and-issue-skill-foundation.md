# git-bug Import Batching and Issue Skill Foundation

> **Release:** patch
> **Landed:** 0.3.36
>
> Generated projection of the `kind:plan` git-bug graph — do not edit by hand.
> Regenerate with `plan-project.sh plan <id>`; edit the bug, not the generated projection.

---

## Overview

This plan fixes the plan-import.sh bulk-import hang by batching all git-bug CRDT ops for a single plan under one `with_gitbug_lock` acquisition (Phase 1–2), reducing lock acquisitions from ~300 to ~30 for a 30-plan store. It simultaneously establishes a canonical, agent-facing issue lifecycle interface: `issue-create.sh` becomes the single create path for both `kind:bug` and `kind:plan`; `issue-triage` and `issue-review` skills provide the enumerate/update/close interface. The budget ceiling for hold_ms is tightened from 2000ms to 500ms based on measured p95=98ms. Five design-question bugs are closed and two accepted residuals are re-confirmed. No Swift source or Package.swift changes.

### Delivered vs. deferred

| | Prior plan end state | This plan end state |
|---|---|---|
| Import batching | ~300 separate lock acquisitions for 30 plans | ~30 (one per plan via `plan-bug.sh cmd_import`) |
| Issue create interface | `file-bug.sh` (bugs) + `plan-bug.sh cmd_new/cmd_phase_add` (plans), not unified | `issue-create.sh` — canonical path for both kinds |
| Issue lifecycle skills | None (`log-bug` creates; update/close are ad-hoc prompts) | `issue-triage` + `issue-review` skills |
| CS hold budget | Seed 2000ms (unmeasured) | 500ms (5× measured p95=98ms) |
| Design-question bugs | 5 open (`2cb3dcc`, `8dff2fd`, `c67c8ea`, `aecd3af`, `251d036`) | 3 closed (`2cb3dcc`, `8dff2fd`, `c67c8ea`); `aecd3af` and `251d036` re-confirmed as accepted residuals |

### Unchanged behaviors

- All existing `plan-bug.sh` public subcommands (`new`, `phase-add`, `phase-status`, `land`, `finish-land`) — interfaces and behavior unchanged; `close_plan_bug` is a private helper called by `land`/`finish-land`, not a public subcommand
- `file-bug.sh` internals unchanged; `issue-create.sh --kind bug` delegates to it without modification
- `plan-import.sh` parse logic (slug/release/type extraction from `plans/*.md`) unchanged; only the store-write delegation path changes
- All existing lock contracts: `with_store_lock` / `with_gitbug_lock`, no-nested-re-entry rule
- `plan-bug-enumerate.sh` and all read-path scripts unchanged
- No Swift public API, type, operator, or Package.swift changes

---

## Non-Goals

- Upgrading or replacing git-bug (stay on 0.10.1; work around upstream limits)
- Making `issue-triage` fully deterministic — agent dispatch is the right pattern for severity classification
- CI integration of the CS budget gate — on-demand + PR checklist (settled by `8dff2fd`)
- Auto-pruning draft plan-bug pollution — operator-recovery path only (`251d036` accepted residual)
- Any Swift source or Package.swift changes
- Migrating existing bugs to `issue-review.sh` retroactively

---

## Risks & Mitigations

| Risk | Likelihood | Mitigation |
|---|---|---|
| `cmd_import` phases-file format drifts from `plan-bug.sh` grammar | Med | Phases-file format explicitly documented in Phase 1 (newline-delimited `<node> <state> <deps>`); bats round-trip fixture covers format contract |
| 500ms hold ceiling false-positive on heavily loaded developer machine | Low | `GITBUG_CS_HOLD_P95_MAX_MS` env-override documented in `check-gitbug-cs-budget.sh`; re-measurable on new hardware |
| `plan-import.bats` mock target changes from `plan-bug.sh cmd_new` to `issue-create.sh` | Low | Phase 2 owns this update explicitly; old tests removed, new mocks added atomically |
| `issue-triage` agent dispatch burns tokens on large open-bug stores | Med | Skill documents max-open-bugs advisory; enumerate via `--kind bug` to exclude kind:plan from input |
| `issue-review.sh --close` followed by immediate read returns stale bleve state | Low | Verification reads use refs path (`plan-bug-enumerate.sh`), not bleve `git bug ls` |

---

## Global Constraints

- Brew bash-5 only (`#!/opt/homebrew/bin/bash`) for all scripts — no Python, no Perl, no stock `/bin/bash`
- All `git bug` store ops route through `with_store_lock` / `with_gitbug_lock`; no bare `git bug` in scripts outside approved helpers
- No nested re-entry: a body under outer lock must not call `with_store_lock` again
- `plan-import.sh` must not hold the store lock when calling `plan-bug.sh` subprocesses (child deadlock rule)
- New bats suites listed in `.claude/scripts/tests/run-tests.sh` (explicit aggregator)
- `plans/INDEX.md` never staged on feature branches — master-only post-merge fill
- Zero Swift warnings; no Package.swift changes

---

## Decision Log

| ID | Decision | Context | Options considered | Outcome |
|---|---|---|---|---|
| D1 | `issue-create.sh` is canonical create path for both kind:bug and kind:plan | Bug and plan creation used different scripts with no unified interface; agents needed to know which internal script to call | Extend file-bug.sh; extend plan-bug.sh cmd_new; new thin skill script | New skill script — provides discoverable interface without mutating existing commands' contracts |
| D2 | `plan-bug.sh cmd_import` batches all CRDT ops under one `with_gitbug_lock` | N+1 separate lock acquisitions per plan; p95 wait=4298ms under contention; math: 150 hits × 4298ms ≈ 644s | Shell-out chain (current); new lib extract; cmd_import in plan-bug.sh | cmd_import — stays in plan-bug.sh (already the CRDT driver); phases-file avoids arg-length limits |
| D3 | `issue-triage` uses agent dispatch, not a deterministic script | Component grouping and P0–P3 severity classification require cross-bug judgment about label semantics | Deterministic grouper script; agent dispatch | Agent dispatch — fits the skill/workflow router rule; determinism is a Non-Goal |
| D4 | Hold budget ceiling 500ms (5× measured p95=98ms) | CS plan left seed at 2000ms (unmeasured); `2cb3dcc` asked to measure and set | Keep 2000ms; 500ms; 300ms | 500ms — leaves 5× headroom on developer hardware without CI; env-override available |
| D5 | Wait budget 200ms unchanged | Under import-campaign load, per-acquisition wait will exceed 200ms but total queue depth drops 10× | Raise; lower; remove | Unchanged — correct single-user regression detector; campaign-load is addressed by queue-depth reduction, not per-wait reduction |
| D6 | `plan-import.sh` remains the parsing loop; delegates only store writes to `issue-create.sh` | Alternatives risk merging parse + write concerns or eliminating useful separation | Merge into issue-create.sh; keep plan-import.sh as thin loop; eliminate plan-import.sh | Keep plan-import.sh as parsing loop — file→bug parsing logic belongs here; write delegation is the minimal change |
| D7 | `issue-review.sh` one-mutation-per-call (short CS, each ≤2 CLIs) | Review operations are interactive; each mutation is an independent agent decision | Batch multiple mutations per call; one-call | One-mutation-per-call — matches interactive use; each op acquires and releases the lock independently |

### D1 — `issue-create.sh` as canonical create path

`file-bug.sh` and `plan-bug.sh` have grown organically and expose store internals directly to agents. Agents called whichever script they knew about, with no documented policy. `issue-create.sh` becomes the documented, SKILL.md-referenced entry point for both kinds. The SKILL.md explicitly instructs: "never call `file-bug.sh` or `plan-bug.sh` directly for creation — always go through `issue-create.sh`." For `kind:bug` it delegates to `file-bug.sh` unchanged; for `kind:plan` it calls `plan-bug.sh import`. Existing scripts that call the underlying helpers directly are not broken — only agent-facing documentation changes.

```bash
# New canonical pattern for bugs:
issue-create.sh --kind bug --title "..." --label priority:high

# New canonical pattern for plans (replaces plan-import.sh inner loop body):
issue-create.sh --kind plan --slug "$slug" --phases-file "$phases_file" \
                --release "$release" --type "$type"
```

### D2 — `plan-bug.sh cmd_import` batch strategy

The current `plan-import.sh` import loop calls `plan-bug.sh cmd_new` once, then `plan-bug.sh cmd_phase_add` for every phase record — each call independently acquires the store lock. For a typical plan with 8 phases and 2 labels, that is ~11 separate lock acquisitions per plan; for 30 plans, ~330 total. Under any concurrent git-bug activity (e.g. triage, review, enumeration), each waits. The bench measured p95 wait=4298ms per acquisition; the math is 150 contentious hits × 4298ms ≈ 644s of pure waiting. `cmd_import` moves all ops — `bug new` + `label new` × N + `comment new` × N — inside a single `with_gitbug_lock` body. The multi-same-process bench confirmed this is 6–45× faster at contention level 4. The phases-file argument (newline-delimited, one `<node> <state> <deps>` per line) avoids command-line argument length limits for large plans.

### D3 — Agent dispatch for `issue-triage`

Component grouping requires reading label prefixes, title keywords, and cross-bug relationships to assign meaningful component buckets. P0–P3 severity assignment requires interpreting "blocking", "data-loss", "performance regression" signals against their context. Neither operation has a deterministic boundary condition that a script can apply. The skill/workflow route rule (`workflow/01-WorkflowRouteDiscipline.md`) confirms: judgment-intensive classification belongs to agent dispatch. A deterministic grouper would produce low-confidence buckets or require maintaining an explicit label-to-component mapping that would rot.

### D4 — Hold budget ceiling 500ms

The CS performance plan seeded `GITBUG_CS_HOLD_P95_MAX_MS` at 2000ms as a conservative placeholder. Bug `2cb3dcc` asked: what is the measured baseline? The bench answer: p95=98ms. 5× that is 490ms; rounded to 500ms, this gives substantial headroom for host load variance without being so wide that a real regression (e.g. a new N² op inside the lock) passes undetected. The env-override `GITBUG_CS_HOLD_P95_MAX_MS=<N>` is documented in the script for machines where the ceiling is demonstrably wrong.

### D5 — Wait budget 200ms unchanged

The wait budget measures how long a caller blocks before acquiring the lock — the queue depth problem. `cmd_import` reduces queue depth from ~300 to ~30 for a full-store import, so absolute wait time drops proportionally. The 200ms ceiling remains correct as a single-user baseline: under normal interactive use, no single op should wait more than 200ms. During a full-store import campaign, each of the ~30 acquisitions may individually exceed 200ms if another process holds the lock, but the campaign is not the scenario the budget protects against.

### D6 — `plan-import.sh` as thin parsing loop

`plan-import.sh` reads `plans/*.md`, extracts slug/release/type via regex, extracts phase records via internal phase-parse helpers (`phase_numbers`, `phase_block`, `phase_node_slug` from `plan-import.sh`), writes a temp file, and calls the store-write delegate. This separation keeps file parsing (awk/grep, no lock needed) cleanly separate from store writes (lock-sensitive). Merging parse + write into `issue-create.sh` would make `issue-create.sh` responsible for understanding plan file format — mixing concerns. Eliminating `plan-import.sh` entirely would require every caller to re-implement the parse step.

### D7 — `issue-review.sh` one-mutation-per-call

`issue-review.sh` is invoked by agents making individual decisions: "this bug is now resolved — close it"; "add label priority:high". Each mutation is complete and independent. Batching multiple mutations per call would require building a small DSL for the agent to express compound operations, which adds surface area without solving a real problem. One-mutation-per-call also keeps the CS duration short (≤2 CLIs per call), consistent with the audit finding that wide multi-op commands are the primary source of contention.

---

## Architectural Notes

1. **Single-lock scope per plan.** All CRDT mutations for one plan (`bug new` + labels + phase comments) execute under a single `with_gitbug_lock` acquisition. No op may re-acquire the lock from within an already-held `with_gitbug_lock` body (no-nested-re-entry rule).

2. **Parse/write separation.** `plan-import.sh` owns plan-file parsing (slug/release/type extraction, phase-record parsing); `plan-bug.sh import` owns all store writes. This separation keeps lock-sensitive code free of file I/O and parse-only code free of the lock.

3. **Issue lifecycle layering.** `issue-create.sh` is the documented, agent-facing create boundary. It delegates to `file-bug.sh` (bugs) or `plan-bug.sh import` (plans) without exposing internal subcommand tokens. `issue-triage` and `issue-review` provide the enumerate/update/close layer above it. Agents must not call `file-bug.sh` or `plan-bug.sh` directly for creation.

---

---

## Phases at a Glance

| Phase | Status |
|---|---|
| phase-0 | [x] complete |
| phase-1 | [x] complete |
| phase-2 | [x] complete |
| phase-3 | [x] complete |
| phase-4 | [x] complete |
| phase-5 | [x] complete |
| phase-6 | [x] complete |
| phase-7 | [x] complete |

---

## Phase `phase-0` — [x]

> **Depends on:** _none (root)_

Confirm a clean working tree on `wt/slot3` and verify no uncommitted prior-session work is present before beginning implementation.

None (first phase).

1. Run `git status` — confirm working tree is clean. If not, commit or stash any leftover work with a message naming the prior plan label.
2. Confirm the branch is `wt/slot3` and is rebased onto `origin/master`.
3. Optionally run `bench-gitbug-cs.sh --iters 5 --multi 1` to capture a pre-change baseline metric for hold_ms/wait_ms. Record in a comment if numbers differ materially from the design doc (p50=88ms, p95=98ms).

- [x] Working tree clean after any prior-session commits
- [x] Branch is `wt/slot3`, up to date with `origin/master`
- [x] No annotated release tag created in this phase

---

---

## Phase `phase-1` — [x]

> **Depends on:** phase-0

Add a `cmd_import` subcommand to `plan-bug.sh` that executes the full `bug new + labels + phase-add` sequence for one plan under a single `with_gitbug_lock` acquisition, with bats coverage.

- **Consumes:** `with_gitbug_lock` (existing helper); phases-file format defined in Step 3 (newline-delimited `<node> <state> <deps>`); existing `plan-bug.sh` cmd_new / cmd_phase_add logic (internals, not interface)
- **Produces:** `plan-bug.sh import --slug <slug> --release <kind> --type <type> --phases-file <path> [--dry-run]`; test suite `plan-bug-cmd-import.bats`

Phase 0 checklist all `[x]`.

1. Add `cmd_import` dispatch case to `plan-bug.sh`. Parse flags: `--slug`, `--release`, `--type`, `--phases-file`, `--dry-run`.

2. Implement idempotency check **outside** the lock — if a bug with label `slug:<slug>` already exists, print its ID and exit 0 without acquiring the lock. Re-use the same pre-check pattern as `cmd_new`.

3. Inside `with_gitbug_lock`, run:
   - `git bug bug new --non-interactive --title "$slug"` → capture ID
   - `git bug bug label new "$id" "kind:plan" "slug:$slug" "release:$release" "type:$type"`
   - For each line in `--phases-file`: `git bug bug comment new "$id" "$phase_body"` + `git bug bug label new "$id" "phase/$node:$state"`

4. On `--dry-run`, echo each op to stdout without executing. This enables bats verification without a live store.

5. Write `plan-bug-cmd-import.bats` in `.claude/scripts/tests/`:
   - `dry-run output` — verify all expected ops are printed in order for a known phases-file fixture
   - `idempotent re-import` — second call with same slug exits 0 and does not acquire lock
   - `phase state round-trip` — import a fixture, enumerate via `plan-bug-enumerate.sh`, confirm phase labels match input
   - `lock-release` — after import, lock is free (re-use pattern from `plan-store-lock.bats`)

6. Register the new suite in `.claude/scripts/tests/run-tests.sh`.

- [x] `plan-bug.sh cmd_import` implemented; dry-run mode functional
- [x] Idempotency check runs outside lock; confirmed by bats
- [x] All CRDT ops execute under one `with_gitbug_lock` body
- [x] `plan-bug-cmd-import.bats`: dry-run, idempotent, round-trip, lock-release cases pass
- [x] New suite registered in `run-tests.sh`
- [x] `shellcheck` reports zero violations on changed scripts
- [x] `shfmt` run on changed scripts; reformatted files staged
- [x] `script-review` skill run; violations fixed
- [x] Build-gate categories 1–2 N/A — no Swift source or Package.swift changes in this plan

---

---

## Phase `phase-2` — [x]

> **Depends on:** phase-1

Introduce `issue-create.sh` as the canonical create path for both `kind:bug` and `kind:plan`, update `plan-import.sh` to delegate store writes through it, add per-plan progress output, and update `plan-import.bats` to mock the new delegate.

- **Consumes:** `plan-bug.sh import --slug ...` (Phase 1); `file-bug.sh` (existing); `plan-import.sh` (existing)
- **Produces:** `.claude/skills/issue-create/` (SKILL.md + `scripts/issue-create.sh`); updated `plan-import.sh`; updated `plan-import.bats`

Phase 1 checklist all `[x]`.

1. Create `.claude/skills/issue-create/scripts/issue-create.sh` with the two interfaces:

   ```bash
   # kind:bug delegates to file-bug.sh unchanged
   issue-create.sh --kind bug --title <title> [--label <k>]... [--priority <p>]

   # kind:plan calls plan-bug.sh import
   issue-create.sh --kind plan --slug <slug> --phases-file <path> \
                   --release <kind> --type <type>
   ```

2. Write `.claude/skills/issue-create/SKILL.md` documenting both forms with examples; declare the invariant "never call `file-bug.sh` or `plan-bug.sh` directly for creation — always go through `issue-create.sh`"; link to `issue-triage` and `issue-review` as the enumerate/update partners.

3. Update `plan-import.sh` import loop body:
   - Write phase records to `$TMPDIR/issue-create-phases-$$` (one per plan); register EXIT trap to `rm -f` the file.
   - Replace `plan-bug.sh cmd_new` + `plan-bug.sh cmd_phase_add × N` calls with a single `issue-create.sh --kind plan ...` call.
   - Add `echo "[plan-import] Imported $slug"` after each successful call.

4. Update `plan-import.bats`: replace mocks of `plan-bug.sh cmd_new`/`cmd_phase_add` with a mock of `issue-create.sh --kind plan`; verify progress output appears per plan; verify temp file cleanup.

- [x] `issue-create.sh` implemented; delegates correctly for both kinds
- [x] `issue-create/SKILL.md` written; invariant documented; links to triage and review skills
- [x] `markdown-review` skill run on `issue-create/SKILL.md`; violations fixed
- [x] `plan-import.sh` loop delegates to `issue-create.sh --kind plan`; progress echo present
- [x] Temp file written to `$TMPDIR`; EXIT trap removes it
- [x] `plan-import.bats` updated; all existing cases pass with new mock targets
- [x] `shellcheck` reports zero violations on changed scripts
- [x] `shfmt` run on changed scripts; reformatted files staged
- [x] `script-review` skill run; violations fixed
- [x] Build-gate categories 1–2 N/A — no Swift source or Package.swift changes in this plan

---

---

## Phase `phase-3` — [x]

> **Depends on:** phase-2

Tighten the hold_ms CS budget ceiling to 500ms based on measured data, close three design-question bugs whose answers are now implemented or documented, and re-confirm three bugs as accepted residuals.

- **Consumes:** `check-gitbug-cs-budget.sh` (existing)
- **Produces:** Updated default `GITBUG_CS_HOLD_P95_MAX_MS=500` in `check-gitbug-cs-budget.sh`; three bugs closed (`2cb3dcc`, `8dff2fd`, `c67c8ea`); `420568c`, `251d036`, and `aecd3af` re-confirmed as accepted residuals

Phase 2 checklist all `[x]`.

1. In `check-gitbug-cs-budget.sh`: update the default env value for `GITBUG_CS_HOLD_P95_MAX_MS` from `2000` to `500`. Add or update a comment citing the bench result: `# p95=98ms measured; 500ms = 5× headroom`.

2. Verify `GITBUG_CS_WAIT_P95_MAX_MS` default remains `200` — no change needed; add comment if absent: `# 200ms correct for single-user/low-contention baseline`.

3. Close three bugs via `git bug bug status close <id>` under `with_gitbug_lock`:
   - `2cb3dcc` — closed: hold p95=98ms measured; ceiling 500ms enacted (§3.4 of design doc)
   - `8dff2fd` — closed: on-demand + PR checklist policy documented; no code change needed
   - `c67c8ea` — closed: Phase 1+2 inventory complete and authoritative; no residuals

4. Add a re-confirm comment to `420568c`, `251d036`, and `aecd3af` via `git bug bug comment new <id>` under `with_gitbug_lock`:
   - `420568c`: "Accepted residual per `2026-08-03-git-bug-import-batching-and-issue-skill-foundation`; no upstream fix for git-bug 0.10.1 deadlock class."
   - `251d036`: "Accepted residual per `2026-08-03-git-bug-import-batching-and-issue-skill-foundation`; auto-prune of draft plan-bug pollution is a Non-Goal; operator recovery path documented."
   - `aecd3af`: "Accepted residual per `2026-08-03-git-bug-import-batching-and-issue-skill-foundation`; root cause of plan-review workflow stall remains undiagnosed; MAX=1 budget guard retained as workaround."

- [x] `GITBUG_CS_HOLD_P95_MAX_MS` default updated to 500 in `check-gitbug-cs-budget.sh`; comment cites bench result
- [x] `GITBUG_CS_WAIT_P95_MAX_MS` default confirmed 200; comment present
- [x] Bugs `2cb3dcc`, `8dff2fd`, `c67c8ea` closed via `git bug bug status close` in git-bug store
- [x] Bugs `420568c`, `251d036`, `aecd3af` re-confirmed as accepted residuals with comments
- [x] `shellcheck` reports zero violations on changed scripts
- [x] `shfmt` run on changed scripts; reformatted files staged
- [x] `script-review` skill run; violations fixed
- [x] Build-gate categories 1–2 N/A — no Swift source or Package.swift changes in this plan

---

---

## Phase `phase-4` — [x]

> **Depends on:** phase-3

Create the `issue-triage` skill that enumerates open bugs, dispatches parallel agent analysis for severity classification, and returns a structured priority report.

- **Consumes:** `plan-bug-enumerate.sh --kind bug` (existing); agent dispatch pattern (parallel-agents / workflow shape)
- **Produces:** `.claude/skills/issue-triage/` (SKILL.md); structured Markdown priority report format

Phase 3 checklist all `[x]`.

1. Create `.claude/skills/issue-triage/SKILL.md` with:
   - **When to use:** session start before plan selection; after a landing to identify follow-up work; when asked to prioritize outstanding bugs
   - **Precondition:** enumerate via `plan-bug-enumerate.sh --kind bug` (never bare `git bug ls`; excludes kind:plan items)
   - **Max-open-bugs advisory:** if enumerate returns > 50 open bugs, warn the user before dispatch; the agent sweep may consume substantial tokens
   - **Dispatch shape:**
     1. Run `plan-bug-enumerate.sh --kind bug` to get full open-bug list
     2. Dispatch parallel agent sweep: group by component labels (heuristic: label prefixes + title keywords); classify each bug P0–P3
     3. Synthesize structured report: one table per component group, columns: ID | title | priority | notes
   - **Output format:** Markdown suitable for a session summary or design-doc section
   - **P0–P3 severity signals:**
     - P0: blocking (no workaround); data-loss risk; CI/land path broken
     - P1: performance regression with measured numbers; hard workflow stall
     - P2: design-question bugs; deferred with known path; soft workflow degradation
     - P3: out-of-scope; accepted residual; cosmetic/doc only
   - **Links:** `issue-create` (create), `issue-review` (update/close)

2. No deterministic script for classification — agent dispatch is the implementation per D3.

- [x] `.claude/skills/issue-triage/SKILL.md` written; when-to-use, precondition, dispatch shape, output format, P0–P3 signals documented
- [x] Max-open-bugs advisory present
- [x] Links to `issue-create` and `issue-review` present
- [x] `markdown-review` skill run on SKILL.md; violations fixed

---

---

## Phase `phase-5` — [x]

> **Depends on:** phase-4

Create `issue-review.sh` and the `issue-review` skill for showing, annotating, and closing individual bugs.

- **Consumes:** `with_store_lock` / `with_gitbug_lock` (existing); `git bug bug` subcommands
- **Produces:** `.claude/skills/issue-review/` (SKILL.md + `scripts/issue-review.sh`)

Phase 4 checklist all `[x]`.

1. Create `.claude/skills/issue-review/scripts/issue-review.sh` with the five operations:

   ```bash
   issue-review.sh --id <id>                           # show full bug (single locked read)
   issue-review.sh --id <id> --label-add <label>...    # add labels (≤2 CLIs, short CS)
   issue-review.sh --id <id> --label-rm  <label>...    # remove labels
   issue-review.sh --id <id> --close                   # mark closed
   issue-review.sh --id <id> --comment <text>          # add a comment
   ```

   All mutations use `with_gitbug_lock`. The `--show` path uses a single locked read. No batching of multiple mutation flags in one call (D7).

2. Enforce: `--close` is mutually exclusive with `--label-add`, `--label-rm`, `--comment` — validate and exit 1 with a clear error if combined.

3. For `--label-rm`: use `git bug bug label rm` (verify the correct CLI subcommand on git-bug 0.10.1 before hardcoding).

4. Write `.claude/skills/issue-review/SKILL.md`:
   - When to use: when an agent needs to update, annotate, or close a specific bug
   - Each operation documented with example invocation
   - Verification note: after `--close`, read via `plan-bug-enumerate.sh` (refs path), not `git bug ls` (bleve may be stale)
   - Links to `issue-create` (create) and `issue-triage` (enumerate/prioritize)

- [x] `issue-review.sh` implemented; all five operations functional
- [x] `--close` mutual-exclusion check present
- [x] `git bug bug label rm` syntax verified against 0.10.1 before use
- [x] `issue-review/SKILL.md` written; all operations documented with examples; stale-bleve note present
- [x] `shellcheck` reports zero violations on changed scripts
- [x] `shfmt` run on changed scripts; reformatted files staged
- [x] `script-review` skill run; violations fixed
- [x] `markdown-review` skill run on SKILL.md; violations fixed
- [x] Build-gate categories 1–2 N/A — no Swift source or Package.swift changes in this plan

---

---

## Phase `phase-6` — [x]

> **Depends on:** phase-5

Update project metadata, run skill-creator for new skills, and record CHANGELOG entries for all phases.

Phase 5 checklist all `[x]`.

1. Update `.claude/PROJECT.md`:
   - Add `issue-create`, `issue-triage`, `issue-review` to the skill inventory section
   - Update the store-access inventory pointer (`references/gitbug-store-access-inventory.md`) to note `issue-create.sh` as the canonical agent-facing create path
   - Update any references to `plan-import.sh` internals that described the old cmd_new/cmd_phase_add pattern
   - Verify or update the CLAUDE.md working guidelines section for the new `issue-create.sh` API; add a pointer if absent, or note N/A if CLAUDE.md delegates to PROJECT.md

2. Run `/skill-creator` for each new skill: `issue-create`, `issue-triage`, `issue-review`. Resolve any quality violations reported. Update CLAUDE.md if skill-creator adds new entries.

3. Remove any stale skill references from CLAUDE.md — audit entries for `issue-create`, `issue-triage`, `issue-review` for accuracy; remove entries for any skills that no longer exist under `.claude/skills/`.

4. Run `/context-review`; resolve all Must-fix items before proceeding.
   - CLAUDE.md must remain a map (≤ 100 lines, no duplicated skill procedures).
   - All new skill `description:` fields must be WHEN-only, third person, ≤ 500 chars.

5. Add CHANGELOG entries for all phases completed in this plan (Phases 0–6). Perform a prior-plan missing-entry sweep: check that in-progress or recently landed plans have CHANGELOG entries for their completed phases; add any missing rows.

6. Verify `docs/specs/2026-08-03-git-bug-import-batching-and-issue-skill-foundation-design.md` is committed and reachable; no further edits to it.

- [x] `.claude/PROJECT.md` updated: new skills in inventory; store-access inventory pointer updated
- [x] CLAUDE.md working guidelines checked for `issue-create.sh` API pointer; updated or N/A noted
- [x] `skill-creator` invoked for `issue-create`, `issue-triage`, `issue-review`; quality violations resolved
- [x] CLAUDE.md updated if needed (after skill-creator)
- [x] Stale skill references removed from CLAUDE.md; `issue-create`, `issue-triage`, `issue-review` entries audited
- [x] `/context-review` run; all Must-fix items resolved
- [x] CHANGELOG entries added for all phases in this plan (Phases 0–6); prior-plan missing-entry sweep completed
- [x] Evolution table in CHANGELOG.md updated if applicable
- [x] `markdown-review` skill run on all new/changed `.md` files; violations fixed

---

---

## Phase `phase-7` — [x]

> **Depends on:** phase-6

Create the plan-final commit on `wt/slot3`. The annotated release tag is not created here — it is assigned at land.

Phase 6 checklist all `[x]`.

1. `git status` — confirm working tree is clean (or only intentional final files remain).
2. Stage any files not yet committed.
3. Commit with message naming the plan label (date-slug), not an invented version:

   ```text
   Plan 2026-08-03-git-bug-import-batching-and-issue-skill-foundation · Phase 7 — Commit & Tag

   Adds plan-bug.sh cmd_import (batch all CRDT ops per plan under one lock);
   issue-create.sh canonical create path for kind:bug and kind:plan;
   plan-import.sh delegates store writes, adds per-plan progress output;
   CS hold budget tightened to 500ms; issue-triage and issue-review skills added;
   five design-question bugs closed.
   Release kind: patch (concrete version assigned at land)
   ```

4. Do **not** run `git tag -a` on this branch. Land path / `plan-tag-on-merge.sh` stamps the version on the master merge commit.

- [x] Working tree clean after final commit
- [x] Commit message names plan label and release kind
- [x] No release annotated tag created on this branch
- [x] Header still has `> **Release:** patch` and `> **Landed:** _assigned at land_`

---
