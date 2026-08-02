# Hard-gate new plans into git-bug store

> **Release:** patch
> **Landed:** _assigned at land_

---

**Label / filename:** `2026-08-02-hard-gate-new-plans-into-git-bug-store`  
**Source design bug:** `40e04f5` (`design`, `kind:bug`, `priority:high`, `type:tooling`) —
_P0 (title/prose severity only — reserved git-bug priority labels are `high|med|low`): New plans not
hard-gated into git-bug store (SOURCE=file until land/migrate)_

## Overview

This is a tooling/meta plan: it hardens plan lifecycle skills and scripts only — no Swift
library sources, no `Package.swift`. It closes the P0 gap that leaves newly created plans on
the reversible `SOURCE=file` path until (sometimes skipped) plan-review import or a
timeout-prone land-time full migrate.

**Problem.** After store-health plan **0.3.19** (D2), import attaches at **plan-review Ready**,
and `plan-create` only parenthetically mentions “any plan-bug create” under Step 5 commit
guidance (Step 5 itself is INDEX master-only; there is no create-time hard-import step). Agents
under Grok/manual flows skip review import; concurrent worktrees cannot share
`phase/<slug>:<state>` via bug refs; land falls back to full `plan-cutover.sh migrate` (slow,
git-bug 0.10.1 timeout-prone). Operators mis-read a single missing plan as a need for store
“reignition.”

**Invariant this plan establishes.** Every **new date-slug plan** ends create (and stays through
Ready / implement / land) resolving:

```text
SOURCE=gitbug
PLAN_BUG_ID=<non-empty>
```

with phase nodes present so `phase-ledger` flips work from the first phase. Full-store migrate
is emergency repair only, not the happy-path land step.

**Tooling only.** Closes bug `40e04f5` only. Dual-runtime, wiki-ingest, and kind-taxonomy open
bugs stay out of scope.

### Delivered vs. deferred

| | Before this plan (0.3.24 era) | This plan end state |
|---|---|---|
| New plan after `plan-create` | Often `SOURCE=file` (optional plan-bug prose) | **Hard-import + assert** → `SOURCE=gitbug` + non-empty `PLAN_BUG_ID` |
| `plan-review` Ready import | Soft: import may no-op / be skipped; file fallback | **Fail-closed re-assert** via `plan-assert-gitbug.sh` (idempotent import if needed) |
| `plan-implement` start | May run entirely on file checklist | **Preflight HALT** if date-slug resolves `SOURCE=file` on a healthy create path |
| Land / cutover | Early single-file import + full migrate backstop (timeout-prone) | Prefer **single-plan** import/verify/close; full migrate **emergency-only** messaging |
| Shared assert surface | Ad-hoc resolve greps in skill prose | **`plan-assert-gitbug.sh`** + bats |
| Historical / Dewey `SOURCE=file` | Reversible fallback | **Unchanged** (legacy only) |
| git-bug binary | 0.10.1 | **Unchanged** (no newer release exists) |
| Swift library | shipped | **Unchanged** |

> The canonical Lens/Prism/Traversal rows of the plan-template Delivered-vs-deferred table are
> intentionally absent: this is a meta/tooling plan with no optic-API deliverables. The Decision
> Log (D1–D5) stands in for a titled "Architectural Notes" section.

### Unchanged behaviors

- **No Swift / `Package.swift` / DocC / Vision** product API changes.
- **`SOURCE=file`** remains the reversible fallback for not-yet-migrated historical plans and
  Dewey labels (`plan-resolve.sh` dual path intact).
- **INDEX master-only** — feature branches never stage `plans/INDEX.md`.
- **Master-safe land** — bot never merges / never pushes `master`.
- Shared **`with_store_lock` / `with_gitbug_lock`** PR #75 rule: validate first, lock only for
  pre-planned store I/O, never hold the flock across slow work.
- Existing plan-tracking bats suites continue to pass (extend, do not weaken).

---

## Non-Goals

- **Upgrading or replacing git-bug.** Upstream is **0.10.1 with no newer release**; this plan
  works around deadlock/timeout patterns (single-plan import, chunk/timeout, assert) rather than
  waiting on an unavailable upgrade.
- **Full historical re-migration** of already-verified `SOURCE=gitbug` plans.
- Closing dual-runtime bugs (`1c58df1`, `bf48815`, `698784c`), workflow-testing (`f38d50b`), or
  `kind:design` taxonomy (`e0a4d80`).
- Removing the Dewey / `SOURCE=file` resolver path.
- Auto-prune of abandoned draft plan-bugs (document recovery only unless a one-liner is free).
- Any Swift library or Evolution.md product migration entries.

---

## Risks & Mitigations

| Risk | Likelihood | Mitigation |
|---|---|---|
| Abandoned drafts pollute `kind:plan` store (create-time import) | High | D1: accept pollution vs multi-worktree blindness; document close/abandon procedure in PROJECT.md; import stays **idempotent**; no auto-delete this plan |
| git-bug 0.10.1 deadlock/timeout on create import | Med | Single-plan `plan-import.sh import --file` only; store lock discipline; clear fail messages + retry; never full migrate on create |
| Agents skip skill steps under Grok | Med | Shared `plan-assert-gitbug.sh` fail-closed at create, review Ready, and implement preflight — three gates, one script |
| Overturning store-health D2 confuses authors | Med | Decision Log D1 records the supersession explicitly; skill prose cites this plan’s D1 |
| Land path still invokes full migrate unnecessarily | Med | Phase 4: assert-first; full migrate only when assert fails and operator/repair path documents emergency |

---

## Global Constraints

- **No Swift / `Package.swift` change.**
- **Operative phase gates (no-Swift plan)** — Swift gates N/A. Use: `shellcheck -x`, `shfmt -d`
  (`-i 4 -ci`), `script-review`, `bats`; skills: `markdown-review` / skill prose review when
  SKILL.md changes; wire new bats into `.claude/scripts/tests/run-tests.sh`.
- **Brew bash-5 only** (`#!/opt/homebrew/bin/bash`); no `mapfile`/`readarray` in the raw agent shell.
- **All git-bug store access** via `with_store_lock` / `with_gitbug_lock` (PR #75 scoping).
- **Worktree / master-safe land** project law unchanged.
- **User-question UX** for any mid-implement consent pause.
- **Date-slug only for new plans** — hard gate applies to schedulable date-slug labels; Dewey
  remains `SOURCE=file` by design.
- Prefer approved executables under `.claude/scripts/` (INDEX / `# approved:` headers).

---

## Phases at a Glance

| # | Title | Delivers | Bugs |
|---|---|---|---|
| 0 | Housekeeping — store re-verify | Confirm `40e04f5` open; sample resolve/import/land backstop; clean tree | `40e04f5` (verify) |
| 1 | `plan-assert-gitbug.sh` | Shared assert script + bats (exit modes for gitbug / file / bad label) | — |
| 2 | plan-create hard-import | Create path imports + asserts `SOURCE=gitbug` | `40e04f5` (create half) |
| 3 | plan-review Ready re-assert | Ready path fail-closed re-assert (idempotent import) | `40e04f5` (review half) |
| 4 | implement + land single-plan path | Implement preflight HALT; land prefers single-plan verify; full migrate emergency-only | `40e04f5` (implement/land) |
| 5 | Exports, Docs, CHANGELOG | PROJECT.md + skills + CHANGELOG; close `40e04f5` | `40e04f5` (close) |
| 6 | Commit & Tag | Residual commit hygiene; land-ready tree (`patch` tag at land only) | — |

---

## Decision Log

| ID | Decision | Context | Options considered | Outcome |
|---|---|---|---|---|
| D1 | **Create-time import + review re-assert** (supersedes store-health 0.3.19 D2 for _new_ date-slugs) | Multi-worktree share requires bug refs from day zero; review-only soft import was skippable | (a) create-only; (b) review Ready only; (c) first phase only; (d) create import + review re-assert | **(d)** — create hard-imports; Ready re-asserts; implement also preflights |
| D2 | Shared **`plan-assert-gitbug.sh`** is the single fail-closed gate | Skills must not re-implement resolve greps | (a) inline skill checks; (b) shared script; (c) route-verify only | **(b)** shared script + bats; skills call it |
| D3 | **Fail closed** when assert fails on new date-slug paths | Soft import left `SOURCE=file` silently | (a) warn-only; (b) fail-closed | **Fail-closed** at create, Ready, implement preflight |
| D4 | Full **`plan-cutover` migrate** is emergency repair only | Land timeouts misread as “reignite store” | (a) keep always-on full migrate; (b) assert-first + emergency migrate; (c) remove migrate | **(b)** single-plan happy path; migrate documented emergency |
| D5 | **git-bug stays 0.10.1** — no upgrade path | No newer release exists; deadlock class known | (a) wait for upstream; (b) work around | **(b)** single-plan ops + timeout messaging |

### D1 — Create-time import + review re-assert

Store-health **0.3.19 D2** deliberately delayed import until plan-review Ready so abandoned
drafts would not pollute the DAG. That tradeoff lost: create→review is often skipped, and
phase state never becomes multi-worktree CRDT state until land. This plan **accepts draft
pollution** as cheaper than silent `SOURCE=file` and multi-machine blindness. Ready remains a
**second gate** (idempotent import + assert), not the first time the plan enters the store.

```bash
# Create path (canonical hard-gate sequence)
plan-import.sh import --file "plans/<slug>.md"
plan-assert-gitbug.sh "<slug>"   # exit non-zero → skill HALT
```

### D2 — Shared `plan-assert-gitbug.sh`

One script owns the acceptance predicate so create, review, implement, and land do not drift:

```bash
# usage: plan-assert-gitbug.sh <plan-label>
# exit 0  — SOURCE=gitbug and PLAN_BUG_ID non-empty
# exit 1  — malformed label / resolve failure
# exit 2  — SOURCE=file or empty PLAN_BUG_ID (hard-gate failure)
if ! eval "$(plan-resolve.sh "$label")"; then
  exit 1
fi
if [[ "$SOURCE" != gitbug || -z "${PLAN_BUG_ID:-}" ]]; then
  exit 2
fi
exit 0
```

Exact flags/output are Phase 1; must remain fixture-testable and free of store writes.
Resolve failure maps to exit **1**; hard-gate failure (file / empty id) maps to exit **2**.

### D3 — Fail closed

A date-slug plan that is not in the store is a **hard error** on the create / Ready / implement
paths, not a warning. Operators still use `SOURCE=file` only for intentional legacy/Dewey cases
(assert may gain `--allow-file` for tests/repair; production skills do not pass it).

### D4 — Land: single-plan first

Happy path: import (if needed) + `plan-assert-gitbug.sh` + land close/stamp. Full
`plan-cutover.sh migrate` remains available for empty/corrupt store recovery with explicit
messaging that it is **not** required when the single plan already asserts clean.

### D5 — Stay on git-bug 0.10.1

There is **no newer git-bug release** to adopt. Mitigations are operational (single-plan import,
locks, timeouts, assert), not a binary upgrade.

---

## Phase 0 — Housekeeping: store re-verify (bug `40e04f5`)

### Goal

Housekeeping only: confirm the P0 still open, capture the current create → resolve → land
behavior as a baseline, and leave a clean tree before skill/script changes.

### Interfaces

- **Consumes:** git-bug store; `plan-resolve.sh`; `plan-tag-on-merge.sh` (read-only land-path
  inspection); bug `40e04f5`
- **Produces:** Phase 0 notes in the phase commit message (no product files required)

### Prerequisites

None (plan authoring complete; branch clean enough to work).

### Steps

1. Run worktree preflight: `enforce-worktree-branch.sh --preflight`.
2. Show bug `40e04f5` — confirm `open` and formal label `priority:high` still accurate
   (P0 is title/prose severity only; do not require a non-grammar `priority:p0` label).
3. Sample resolve on a recently created date-slug plan (if any still file-only) and on a known
   `SOURCE=gitbug` plan; record both in the commit message.
4. Note land-path behavior in `plan-tag-on-merge.sh` (single-file import + full cutover
   backstop) without changing it yet.
5. Confirm git-bug version is 0.10.1 (`git bug version` or equivalent) for Decision Log D5.

### Checklist

- [ ] Worktree branch verified
- [ ] `40e04f5` still open (or reopened if closed in error); `priority:high` present
- [ ] Baseline `SOURCE=` samples recorded
- [ ] No product code changed unless accidental dirt from preflight is cleaned
- [ ] `script-review` N/A if no scripts touched; otherwise run on touched files
- [ ] Swift phase-gate build/format/lint (BuildProject / swiftformat / swiftlint) **N/A** — no Swift
- [ ] Swift phase-gate review dimensions (code-review / law-verify / vision) **N/A** — no optic
      API; stand-in is notes-only verification above

---

## Phase 1 — `plan-assert-gitbug.sh` + bats

### Goal

Ship a reusable, fixture-testable assert script that fail-closes when a plan label does not
resolve `SOURCE=gitbug` with a non-empty `PLAN_BUG_ID`.

### Interfaces

- **Consumes:** `plan-resolve.sh` (which already sources `parse-plan-id.sh` — assert does not
  need to call parse-plan-id directly); `build-executable-index.sh` (regenerate INDEX after
  headers land)
- **Produces:** `.claude/scripts/plan-assert-gitbug.sh`;
  `.claude/scripts/tests/plan-assert-gitbug.bats`; wiring in
  `.claude/scripts/tests/run-tests.sh`; regenerated `.claude/scripts/INDEX.md` (via
  `build-executable-index.sh` only — never hand-edited); `# when:` / `# usage:` /
  `# approved:` headers on the new script

### Prerequisites

Phase 0 checklist all `[x]`.

### Steps

1. Implement `plan-assert-gitbug.sh` per D2 (read-only; no store writes). Document exit codes.
2. Optional flags only if needed for tests (e.g. `--allow-file` for explicit legacy checks) —
   default remains fail-closed for `SOURCE=file`.
3. Add bats covering: good gitbug label (fixture or live store sample), file-only / missing
   slug → exit 2, malformed label → exit 1.
4. Wire suite into `.claude/scripts/tests/run-tests.sh`.
5. Discoverability (do **not** hand-edit generated `.claude/scripts/INDEX.md`):
   - Put `# when:` / `# usage:` / `# approved:` headers on `plan-assert-gitbug.sh` (see
     executable-header convention / PROJECT.md executable-discovery)
   - Regenerate INDEX: `build-executable-index.sh` (or the approved equivalent)
   - Keep `build-executable-index.sh --check` green
6. `shellcheck -x` and `shfmt` clean; `/script-review` on the new script + bats.

### Checklist

- [ ] `plan-assert-gitbug.sh` present with approved headers
- [ ] bats green for exit 0 / 1 / 2 cases
- [ ] `run-tests.sh` includes the new suite
- [ ] Verified by — `plan-assert-gitbug.bats`
- [ ] INDEX regenerated via `build-executable-index.sh` (not hand-edited); `--check` green
- [ ] `shellcheck -x` / `shfmt -d -i 4 -ci` clean
- [ ] `script-review` skill run; violations fixed
- [ ] Swift phase-gate build/format/lint **N/A** — no Swift; stand-ins: `shellcheck -x` /
      `shfmt -d -i 4 -ci` / bats
- [ ] Swift phase-gate review dimensions **N/A** — no optic API; stand-in: `script-review`
- [ ] If any Swift slips in, full Swift gate (BuildProject / format / lint / code-review) applies

---

## Phase 2 — plan-create hard-import

### Goal

After writing a new plan file, `plan-create` **must** import it into git-bug and pass
`plan-assert-gitbug.sh` before the skill reports success.

### Interfaces

- **Consumes:** `plan-import.sh import --file`, `plan-assert-gitbug.sh`
- **Produces:** Updated `.claude/skills/plan-create/SKILL.md` — **new Step 5 (Hard-import
  into git-bug store)** inserted after Step 4 (Write the plan); renumber today’s Step 5
  (INDEX master-only) → Step 6 and Step 6 (After writing) → Step 7; remove the parenthetical
  “any plan-bug create” under the INDEX/commit guidance in favor of the mandatory import +
  assert step. **No new skill helper script** — invoke shared
  `.claude/scripts/plan-import.sh` and `.claude/scripts/plan-assert-gitbug.sh` from skill prose
  only (repeatable-process is already those approved scripts)

### Prerequisites

Phase 1 checklist all `[x]`.

### Steps

1. **Insert a new Step 5** in `plan-create/SKILL.md` **between** current Step 4 (Write the
   plan) and current Step 5 (Do **not** register in `plans/INDEX.md`). Renumber INDEX → Step 6
   and After writing → Step 7. New plans are **date-slugs only** (plan-create already rejects
   Dewey without `--allow-dewey`). The new Step 5 is a **mandatory** sequence after the file
   exists:
   - `plan-import.sh import --file "plans/<slug>.md"` (idempotent store write)
   - `plan-assert-gitbug.sh "<slug>"`:
     - exit **0** → create may report success
     - exit **1** → **HALT** (malformed label / resolve failure — fix label or environment)
     - exit **2** → **HALT** (SOURCE=file / empty PLAN_BUG_ID — retry import; store lock;
       do not claim create complete)
     - any other non-zero → **HALT**
2. In renumbered Step 6 (INDEX master-only): still **do not** call `plan-index.sh add` / stage
   `plans/INDEX.md`. Replace the parenthetical “and any plan-bug create” under commit guidance
   with a pointer to Step 5 (hard-import already ran; commit the plan file only, still no
   INDEX).
3. Document abandoned-draft recovery (close plan-bug or leave open with note) in skill prose
   briefly; full PROJECT.md text in Phase 5.
4. Do **not** add a plan-create skill `scripts/` helper for import/assert — call the shared
   scripts from prose (avoids a second assert implementation).
5. `/markdown-review` on the skill; no Swift gates.

### Checklist

- [ ] plan-create skill hard-imports and asserts before success (new Step 5; INDEX step renumbered)
- [ ] INDEX still not touched on create
- [ ] Fail-closed path documented with remedy
- [ ] Verified by — skill acceptance path + `plan-import.bats` still green (and Phase 1 assert
      bats for exit 0/1/2)
- [ ] `markdown-review` on changed skill markdown
- [ ] No new plan-create skill helper script (shared scripts only)
- [ ] Swift phase-gate build/format/lint **N/A** — no Swift
- [ ] Swift phase-gate review dimensions **N/A** — skill prose only; stand-in: `markdown-review`
- [ ] If any Swift slips in, full Swift gate applies

---

## Phase 3 — plan-review Ready re-assert

### Goal

At **Ready to implement**, plan-review re-asserts `SOURCE=gitbug` (idempotent import if the
create gate was skipped by an old agent) and **fails closed** if assert still fails.

### Interfaces

- **Consumes:** `plan-import.sh`, `plan-assert-gitbug.sh`
- **Produces:** Updated `.claude/skills/plan-review/SKILL.md` import step (fail-closed)

### Prerequisites

Phase 2 checklist all `[x]`.

### Steps

1. **Date-slug only:** if `$PLAN` is not a date-slug label, keep legacy file fallback (do not
   hard-fail Dewey). For date-slugs, change soft/no-op Ready import to:
   - `plan-import.sh import --file "plans/$PLAN_FILE"`
   - `plan-assert-gitbug.sh "$PLAN"` — **required**
   - exit **0** → Ready may proceed
   - exit **1** → not Ready / HALT (resolve / environment remedy)
   - exit **2** → not Ready / HALT (import/assert remedy; not silent SOURCE=file)
   - any other non-zero → not Ready / HALT
2. Remove or rewrite language that allows silent `SOURCE=file` when git-bug is “absent” for
   a new date-slug plan (missing git-bug binary is a hard environment error, not a soft skip).
   Do **not** remove Dewey / intentional SOURCE=file support.
3. Idempotency: second Ready on an already-imported plan still assert-passes.
4. `/markdown-review` on the skill.

### Checklist

- [ ] Ready path always ends with successful assert for **date-slug** plans (Dewey skipped)
- [ ] Exit 1 vs 2 remedies documented for Ready HALT
- [ ] Idempotent re-import does not duplicate phase nodes incorrectly (import contract)
- [ ] Verified by — skill acceptance + existing `plan-import.bats` still green
- [ ] `markdown-review` on changed skill markdown
- [ ] Swift phase-gate build/format/lint **N/A** — no Swift
- [ ] Swift phase-gate review dimensions **N/A** — skill prose only; stand-in: `markdown-review`
- [ ] If any Swift slips in, full Swift gate applies

---

## Phase 4 — plan-implement preflight + land single-plan path

### Goal

`plan-implement` / phase start refuses date-slug plans that resolve `SOURCE=file`; land path
prefers single-plan import/assert and treats full migrate as emergency-only.

### Interfaces

- **Consumes (read-only):** `.claude/scripts/plan-assert-gitbug.sh` (Phase 1); label-form
  detection via `parse-plan-id.sh` / resolve (date-slug vs Dewey)
- **Consumes (store-write path):** `.claude/scripts/plan-import.sh import --file` on land when
  the plan is not yet in the store (idempotent write)
- **Produces (concrete edit targets):**
  - `.claude/skills/plan-implement/SKILL.md` — date-slug-only preflight assert after resolve
  - `.claude/skills/phase-implement/SKILL.md` — **same** hard-gate preflight for **date-slug**
    plans (unconditional for date-slugs — do not leave a SOURCE=file checklist fallback for
    new date-slugs; **Dewey / intentional SOURCE=file skips the hard gate**)
  - `.claude/skills/gh-pr-merge/SKILL.md` — primary skill prose target if it still describes
    always-on `plan-cutover` ignition; rewrite to D4 assert-first happy path
  - `.claude/skills/land-branch/SKILL.md` — only if it describes cutover/migrate (today may be
    a no-op under that qualifier; do not invent cutover prose if absent)
  - `.claude/scripts/plan-tag-on-merge.sh` — **D4 assert-first:** when `plan-assert-gitbug.sh`
    passes for the landing plan, **skip** full `plan-cutover.sh migrate`; run full migrate only
    on explicit emergency repair / empty-or-corrupt store conditions. Update `# when:` / usage
    headers if they still claim always-on full migrate; regenerate
    `.claude/scripts/INDEX.md` via `build-executable-index.sh` and keep `--check` green
  - `.claude/scripts/plan-cutover.sh` — emergency-only / repair messaging and call-site
    discipline aligned with D4 (happy path is single-plan import/assert/close); same header +
    INDEX regen if messaging headers change
  - Tests: extend existing land/import bats if present (prefer
    `.claude/scripts/tests/plan-import.bats` and any `plan-tag-on-merge` / cutover suite under
    `.claude/scripts/tests/`); otherwise add
    `.claude/scripts/tests/plan-assert-land-path.bats` covering assert-pass skips full migrate

### Prerequisites

Phase 3 checklist all `[x]`.

### Steps

1. **Implement preflight (date-slug only):** after resolving the plan label, if the label is
   **not** a schedulable date-slug (Dewey / intentional legacy), skip the hard gate (SOURCE=file
   remains allowed). For date-slugs, run `plan-assert-gitbug.sh`:
   - exit **0** → continue
   - exit **1** (malformed / resolve failure) → **HALT** with resolve/environment remedy
   - exit **2** (SOURCE=file or empty PLAN_BUG_ID) → **HALT** with “run plan-import / re-create
     gate; do not continue on SOURCE=file for a new date-slug”
   - any other non-zero → **HALT** (treat as hard failure; do not soft-continue)
2. **Land path (D4 pinned):** for the landing **date-slug** plan, single-plan
   `import --file` (store write if needed) + `plan-assert-gitbug.sh` is the happy path. If
   assert **passes**, **skip** full migrate. If assert **fails** and the operator is on an
   empty/corrupt store repair path, then and only then invoke `plan-cutover.sh migrate`
   (emergency), with messaging that full migrate is **not** required when the single plan
   already asserts clean. Touch `plan-tag-on-merge.sh` / `plan-cutover.sh` only as needed for
   that control flow.
3. Update skill prose for `plan-implement` / `phase-implement` / `gh-pr-merge` (and
   `land-branch` only if it mentions cutover) — both implement skills get the date-slug
   hard-gate preflight with exit 1 vs 2 remedies.
4. Add or extend bats if land/assert branching is scripted; keep land hooks master-safe.
5. `shellcheck` / `shfmt` / `script-review` on touched scripts; markdown-review on skills.

### Checklist

- [ ] Implement preflight HALTs on `SOURCE=file` for date-slug plans (plan-implement **and**
      phase-implement)
- [ ] Land happy path does not require full-store migrate when assert is clean
- [ ] Full migrate documented as emergency repair
- [ ] Verified by — Phase 1 assert bats + land-path bats (extended existing suite or
      `plan-assert-land-path.bats`)
- [ ] `shellcheck -x` / `shfmt -d -i 4 -ci` clean on touched scripts
- [ ] `script-review` on every touched `.claude/scripts/*.sh` (and new/changed bats)
- [ ] `markdown-review` on every touched skill SKILL.md
- [ ] Executable headers + INDEX regen/`--check` if land script headers changed
- [ ] Swift phase-gate build/format/lint **N/A** — no Swift; stand-ins: `shellcheck -x` /
      `shfmt -d -i 4 -ci` / bats
- [ ] Swift phase-gate review dimensions **N/A** — no optic API; stand-ins: `script-review` /
      `markdown-review`
- [ ] If any Swift slips in, full Swift gate applies

---

## Phase 5 — Exports, Docs, CHANGELOG

### Goal

Document the hard-gate invariant, close bug `40e04f5`, and record the CHANGELOG entry.
Exports N/A for library surfaces (tooling/meta — recorded explicitly below).

### Interfaces

- **Consumes:** Phases 1–4 deliverables
- **Produces:** `.claude/PROJECT.md` updates (plan-store section; mechanism-scripts table rows
  for `plan-assert-gitbug.sh` and any land assert-first notes on `plan-tag-on-merge.sh` /
  `plan-cutover.sh`; Skill Configuration for `plan-create`, `plan-review`, `plan-implement`,
  `phase-implement`, and land skills that still describe always-on cutover / file-checklist
  fallback); skill cross-links; `CHANGELOG.md` Unreleased entry **and** Evolution series
  overall-progress table row (update or explicit N/A); closed bug `40e04f5`

### Prerequisites

Phase 4 checklist all `[x]`.

### Steps

1. **Exports (all N/A — tooling/meta, recorded explicitly):** no new public Swift symbols (no
   DocC requirement); no Vision.md API alignment; no Evolution.md product migration entries;
   no Evolution-adjacent CHANGELOG progress-table row unless the series already maintains one
   for tooling (then update or N/A in checklist); no new skills requiring `skill-creator`
   (existing plan lifecycle skills only gain prose).
2. Update `.claude/PROJECT.md` plan-store / plan-tracking section:
   - New date-slug plans **must** be `SOURCE=gitbug` after create
   - `plan-assert-gitbug.sh` is the shared gate
   - store-health D2 superseded by this plan’s D1 for new plans
   - abandoned-draft recovery note
   - full migrate = emergency only
   - git-bug **0.10.1, no newer release** (D5)
   - **Mechanism-scripts table:** add a row for `plan-assert-gitbug.sh` (path + one-line role);
     update `plan-tag-on-merge.sh` / `plan-cutover.sh` rows if they still imply always-on full
     migrate (D4: assert-first; migrate emergency-only)
   - **Skill Configuration:** update `plan-create` (create-time import + assert) and
     `plan-review` (fail-closed Ready re-assert) so they supersede store-health **0.3.19 D2**
     for new date-slugs; update `plan-implement` / `phase-implement` for hard-gate preflight;
     update land skill rows (`land-branch` / `gh-pr-merge` as listed) away from always-on
     cutover / file-checklist fallback wording
3. Ensure `plan-create` / `plan-review` / `plan-implement` / `phase-implement` skills
   cross-link the assert script.
4. No new skills (interview: none) — `skill-creator` N/A.
5. Run `/context-review` if CLAUDE.md/AGENTS.md/skill descriptions need map tweaks — keep maps
   thin; do not dump procedures into CLAUDE.md.
6. CHANGELOG: Unreleased / patch entry for all phases; note bug `40e04f5` closed. Also update
   the **Evolution series — overall progress** table in CHANGELOG (or checklist **N/A** only
   if that table no longer exists — as of this plan authoring it does).
7. Close git-bug `40e04f5` with a comment pointing at this plan label (status `closed`).
8. `markdown-review` on changed docs.

### Checklist

- [ ] Exports N/A recorded: no public Swift symbols / DocC; no Vision.md API edits; no
      Evolution.md product migrations; no new skills via `skill-creator`
- [ ] PROJECT.md documents the invariant and D1 supersession
- [ ] PROJECT.md mechanism-scripts table includes `plan-assert-gitbug.sh` (+ land assert-first
      notes on cutover/tag scripts if those rows exist)
- [ ] PROJECT.md Skill Configuration: `plan-create` / `plan-review` create-time import +
      fail-closed Ready re-assert; `plan-implement` / `phase-implement` preflight; land skills
      no longer describe always-on full migrate as happy path
- [ ] Skills consistent with scripts
- [ ] CHANGELOG Unreleased entry for the plan
- [ ] CHANGELOG Evolution series overall-progress table updated (or explicit N/A if removed)
- [ ] Bug `40e04f5` closed with plan reference
- [ ] `/context-review` if map files touched; Must-fix resolved
- [ ] Stale skill / procedure references in CLAUDE.md / AGENTS.md scanned — remove or update
      (or explicit N/A if maps untouched this phase)
- [ ] `markdown-review` on changed markdown
- [ ] No Swift / Package.swift drift
- [ ] Swift phase-gate build/format/lint **N/A** — no Swift
- [ ] Swift phase-gate review dimensions **N/A** — docs/skills only; stand-ins:
      `markdown-review` / `context-review`
- [ ] If any Swift slips in, full Swift gate applies

---

## Phase 6 — Commit & Tag

### Goal

Final commit hygiene for the plan; concrete semver tag is assigned **at land** from
`> **Release:** patch` (not from the plan label).

### Interfaces

- **Consumes:** Phase 5 deliverables (PROJECT.md, CHANGELOG, skill cross-links, closed
  `40e04f5`)
- **Produces:** residual commit hygiene / land-ready working tree only — **no new interfaces**
  (no new scripts, skills, or store schema). Annotated semver tag is produced at land by
  `plan-tag-on-merge.sh`, not in this phase.

### Prerequisites

Phase 5 checklist all `[x]`.

### Steps

1. `git status` — confirm only intended files remain; no `plans/INDEX.md` staging.
2. Commit any residual Phase 5 docs with message format:

   ```text
   Plan 2026-08-02-hard-gate-new-plans-into-git-bug-store · Phase 6 — Commit & Tag

   Hard-gate new date-slug plans into git-bug (create import + assert, review
   re-assert, implement preflight, land single-plan happy path). Closes 40e04f5.

   Co-Authored-By: Claude <noreply@anthropic.com>
   ```

3. Do **not** push `master` or create the annotated version tag locally as the release
   authority — land path (`plan-tag-on-merge.sh`) computes and pushes the tag after merge.
4. Open / complete land via `land-branch` / PR skills when the user requests landing.

### Checklist

- [ ] Working tree clean (or only intentional untracked local files)
- [ ] No `plans/INDEX.md` on the feature branch commit
- [ ] Release kind still `patch` in plan header
- [ ] Ready for `/plan-review` was already done before Phase 1; re-run only if the plan body
      changed after review

---

## Open Questions

None blocking. Optional follow-ups (not this plan):

1. Abandoned-draft prune skill / `plan-bug` close helper for never-implemented creates.
2. Multi-machine “did `git bug pull` land the new plan-bug?” smoke in implement preflight.
3. Dual-runtime parity detector (`bf48815`) as a separate patch plan.

---

## Acceptance (plan-level, from bug `40e04f5`)

- `plan-create` leaves `plan-resolve` → `SOURCE=gitbug` + non-empty `PLAN_BUG_ID`.
- Second worktree / clone after bug-ref fetch/pull can resolve the same plan-bug (document
  push/pull; assert does not replace network sync).
- `plan-implement` never proceeds on `SOURCE=file` for a newly created date-slug on a healthy
  store.
- Land does not invoke full migrate when the single plan already asserts clean.
- Bug `40e04f5` closed.
