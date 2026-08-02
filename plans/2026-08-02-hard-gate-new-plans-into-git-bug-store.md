# Hard-gate new plans into git-bug store

> **Release:** patch
> **Landed:** 0.3.26
>
> Generated projection of the `kind:plan` git-bug graph — do not edit by hand.
> Regenerate with `plan-project.sh plan <id>`; edit the bug, not the generated projection.

---

**Label / filename:** `2026-08-02-hard-gate-new-plans-into-git-bug-store`  
**Source design bug:** `40e04f5` (`design`, `kind:bug`, `priority:p0`, `priority:high`, `type:tooling`) —
_P0: New plans not hard-gated into git-bug store (SOURCE=file until land/migrate)_
## Overview

This is a tooling/meta plan: it hardens plan lifecycle skills and scripts only — no Swift
library sources, no `Package.swift`. It closes the P0 gap that leaves newly created plans on
the reversible `SOURCE=file` path until (sometimes skipped) plan-review import or a
timeout-prone land-time full migrate.

**Problem.** After store-health plan **0.3.19** (D2), import attaches at **plan-review Ready**,
and `plan-create` Step 5 only optionally mentions plan-bug create. Agents under Grok/manual
flows skip review import; concurrent worktrees cannot share `phase/<slug>:<state>` via bug
refs; land falls back to full `plan-cutover.sh migrate` (slow, git-bug 0.10.1 timeout-prone).
Operators mis-read a single missing plan as a need for store “reignition.”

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

## Decision Log

| ID | Decision | Context | Options considered | Outcome |
|---|---|---|---|---|
| D1 | **Create-time import + review re-assert** (supersedes store-health 0.3.19 D2 for *new* date-slugs) | Multi-worktree share requires bug refs from day zero; review-only soft import was skippable | (a) create-only; (b) review Ready only; (c) first phase only; (d) create import + review re-assert | **(d)** — create hard-imports; Ready re-asserts; implement also preflights |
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
# Create path (conceptual)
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
eval "$(plan-resolve.sh "$label")"
[[ "$SOURCE" == gitbug && -n "$PLAN_BUG_ID" ]] || exit 2
```

Exact flags/output are Phase 1; must remain fixture-testable and free of store writes.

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

---

## Phase `phase-0` — [x]

> **Depends on:** _none (root)_

Confirm the P0 still open and capture the current create → resolve → land behavior as a
baseline before changing skills.

- **Consumes:** git-bug store; `plan-resolve.sh`; bug `40e04f5`
- **Produces:** Phase 0 notes in the phase commit message (no product files required)

None (plan authoring complete; branch clean enough to work).

1. Run worktree preflight: `enforce-worktree-branch.sh --preflight`.
2. Show bug `40e04f5` — confirm `open` and `priority:p0` still accurate.
3. Sample resolve on a recently created date-slug plan (if any still file-only) and on a known
   `SOURCE=gitbug` plan; record both in the commit message.
4. Note land-path behavior in `plan-tag-on-merge.sh` (single-file import + full cutover
   backstop) without changing it yet.
5. Confirm git-bug version is 0.10.1 (`git bug version` or equivalent) for Decision Log D5.

- [x] Worktree branch verified
- [x] `40e04f5` still open (or reopened if closed in error)
- [x] Baseline `SOURCE=` samples recorded
- [x] No product code changed unless accidental dirt from preflight is cleaned
- [x] `script-review` N/A if no scripts touched; otherwise run on touched files

---

---

## Phase `phase-1` — [x]

> **Depends on:** phase-0

Ship a reusable, fixture-testable assert script that fail-closes when a plan label does not
resolve `SOURCE=gitbug` with a non-empty `PLAN_BUG_ID`.

- **Consumes:** `plan-resolve.sh`, `parse-plan-id.sh` (as resolve already does)
- **Produces:** `.claude/scripts/plan-assert-gitbug.sh`;
  `.claude/scripts/tests/plan-assert-gitbug.bats`; wiring in `run-tests.sh`;
  `# when:` / `# usage:` / `# approved:` headers

Phase 0 checklist all `[x]`.

1. Implement `plan-assert-gitbug.sh` per D2 (read-only; no store writes). Document exit codes.
2. Optional flags only if needed for tests (e.g. `--allow-file` for explicit legacy checks) —
   default remains fail-closed for `SOURCE=file`.
3. Add bats covering: good gitbug label (fixture or live store sample), file-only / missing
   slug → exit 2, malformed label → exit 1.
4. Wire suite into `.claude/scripts/tests/run-tests.sh`.
5. Register the script in `.claude/scripts/INDEX.md` if that index lists assert helpers.
6. `shellcheck -x` and `shfmt` clean; `/script-review` on the new script + bats.

- [x] `plan-assert-gitbug.sh` present with approved headers
- [x] bats green for exit 0 / 1 / 2 cases
- [x] `run-tests.sh` includes the new suite
- [x] Verified by — `plan-assert-gitbug.bats`
- [x] `shellcheck -x` / `shfmt -d -i 4 -ci` clean
- [x] `script-review` skill run; violations fixed

---

---

## Phase `phase-2` — [x]

> **Depends on:** phase-1

After writing a new plan file, `plan-create` **must** import it into git-bug and pass
`plan-assert-gitbug.sh` before the skill reports success.

- **Consumes:** `plan-import.sh import --file`, `plan-assert-gitbug.sh`
- **Produces:** Updated `.claude/skills/plan-create/SKILL.md` Step 5 (and any tiny helper
  script under the skill if prose alone is unsafe)

Phase 1 checklist all `[x]`.

1. Replace optional “any plan-bug create” prose with a **mandatory** sequence:
   - Write `plans/<slug>.md`
   - `plan-import.sh import --file "plans/<slug>.md"` (idempotent)
   - `plan-assert-gitbug.sh "<slug>"` — non-zero → **HALT** with remedy (retry import;
     store lock; do not claim create complete)
2. Still **do not** call `plan-index.sh add` / stage `plans/INDEX.md` (INDEX master-only).
3. Document abandoned-draft recovery (close plan-bug or leave open with note) in skill prose
   briefly; full PROJECT.md text in Phase 5.
4. If a mechanical sub-step is deterministic, prefer a skill `scripts/` helper over free-form
   agent shell (repeatable-process).
5. `/markdown-review` on the skill; no Swift gates.

- [x] plan-create skill hard-imports and asserts before success
- [x] INDEX still not touched on create
- [x] Fail-closed path documented with remedy
- [x] Verified by — skill checklist + manual or bats-driven import fixture if added
- [x] `markdown-review` on changed skill markdown
- [x] `script-review` if any new skill scripts

---

---

## Phase `phase-3` — [x]

> **Depends on:** phase-2

At **Ready to implement**, plan-review re-asserts `SOURCE=gitbug` (idempotent import if the
create gate was skipped by an old agent) and **fails closed** if assert still fails.

- **Consumes:** `plan-import.sh`, `plan-assert-gitbug.sh`
- **Produces:** Updated `.claude/skills/plan-review/SKILL.md` import step (fail-closed)

Phase 2 checklist all `[x]`.

1. Keep import at Ready; change soft/no-op behavior to:
   - `plan-import.sh import --file "plans/$PLAN_FILE"`
   - `plan-assert-gitbug.sh "$PLAN"` — **required**; non-zero → not Ready / HALT
2. Remove or rewrite language that allows silent `SOURCE=file` when git-bug is “absent” for
   a new date-slug plan (missing git-bug binary is a hard environment error, not a soft skip).
3. Idempotency: second Ready on an already-imported plan still assert-passes.
4. `/markdown-review` on the skill.

- [x] Ready path always ends with successful assert for date-slug plans
- [x] Idempotent re-import does not duplicate phase nodes incorrectly (import contract)
- [x] Verified by — skill acceptance + existing `plan-import.bats` still green
- [x] `markdown-review` on changed skill markdown

---

---

## Phase `phase-4` — [x]

> **Depends on:** phase-3

`plan-implement` / phase start refuses date-slug plans that resolve `SOURCE=file`; land path
prefers single-plan import/assert and treats full migrate as emergency-only.

- **Consumes:** `plan-assert-gitbug.sh`, `plan-import.sh`, `plan-tag-on-merge.sh` /
  `plan-cutover.sh` (behavior tweak, not rewrite)
- **Produces:** Updated `plan-implement` / `phase-implement` (and land scripts as needed)

Phase 3 checklist all `[x]`.

1. **Implement preflight:** after resolving the plan label, run `plan-assert-gitbug.sh`; on
   exit 2, HALT with “run plan-import / re-create gate; do not continue on SOURCE=file for a
   new date-slug.”
2. **Land path:** ensure single-plan `import --file` + assert runs before any full migrate;
   if assert already passes, **skip** full migrate (or gate migrate behind explicit repair /
   empty-store condition). Preserve timeout messaging that points to hand repair, not “always
   migrate.”
3. Update skill prose for `plan-implement` / `land-branch` / `gh-pr-merge` only where they
   describe cutover.
4. Add or extend bats if land/assert branching is scripted; keep land hooks master-safe.
5. `shellcheck` / `shfmt` / `script-review` on touched scripts; markdown-review on skills.

- [x] Implement preflight HALTs on `SOURCE=file` for date-slug plans
- [x] Land happy path does not require full-store migrate when assert is clean
- [x] Full migrate documented as emergency repair
- [x] Verified by — assert bats + any new land/import branch tests
- [x] `shellcheck` / `shfmt` clean on touched scripts
- [x] `script-review` + `markdown-review` as applicable

---

---

## Phase `phase-5` — [x]

> **Depends on:** phase-4

Document the hard-gate invariant, close bug `40e04f5`, and record the CHANGELOG entry.

- **Consumes:** Phases 1–4 deliverables
- **Produces:** `.claude/PROJECT.md` updates; skill cross-links; `CHANGELOG.md` entry;
  closed bug `40e04f5`

Phase 4 checklist all `[x]`.

1. Update `.claude/PROJECT.md` plan-store section:
   - New date-slug plans **must** be `SOURCE=gitbug` after create
   - `plan-assert-gitbug.sh` is the shared gate
   - store-health D2 superseded by this plan’s D1 for new plans
   - abandoned-draft recovery note
   - full migrate = emergency only
   - git-bug **0.10.1, no newer release** (D5)
2. Ensure `plan-create` / `plan-review` / `plan-implement` skills cross-link the assert script.
3. No new skills (interview: none).
4. Run `/context-review` if CLAUDE.md/AGENTS.md/skill descriptions need map tweaks — keep maps
   thin; do not dump procedures into CLAUDE.md.
5. CHANGELOG: Unreleased / patch entry for all phases; note bug `40e04f5` closed.
6. Close git-bug `40e04f5` with a comment pointing at this plan label (status `closed`).
7. `markdown-review` on changed docs.

- [x] PROJECT.md documents the invariant and D1 supersession
- [x] Skills consistent with scripts
- [x] CHANGELOG entry for the plan
- [x] Bug `40e04f5` closed with plan reference
- [x] `/context-review` if map files touched; Must-fix resolved
- [x] `markdown-review` on changed markdown
- [x] No Swift / Package.swift drift

---

---

## Phase `phase-6` — [x]

> **Depends on:** phase-5

Final commit hygiene for the plan; concrete semver tag is assigned **at land** from
`> **Release:** patch` (not from the plan label).

Phase 5 checklist all `[x]`.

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

- [x] Working tree clean (or only intentional untracked local files)
- [x] No `plans/INDEX.md` on the feature branch commit
- [x] Release kind still `patch` in plan header
- [x] Ready for `/plan-review` was already done before Phase 1; re-run only if the plan body
      changed after review

---
