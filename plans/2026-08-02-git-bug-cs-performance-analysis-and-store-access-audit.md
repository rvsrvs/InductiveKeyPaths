# Plan 2026-08-02 — git-bug CS performance analysis and store-access audit

> **Release:** patch
> **Landed:** 0.3.31
> **Type:** tooling

---

## Overview

Plan-tracking and land tooling share one git-bug store across every worktree. Agents
serialize access with `with_store_lock`, but critical sections have been too wide (whole
`cmd_*` under one flock), some call sites bypass the lock entirely (`log-bug` / `file-bug.sh`),
and lock lifetime historically leaked past function return (fd 9 never closed). This plan
finishes instrumentation, establishes hold/wait budgets and automated gates, **reviews every
`git bug` use** in project scripts, and refactors high-risk sites so the contract is always:

**prep outside lock → flock → one short CLI (or minimal locked body) → unlock → handle result
outside lock.**

Tooling/meta plan; no Swift API change.

### Delivered vs. deferred

| | Before this plan | After this plan |
|---|---|---|
| CS lifetime | Flock could leak after `with_store_lock` return | Flock released before return (instrumented) |
| Visibility | Ad-hoc hangs | `wait_ms` / `hold_ms` trace + bench p50/p95 |
| Budgets | None | Documented + gated hold/wait ceilings via `check-gitbug-cs-budget.sh` |
| Inventory | Informal | Canonical audit at `.claude/scripts/references/gitbug-store-access-inventory.md` |
| Wide CS / bypasses | Known offenders | Split or lock-wrapped; bats prevent regression |
| Swift product surface | unchanged | unchanged |

### Unchanged behaviors

- Plan DAG grammar (labels, phase nodes, `kind:plan` / `kind:bug`) and projections remain
  semantically the same; only lock granularity / process boundaries change.
- Land path still never pushes `master`; bot identity / `with-bot-identity` patterns stay.
- Chunked multi-plan import (one plan per fresh process + timeout) remains the campaign shape.
- No `Package.swift` dependency changes. No Swift source changes.
- **`plans/INDEX.md` is never staged on feature branches** (master-only post-merge index-fill).
  This plan does not edit `plans/INDEX.md`.

### Architectural Notes

Architecture is recorded in **Decision Log D1–D8** (no separate long-form architecture section):

- **D1–D2:** short CS + dual metrics (`wait_ms` / `hold_ms`)
- **D3–D6:** inventory-first; canonical inventory path
- **D7–D8:** budget checker product; parallel stress as `bench-gitbug-cs.sh --parallel`
- **D5:** rare `atomic-multi` write exceptions

---

## Non-Goals

- Upgrading or replacing git-bug (stay on 0.10.1; work around, do not upgrade).
- Running TUI/webui in agent workflows (out of scope; operators should not hold long UI locks
  during automation).
- Rewriting the plan CRDT model or INDEX hybrid ledger semantics.
- Guaranteeing sub-millisecond store ops (budget is “short CS”, not micro-optimization of bleve).
- Live multi-day field sampling as a hard CI gate (field trace is recommended ops; CI uses
  synthetic benches).
- Wiring budget check into every `git-commit` by default (recommended: on-demand + PR checklist;
  shared commit-gate policy is a design bug / later decision — see Open Questions).

---

## Risks & Mitigations

| Risk | Likelihood | Mitigation |
|---|---|---|
| Splitting outer `with_store_lock cmd_*` races multi-step RMW | Med | Keep multi-write units that must be atomic under one CS, but only the git-bug ops—not formatting; inventory marks `atomic-multi` (D5) |
| Bench thresholds too tight on CI hosts | Med | Env-overridable budgets; warm store; skip when git-bug absent |
| Full inventory misses skill-local scripts or hooks | Low | Phase 1 scan: `.claude/**/*.sh` **and** `.claude/hooks/**` (any extension); complete-file checklist |
| Concurrent stress flaky under shared developer machines | Med | Timeouts + classify wait vs hang; optional sequential flag |
| Uncommitted CS work conflicts with other slots | Low | Phase 0 lands foundation on this branch first |

---

## Global Constraints

- Brew bash-5 only for scripts (`#!/opt/homebrew/bin/bash`); scripting-language policy.
- Every git-bug store access routes through `with_store_lock` (reads and writes); writes may
  nest `with_gitbug_lock` for retry.
- No nested re-entry: a body already under outer lock must not call `with_store_lock` again.
- Lock lives under common git dir (`plan-bug-store.lock`); all worktrees share one store.
- Prefer one short `git bug …` per CS; multi-plan campaigns = fresh process + timeout per unit.
- Agents must not raw-`git bug` plan store ops outside approved scripts.
- Zero warnings; no unapproved Package.swift deps.
- **No Swift / no Package.swift changes in this plan.** Phase gates for code-writing phases:
  - **N/A** Swift cats 1–5: `XcodeRefreshCodeIssuesInFile`, `BuildProject` / `swift build`,
    `swiftformat`, `swiftlint`, `code-review` (Swift-scoped).
  - **Operative stand-ins:** `shellcheck`, `shfmt -d -i 4 -ci`, `script-review`, relevant `bats`.
  - New suites under `.claude/scripts/tests/*.bats` **must** be listed in
    `.claude/scripts/tests/run-tests.sh` (explicit aggregator list — not auto-discovery).
  - **Docs phases:** `markdown-review` and `/context-review` when CLAUDE/AGENTS/**or skill
    map** surfaces change; otherwise markdown gate only.

---

## Phases at a Glance

| # | Title | Delivers |
|---|---|---|
| 0 | Housekeeping — land CS foundation | Lock-release + CS trace in `gitbug-store-lock.sh`; `bench-gitbug-cs.sh`; `plan-store-lock.bats` |
| 1 | Full store-access inventory | `.claude/scripts/references/gitbug-store-access-inventory.md` |
| 2 | Budgets and automated gates | `check-gitbug-cs-budget.sh` + bats + env knobs |
| 3 | Fix bypasses and split high-risk CS | Locked `file-bug`; narrow widest `cmd_*` / multi-op holds |
| 4 | Concurrency stress harness | `bench-gitbug-cs.sh --parallel` + hang classification (after Phase 2; join with Phase 3 at Phase 5) |
| 5 | Exports, Docs, CHANGELOG | After **Phase 3 ∧ Phase 4**; PROJECT/grammar; CHANGELOG |
| 6 | Commit & Tag | After Phase 5; land spine; merge-ready bot PR; patch at land |

---

## Decision Log

| ID | Decision | Context | Options considered | Outcome |
|---|---|---|---|---|
| D1 | CS = flock → **one short command** → release | Leaked flock + multi-worktree agents | Whole-script lock / trust git-bug pid only / short outer CS | **Short outer CS** + release on return |
| D2 | Measure `wait_ms` and `hold_ms` separately | “Slow git-bug” vs “waiting on someone” | Wall-clock whole script only | Dual metrics + optional JSONL |
| D3 | Full inventory before mass refactor | Many scripts; some already good | Refactor all blindly / measure only | Inventory then priority splits |
| D4 | Budgets env-overridable, gated in bats | CI variance | Hard-coded only / advisory only | Soft defaults + hard fail overridable |
| D5 | Atomic multi-write cmds stay one CS | phase-status RMW needs integrity | Always one CLI only | Document exceptions; still no unlocked format |
| D6 | Canonical inventory path | Ambiguous dual path blocked review | `docs/specs/` vs scripts `references/` | **`.claude/scripts/references/gitbug-store-access-inventory.md`** |
| D7 | Budget checker is a dedicated script | Dual “bench --check OR new script” blocked review | Extend bench only / new script | **`check-gitbug-cs-budget.sh`** (may shell out to bench) |
| D8 | Parallel stress is a flag on the bench | Dual parallel deliverable name blocked review | New `bench-gitbug-cs-parallel.sh` | **`bench-gitbug-cs.sh --parallel`** |

### D1 — Short critical section + release

`with_store_lock` must close fd 9 before return so the exclusive flock cannot outlive the
command. Callers prep argv and post-process results outside the lock.

### D2 — Dual metrics

`wait_ms` diagnoses contention; `hold_ms` diagnoses wide bodies or slow CLI. Both must be
traced and budgeted.

### D3 — Inventory-first

Phase 1 produces a durable audit table at the **canonical path** (D6) listing every site:
file, op, lock pattern, risk, action.

### D4 — Budget gates

Default seed budgets (tune after baseline in Phase 0/2; design bug tracks final numbers):
single-op hold p95 ≤ 2000 ms; idle wait p95 ≤ 200 ms; override via env for slow hosts.

### D5 — Atomic exceptions

Commands that must RMW labels/comments under one logical mutation may run multiple `git bug`
CLIs under **one** outer lock, but must not include markdown rendering, network, or nested
scripts. Inventory marks these `atomic-multi` after Phase 1/3 judgment.

### D6 — Canonical inventory path

Single path used in Phase 1 Produces, Steps, D3, Phase 3 Consumes, and Phase 5 docs:

`.claude/scripts/references/gitbug-store-access-inventory.md`

Create the `references/` directory if missing.

### D7 — Budget checker product

Primary produce: `.claude/scripts/check-gitbug-cs-budget.sh` with `# when:` / `# usage:` /
`# approved:` header; may invoke or parse `bench-gitbug-cs.sh` output/JSONL.

### D8 — Parallel stress product

Primary produce: extend `.claude/scripts/bench-gitbug-cs.sh` with `--parallel` (and related
flags). No separate parallel-only script name.

---

## Seed inventory (from session scan — Phase 1 verifies and completes)

| Script | Role | Lock pattern (current) | Risk |
|---|---|---|---|
| `lib/gitbug-store-lock.sh` | flock + CS | definition | Foundation |
| `plan-bug.sh` | mutations | `with_store_lock cmd_*` + inner `with_gitbug_lock` | **Wide** outer cmds |
| `plan-project.sh` | projections | `plan`/`ready` outer lock; `index` unlocked + enumerate | **Wide** `cmd_plan`/`cmd_ready` |
| `plan-bug-enumerate.sh` | list | per-bug `with_store_lock` show | Good shape |
| `plan-resolve.sh` | resolve | one locked read | Good |
| `plan-import.sh` | import | per-op locks; multi-plan process policy elsewhere | Campaign process discipline |
| `plan-cutover.sh` / `plan-migrate.sh` | migrate | per-slug locked reads; chunked import | Good if chunked holds |
| `plan-bug-verify.sh` / `plan-bug-backfill-close.sh` | health | per-id locks | Good |
| `plan-stop-triage.sh` | file bugs | `with_store_lock _do_file` multi-step | Review atomic-multi |
| `plan-tag-on-merge.sh` | land tag path | via other scripts | Follow-up in inventory |
| `plan-final-tag.sh` | stamp landed | locked show/label | Good |
| `plan-index.sh` | INDEX | locked count / project | Review bulk reads |
| `.claude/skills/log-bug/scripts/file-bug.sh` | file kind:bug | **bare** `git bug` | **Bypass — must fix** |
| `bench-gitbug-cs.sh` | measure | intentional | Keep |

---

## Phase 0 — Housekeeping: land CS foundation

### Goal

Commit the in-tree CS foundation (lock release, trace, bench, bats) so later phases measure a
known baseline.

### Interfaces

- **Consumes:** uncommitted (or partial) CS foundation on the branch
- **Produces:**
  - `.claude/scripts/lib/gitbug-store-lock.sh` — fd-9 release before return; optional
    `GITBUG_CS_TRACE` / `GITBUG_CS_TRACE_FILE` (`wait_ms`, `hold_ms`)
  - `.claude/scripts/bench-gitbug-cs.sh` — single-op / multi-same / multi-fresh probes
  - `.claude/scripts/tests/plan-store-lock.bats` — release + trace coverage
  - `.claude/scripts/INDEX.md` — regenerated via `build-executable-index.sh` (never
    hand-edited; **not** `plans/INDEX.md`) so the bench `when:` row is discoverable

### Prerequisites

None (branch may already contain partial work).

### Steps

1. Ensure `with_store_lock` releases fd 9, emits optional CS trace, and bats cover release +
   trace.
2. Ensure `bench-gitbug-cs.sh` runs single-op / multi-same / multi-fresh probes.
3. Regenerate executable discovery index (not hand-edited; never `plans/INDEX.md`):

   ```bash
   /opt/homebrew/bin/bash .claude/scripts/build-executable-index.sh
   ```

4. Run stand-ins: `shellcheck`, `shfmt -d -i 4 -ci`, `plan-store-lock.bats`, short bench
   (`--iters 5`).
5. Commit: `Plan 2026-08-02-git-bug-cs-performance… · Phase 0 — Housekeeping`.

### Checklist

- [x] Lock release + CS trace + `bench-gitbug-cs.sh` committed
- [x] `plan-store-lock.bats` green (release + trace); suite listed in `run-tests.sh` if newly
  added this phase
- [x] `.claude/scripts/INDEX.md` regenerated via `build-executable-index.sh` (Step 3)
- [x] Working tree clean for these files
- [x] Verified by —
  `/opt/homebrew/bin/bash .claude/scripts/bench-gitbug-cs.sh --iters 5 --multi 3`
- [x] `shellcheck` clean on changed scripts
- [x] `shfmt -d -i 4 -ci` clean on changed scripts
- [x] `script-review` on new/changed scripts
- [x] Swift cats 1–5 N/A (tooling-only): XcodeRefresh / BuildProject / swiftformat / swiftlint /
  code-review

---

## Phase 1 — Full store-access inventory

### Goal

Produce a complete, reviewable inventory of every `git bug` / store-lock use under `.claude/`.

### Interfaces

- **Consumes:** all store-touching scripts under `.claude/` (shared scripts, skill-local
  scripts, and hooks if any)
- **Produces:** `.claude/scripts/references/gitbug-store-access-inventory.md` (D6) with
  classification columns

### Prerequisites

Phase 0 checklist all `[x]`.

### Steps

1. Create `.claude/scripts/references/` if missing. Generate inventory via deterministic scan:

   ```bash
   # Scripts (primary)
   rg -n 'git bug |with_store_lock|with_gitbug_lock' .claude --glob '*.sh'
   # Hooks (any extension; scan even when empty)
   rg -n 'git bug |with_store_lock|with_gitbug_lock' .claude/hooks || true
   ```

2. For each call site record: file, function, op (`show`/`new`/`label`/`comment`/`status`/…),
   lock pattern (`outer-cmd` / `per-op` / `bypass` / `helper-under-outer`), CLI count estimate,
   risk (`ok` / `wide` / `bypass` / `atomic-multi`), proposed action.
3. Explicitly include skill-local scripts (`log-bug`, `plan-archive`, `gh-pr-merge`, …).
4. Flag any `git bug` outside `with_store_lock` as **Must fix** for Phase 3.
5. Commit the inventory **only** at
   `.claude/scripts/references/gitbug-store-access-inventory.md`. Embed the scan recipe in that
   file so Phase 3/5 can re-run it.

### Checklist

- [x] Inventory committed at `.claude/scripts/references/gitbug-store-access-inventory.md`
- [x] Every seed-table script present; skill-local + hooks scan documented
- [x] Zero unknown bare `git bug` left unclassified
- [x] Bypass list ready for Phase 3 Must-fix
- [x] Verified by — re-run the fenced scan recipe; diff against inventory coverage
- [x] `markdown-review` (or markdown gate) clean on the inventory file
- [x] Swift cats 1–5 N/A (docs-only phase)
- [x] `context-review` N/A unless CLAUDE/AGENTS touched this phase

---

## Phase 2 — Budgets and automated gates

### Goal

Turn CS metrics into enforceable budgets for hold and wait.

### Interfaces

- **Consumes:** CS trace fields from `gitbug-store-lock.sh`; `bench-gitbug-cs.sh`
  (Phase 0 artifacts only — inventory is unused until Phase 3)
- **Produces:**
  - `.claude/scripts/check-gitbug-cs-budget.sh` (D7) — parse bench/JSONL; exit non-zero on breach
  - `.claude/scripts/tests/check-gitbug-cs-budget.bats` — budget fail/pass
  - `.claude/scripts/tests/run-tests.sh` — registers the new bats suite
  - `.claude/scripts/INDEX.md` — regenerated via `build-executable-index.sh` after the new
    checker lands
  - env knobs: `GITBUG_CS_HOLD_P95_MAX_MS`, `GITBUG_CS_WAIT_P95_MAX_MS`

### Prerequisites

Phase 0 checklist all `[x]` (serialization with Phase 1 is allowed but not required; Phase 1
inventory is consumed starting Phase 3).

### Steps

1. Establish baseline on a warm store: run bench with high iters; record p50/p95 hold/wait.
2. Encode seed defaults (adjust from baseline; final numbers may track design bug `2cb3dcc`):

   ```bash
   # Script-side defaults (do not clobber inherited env):
   : "${GITBUG_CS_HOLD_P95_MAX_MS:=2000}"
   : "${GITBUG_CS_WAIT_P95_MAX_MS:=200}"   # idle / low contention
   ```

3. Implement `check-gitbug-cs-budget.sh` with three-field header; may shell out to
   `bench-gitbug-cs.sh` or consume a JSONL path.
4. Add `.claude/scripts/tests/check-gitbug-cs-budget.bats`: fixture lock + short cmds for hold
   band; budget fail path; release regression remains hard-fail in `plan-store-lock.bats`.
5. Document on-demand + PR checklist usage (not mandatory every git-commit — Open Question 1 /
   design bug `8dff2fd`).
6. Register `.claude/scripts/tests/check-gitbug-cs-budget.bats` in
   `.claude/scripts/tests/run-tests.sh` (explicit aggregator list).
7. Regenerate `.claude/scripts/INDEX.md` via
   `/opt/homebrew/bin/bash .claude/scripts/build-executable-index.sh` (not hand-edited;
   never `plans/INDEX.md`).

### Checklist

- [x] `check-gitbug-cs-budget.sh` exists, indexed (`# when:` / `# usage:` / `# approved:`)
- [x] Defaults documented; env overrides work
- [x] `.claude/scripts/tests/check-gitbug-cs-budget.bats` covers budget fail/pass
- [x] `check-gitbug-cs-budget.bats` wired into `.claude/scripts/tests/run-tests.sh`
- [x] `.claude/scripts/INDEX.md` regenerated via `build-executable-index.sh`
- [x] Verified by — `bench-gitbug-cs.sh` + `check-gitbug-cs-budget.sh` on host with git-bug
- [x] `shellcheck` clean on changed scripts
- [x] `shfmt -d -i 4 -ci` clean on changed scripts
- [x] `script-review` on new/changed scripts
- [x] Swift cats 1–5 N/A (tooling-only)

---

## Phase 3 — Fix bypasses and split high-risk critical sections

### Goal

Eliminate lock bypasses and narrow the widest CS sites from the inventory.

### Interfaces

- **Consumes:**
  - risk rows in `.claude/scripts/references/gitbug-store-access-inventory.md`
  - `.claude/scripts/check-gitbug-cs-budget.sh` (verification after splits)
  - `.claude/scripts/lib/gitbug-store-lock.sh` (`with_store_lock` / `with_gitbug_lock`)
- **Produces:**
  - `.claude/skills/log-bug/scripts/file-bug.sh` — locked create/label (bypass fix)
  - `.claude/scripts/plan-project.sh` — narrowed `cmd_plan` / `cmd_ready` CS
  - `.claude/scripts/plan-bug.sh` — narrowed outer `cmd_*` CS
  - `.claude/scripts/plan-stop-triage.sh` — `_do_file` split or documented `atomic-multi`
  - other inventory residual patches as marked in the inventory
  - `.claude/scripts/tests/gitbug-store-access-regression.bats` — bypass + selected wide-cmd
    regressions
  - `.claude/scripts/tests/run-tests.sh` — registers the regression suite
  - `.claude/scripts/references/gitbug-store-access-inventory.md` rows updated to
    `action=done` / `atomic-multi`

### Prerequisites

Phase 1 checklist all `[x]` **and** Phase 2 checklist all `[x]` (inventory + budget gate both
required before splits; Phase 2 may run in parallel with Phase 1 after Phase 0, but Phase 3
cannot start until both are done).

### Steps

1. **Must fix bypasses** (at least):

   - `.claude/skills/log-bug/scripts/file-bug.sh` — wrap create/label sequence with
     `with_store_lock` / `with_gitbug_lock` as appropriate (short ops).

2. For each **wide** site (priority order from inventory hold traces + static analysis):

   - `plan-project.sh` `cmd_plan` / `cmd_ready` — snapshot under minimal locks; format unlocked.
   - `plan-bug.sh` outer `cmd_*` — shrink to locked mutation only; prep/post outside.
   - `plan-stop-triage.sh` `_do_file` — confirm atomic-multi necessity; otherwise split.

3. Preserve atomic multi-write only where inventory marks `atomic-multi` (D5); do not
   pre-commit every split before traces (design bug `c67c8ea` tracks residual judgment).
4. Add `.claude/scripts/tests/gitbug-store-access-regression.bats` for bypass and selected
   wide-cmd fixes; wire it into `.claude/scripts/tests/run-tests.sh`; re-run that suite plus
   existing store bats (`plan-bug`, `plan-project`, `plan-concurrency`, `plan-store-lock`).
5. Update `.claude/scripts/references/gitbug-store-access-inventory.md`: set `action=done` or
   `atomic-multi` on every Phase 3 risk row (explicit inventory edit step).
6. Re-run `check-gitbug-cs-budget.sh`; no new hold outliers on fixed paths.
7. Run markdown gate / `markdown-review` on the updated inventory file.

### Checklist

- [x] Zero intentional bypasses remain in inventory
- [x] Priority wide sites split or justified as `atomic-multi` in inventory
- [x] `gitbug-store-access-regression.bats` ships, is wired into `run-tests.sh`, and passes
- [x] Existing plan-tracking bats green
- [x] Inventory file updated (`action=done` / `atomic-multi`) and markdown-reviewed
- [x] `check-gitbug-cs-budget.sh` re-run on warm store; no new hold outliers on fixed paths
- [x] Verified by — inventory “action=done” for all Must-fix rows
- [x] `shellcheck` clean on changed scripts
- [x] `shfmt -d -i 4 -ci` clean on changed scripts
- [x] `script-review` on touched scripts
- [x] Swift cats 1–5 N/A (tooling-only)

---

## Phase 4 — Concurrency stress harness

### Goal

Prove under parallel load that CS stays short and failures are waits/timeouts, not hangs.

### Interfaces

- **Consumes:**
  - `.claude/scripts/check-gitbug-cs-budget.sh`
  - `.claude/scripts/bench-gitbug-cs.sh`
  - `.claude/scripts/lib/gitbug-store-lock.sh` (hermetic flock fixture)
- **Produces:**
  - `bench-gitbug-cs.sh --parallel` (D8) — N workers × K single-op locked shows (or resolve),
    JSONL aggregation, hang/timeout/lock-error counts
  - `.claude/scripts/tests/bench-gitbug-cs.bats` — hermetic parallel flock serialization
    (optional live git-bug case if available)
  - `.claude/scripts/tests/run-tests.sh` — registers `bench-gitbug-cs.bats`

### Prerequisites

Phase 2 checklist all `[x]` (parallel harness validates lock/budget machinery; does **not**
require Phase 3 site splits — post-fix re-run of `--parallel` is optional verification in
Phase 3 if desired).

### Steps

1. Add `--parallel` (and supporting flags: workers, ops, timeout) to
   `.claude/scripts/bench-gitbug-cs.sh`.
2. Report: max/p95 wait, max/p95 hold, timeout count, lock-error count, hang count.
3. Pass criteria: hang=0; hold p95 within single-op budget; wait may scale with N.
4. Run `.claude/scripts/check-gitbug-cs-budget.sh` against the parallel/single-op trace (or
   JSONL) so Consumes matches verification; hold p95 must satisfy budget env knobs.
5. Add `.claude/scripts/tests/bench-gitbug-cs.bats`: hermetic flock fixture with parallel
   `with_store_lock sleep` to assert serialization without requiring full git-bug (optional
   second case with git-bug if available). Wire into `run-tests.sh`.
6. Leave PROJECT roster / inventory narrative updates for Phase 5 (no dual ownership of
   docs surfaces). Operator recipe for `--parallel` lives in `bench-gitbug-cs.sh` usage
   header / help text only this phase.

### Checklist

- [x] `bench-gitbug-cs.sh --parallel` exists and is documented in script usage/header
- [x] Hang count must be zero under timeout for green result
- [x] `check-gitbug-cs-budget.sh` run against parallel/single-op trace (hold p95 within budget)
- [x] `bench-gitbug-cs.bats` ships, is wired into `run-tests.sh`, and passes
- [x] Verified by — parallel bench with N≥4 on developer machine
- [x] `shellcheck` clean on changed scripts
- [x] `shfmt -d -i 4 -ci` clean on changed scripts
- [x] `script-review` on changed scripts
- [x] Swift cats 1–5 N/A (tooling-only)

---

## Phase 5 — Exports, Docs, CHANGELOG

### Goal

Document the CS contract, inventory location, and budgets for future agents. No Swift public
API, DocC, or Vision surface work.

### Interfaces

- **Consumes:**
  - `.claude/scripts/lib/gitbug-store-lock.sh` (CS contract)
  - `.claude/scripts/bench-gitbug-cs.sh` / `--parallel`
  - `.claude/scripts/check-gitbug-cs-budget.sh`
  - `.claude/scripts/references/gitbug-store-access-inventory.md`
- **Produces:**
  - Updated `.claude/PROJECT.md` roster rows for the three scripts + inventory pointer
  - Updated store-lock prose in `.claude/PROJECT.md` and (if present)
    `.claude/skills/plan-archive/references/gitbug-plan-grammar.md` —
    release-before-return; short CS; dual metrics
  - CHANGELOG entries for this plan’s phases **and** an Evolution-series **overall progress
    table** row in CHANGELOG.md (tooling plans still get a progress row; do **not** confuse
    with Evolution.md migration-law edits)
  - Map-level pointer only if CLAUDE/AGENTS lack a link (no procedure dump)
  - Inventory file: one-line pointer to `bench-gitbug-cs.sh --parallel` and
    `check-gitbug-cs-budget.sh` (operator entry points)

### Prerequisites

Phase 3 checklist all `[x]` **and** Phase 4 checklist all `[x]` (docs export after both
store-access fixes and parallel harness exist; Phase 1 is already required by Phase 3).

### Steps

1. Update `.claude/PROJECT.md` roster for `gitbug-store-lock.sh`, `bench-gitbug-cs.sh`,
   `check-gitbug-cs-budget.sh`, and link
   `.claude/scripts/references/gitbug-store-access-inventory.md`.
2. Update plan-tracking store-lock section in `.claude/PROJECT.md` and, when the file has a
   store-lock subsection,
   `.claude/skills/plan-archive/references/gitbug-plan-grammar.md` with:
   release-before-return; short CS; dual metrics.
3. Note in CLAUDE/AGENTS only if a map-level pointer is missing (keep map short—link to
   inventory/PROJECT, do not paste procedures).
4. Add one-line operator entry points to
   `.claude/scripts/references/gitbug-store-access-inventory.md` for
   `bench-gitbug-cs.sh --parallel` and `check-gitbug-cs-budget.sh`.
5. CHANGELOG entries for all phases. **Update** the CHANGELOG Evolution-series **overall
   progress table** with a row for this plan (tooling is still recorded there).
   **N/A:** Evolution.md **migration-law** changes (no new hard errors / renames).
6. **N/A:** public Swift DocC, Vision.md API renames, `skill-creator` new skills (unless a
   skill body only gains a one-line pointer).
7. Run `/context-review` if CLAUDE.md, AGENTS.md, **or any skill map / skill body pointer**
   changed; always run markdown gate / `markdown-review` on touched markdown.

### Checklist

- [x] PROJECT.md updated with script roster + inventory path link
- [x] PROJECT.md store-lock prose updated (release-before-return; short CS; dual metrics)
- [x] `gitbug-plan-grammar.md` store-lock prose updated when that section exists (else N/A)
- [x] Inventory path
  `.claude/scripts/references/gitbug-store-access-inventory.md` linked from PROJECT only
  (not via `build-executable-index.sh` — that indexes scripts/workflows, not reference
  markdown)
- [x] Inventory operator entry-point lines for bench `--parallel` + budget checker present
- [x] CHANGELOG updated for all phases
- [x] CHANGELOG Evolution-series **overall progress table** row added/updated for this plan
- [x] Evolution.md migration-law edits **N/A**
- [x] Public API DocC / Vision.md API updates **N/A**
- [x] CLAUDE.md overview table key-reference-docs row **N/A** (no Vision/product API change)
- [x] Stale skill/procedure references scanned in CLAUDE/AGENTS (**N/A** if maps untouched)
- [x] New skills via skill-creator **N/A** (unless optional one-line pointer only)
- [x] No procedure dump into CLAUDE.md
- [x] `/context-review` run if CLAUDE/AGENTS/**or skill map/pointer** touched; Must-fix
  resolved (else N/A)
- [x] `markdown-review` (or markdown gate) clean on all touched markdown
- [x] Swift cats 1–5 N/A (docs-only / tooling-docs phase)

---

## Phase 6 — Commit & Tag

### Goal

Finish remaining phase commits if any, open a merge-ready plan-final PR under the non-admin
bot, and stop at maintainer merge. Semver is computed at land (release kind **patch**).

### Interfaces

- **Consumes:** completed phases 0–5; `plan-land-prep.sh` / `gh-pr-create` / land path
- **Produces:** merge-ready PR on the feature branch; after maintainer merge, bot tag path only
  (no `master` push by Claude)

### Prerequisites

Phase 5 checklist all `[x]` (which already requires Phases 3 and 4; thus inventory, budget
gate, store-access fixes, and parallel harness are all complete before land).

### Steps

1. Final green: full
   `/opt/homebrew/bin/bash .claude/scripts/tests/run-tests.sh` (includes
   `plan-store-lock.bats`, `check-gitbug-cs-budget.bats`, `bench-gitbug-cs.bats`,
   `gitbug-store-access-regression.bats` once wired) plus
   `check-gitbug-cs-budget.sh` on a warm store.
2. Working tree clean; any stragglers committed with phase message discipline.
3. Run **`plan-land-prep.sh`** for this plan (prospective version, `Landed:` stamp,
   implementation history, squash-ready branch) per PROJECT master-safe land spine.
4. Open PR via **`gh-pr-create`** under bot identity (`with-bot-identity` /
   `ensure-bot-gh` as skill requires). **Never** push `master`. Title form:
   `Plan <label> · Phase 6 — land <PROSPECTIVE_VERSION>` when plan-final.
5. **STOP** at merge-ready PR. Maintainer merges.
6. After maintainer says merged: bot runs post-merge tag path only
   (`plan-tag-on-merge` / `tag-after-merge` as current skill requires) — annotated tag on merge
   commit; no direct `master` push.

### Checklist

- [ ] Final green: `run-tests.sh` + `check-gitbug-cs-budget.sh` on warm store
- [ ] Working tree clean before land-prep
- [ ] **`plans/INDEX.md` not staged** on this feature branch (master-only index-fill)
- [ ] `plan-land-prep.sh` run; prospective version recorded
- [ ] PR opened as **bot-owned** (`rvsrvs-reduced`); base `master`
- [ ] Claude does not merge and does not push `master`
- [ ] Release kind patch in plan header; `Landed:` filled at land only
- [ ] Post-merge: tag-only bot step when told merged
- [ ] Swift cats 1–5 N/A

---

## Open Questions

1. Should budget check run in every `git-commit` for store-script diffs, or only on demand /
   tooling PRs? (Recommended default: on-demand + PR checklist; tracked as design bug
   `8dff2fd`.)
2. Exact default hold/wait p95 after Phase 0/2 baseline on this hardware and CI hosts (seed
   2000 ms / 200 ms until measured; design bug `2cb3dcc`).
3. Final set of `cmd_*` that remain `atomic-multi` after inventory + traces (design bug
   `c67c8ea`).

---

## Implementation note (pre-plan work)

Session work already started D1/D2 foundation:

- `with_store_lock` release + `GITBUG_CS_TRACE` / `GITBUG_CS_TRACE_FILE`
- `bench-gitbug-cs.sh`
- bats for release + trace

Phase 0 absorbs and commits that foundation if not already on the branch tip.

---

## Implementation History

- `6ec54fed` Plan 2026-08-02-git-bug-cs-performance-analysis-and-store-access-audit · Phase 0 — Housekeeping
- `4102d04d` Plan 2026-08-02-git-bug-cs-performance-analysis-and-store-access-audit · Phase 1 — Inventory
- `87fde01c` Plan 2026-08-02-git-bug-cs-performance-analysis-and-store-access-audit · Phase 2 — Budgets
- `4c037be0` Plan 2026-08-02-git-bug-cs-performance-analysis-and-store-access-audit · Phase 3 — CS splits
- `e74fa93d` Plan 2026-08-02-git-bug-cs-performance-analysis-and-store-access-audit · Phase 4 — Parallel stress
- `6ba1cc0c` Plan 2026-08-02-git-bug-cs-performance-analysis-and-store-access-audit · Phase 5 — Docs
- `d4ab4466` Plan 2026-08-02-git-bug-cs-performance-analysis-and-store-access-audit · Phase 6 — final green
