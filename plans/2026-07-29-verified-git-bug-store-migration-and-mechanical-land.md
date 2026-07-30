# Verified git-bug store migration & mechanical land

> **Release:** patch
> **Landed:** 0.3.13
>
> Generated projection of the `kind:plan` git-bug graph — do not edit by hand.
> Regenerate with `plan-project.sh plan <id>`; edit the bug, not the generated projection.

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

Confirm a clean tree on `wt/claude`, commit this plan file and its INDEX row, and record the
pre-migration store baseline so later phases can prove the migration made progress.

`0.3.11` (`2026-07-29-scripted-master-safe-pr-landing-and-bot-commit-identity`) landed and tagged.

1. Run the worktree pre-flight (`enforce-worktree-branch.sh --preflight --rebase`); HALT if
   non-zero.
2. `git status` — confirm the only additions are this plan file and its INDEX row. Commit them.
3. Confirm the max tag: `git tag --sort=-v:refname | head -1` == `0.3.11`.
4. Record the **pre-migration store baseline** under the shared store lock: total plan files in
   `plans/*.md` (excluding `INDEX.md` / template), the current `KIND_PLAN_COUNT`, and the list of
   plans that already resolve `SOURCE=gitbug` (expected: 2). Capture it in the phase commit message
   so progress is auditable against a fixed baseline.

- [x] Worktree pre-flight passed on `wt/claude`
- [x] This plan file + INDEX row committed; working tree otherwise clean
- [x] Max tag is `0.3.11`
- [x] Pre-migration baseline recorded (plan-file count, `KIND_PLAN_COUNT`, ignited-plan list) under the store lock
- [x] `markdownlint` clean on this plan file

---

---

## Phase `phase-1` — [x]

> **Depends on:** phase-0

Route every git-bug store read AND write through the shared `with_store_lock`, and repair the
`plan-archive` test fixture so `plan-log.bats` passes.

- **Consumes:** `lib/gitbug-store-lock.sh` (`with_store_lock` / `with_gitbug_lock`); the enumerated
  direct-call sites in `plan-resolve.sh`, `plan-project.sh`, `plan-import.sh`, `plan-final-tag.sh`,
  `plan-index.sh`.
- **Produces:** every store-touching script sourcing and routing through the shared lock helper; a
  `setup_fixture` that copies `lib/gitbug-store-lock.sh` into the fixture tree.

Phase 0 checklist all `[x]`.

1. Sweep every script that references `git bug` for a store access that bypasses `with_store_lock`
   (start from the `809dfaf` inventory; confirm `detect-plan-state.sh` and `plan-log.sh` reach the
   store or only route in prose). Produce the definitive call-site list.
2. Route each read and write through the shared, sourceable `lib/gitbug-store-lock.sh` — either by
   sourcing `with_store_lock` directly or by delegating the git-bug call through `plan-bug.sh`.
   Ensure no script that already holds the lock re-wraps it (self-deadlock guard).
3. Fix `plan-archive/tests/lib/test-utils.bash` `setup_fixture` to also copy
   `.claude/scripts/lib/gitbug-store-lock.sh` into the fixture's `.claude/scripts/lib/`, so
   `plan-log.sh` → `plan-resolve.sh` finds the lib.
4. Confirm no onboarding doc (README, PROJECT.md, `gitbug-plan-grammar.md`) documents a git-bug
   setup without also installing `flock`.

- [x] Definitive store-access call-site inventory produced; every read AND write routes through the shared `with_store_lock`
- [x] No script re-wraps a lock a caller already holds (self-deadlock guard verified)
- [x] `setup_fixture` copies `lib/gitbug-store-lock.sh`; the 12 `plan-log.bats` cases pass — Verified by the `plan-log.bats` suite
- [x] `flock` install confirmed present wherever a git-bug setup is documented
- [x] `route-verify` fixtures cover any routing decision changed by the lock rewrap
- [x] `shellcheck` clean; `shfmt -d` no diff; `bats` suites for changed scripts pass; `script-review` run

---

---

## Phase `phase-2` — [x]

> **Depends on:** phase-1

Add a first-class `plan-index.sh` subcommand that edits a single INDEX row additively while the
store is partially ignited, so no caller re-derives the row shape or triggers the whole-file regen
wipe.

- **Consumes:** `plan-index.sh` (`gitbug_is_source()` short-circuit at :58-92; `do_complete`
  additive path at :257); the row shape emitted by `plan-project.sh index`.
- **Produces:** a `plan-index.sh` additive single-row edit subcommand reachable under gitbug
  ignition, matching the projection's row shape.

Phase 1 checklist all `[x]` (the additive edit must run under the shared lock).

1. Add a first-class additive-edit subcommand to `plan-index.sh` (e.g. `set-row` / `upsert-row`)
   that inserts-or-replaces exactly one plan's INDEX row and never regenerates the whole file, and
   is reachable when `gitbug_is_source()` is true (bypasses the regen short-circuit for this path
   only).
2. Ensure the edited row is byte-identical to the row `plan-project.sh index` would project for that
   plan once its bug is fully ignited, so additive and projected states converge.
3. Reconcile with `0.3.11`'s inline additive edit in `plan-land-prep.sh`: `plan-land-prep.sh` should
   call this subcommand rather than re-implementing the row edit inline (remove the duplication).

- [x] `plan-index.sh` has a reachable additive single-row edit subcommand under gitbug ignition
- [x] The additive row matches the `plan-project.sh index` projection — Verified by a `bats` case asserting the additive edit drops no other row under partial (2-of-N) ignition and matches the projected row once ignited
- [x] `plan-land-prep.sh` calls the new subcommand instead of an inline row edit (duplication removed)
- [x] `shellcheck` clean; `shfmt -d` no diff; `plan-index` `bats` suite passes; `script-review` run

---

---

## Phase `phase-3` — [x]

> **Depends on:** phase-2

Make a multi-plan import complete reliably by engineering around the git-bug 0.10.1 deadlock:
chunk-one-plan-per-fresh-process + per-plan timeout + a resumable skip-done loop, plus a
non-blocking land-time cutover guard.

- **Consumes:** `plan-cutover.sh` (full-store ignition), `plan-import.sh import --file` (the
  reliable single-file unit), `plan-tag-on-merge.sh` (the land-time cutover caller).
- **Produces:** a chunked, per-plan-timeout, resumable cutover mechanism that surfaces the wedged
  plan; a timeout-guarded, best-effort non-blocking cutover invocation in `plan-tag-on-merge.sh`.

Phase 1 checklist all `[x]` (chunked imports run under the shared lock).

1. **Chunk the cutover** so each plan is imported in a fresh git-bug process (one `plan-import.sh
   import --file <one plan>` per invocation), avoiding the multi-plan single-process wedge.
2. **Add a per-plan timeout + resume**: bound each import; on timeout, surface which plan wedged
   (feeding `aa5d54f`) and stop rather than aborting silently; a re-run skips already-imported plans
   (idempotent upsert).
3. **Guard the land-time cutover** in `plan-tag-on-merge.sh`: wrap the `plan-cutover.sh` invocation
   in a timeout and treat it as best-effort non-blocking — the tag ref is pushed first, and a
   timeout/failure is a logged warning, never a hang (`6aacd5b`).

- [x] Cutover chunks to one plan per fresh git-bug process
- [x] Per-plan timeout + resumable skip-done loop; a wedged plan is named, not silently aborted — Verified by a `bats` case that a mid-loop failure is resumable (re-run skips done plans)
- [x] `plan-tag-on-merge.sh` cutover invocation is timeout-guarded and non-blocking (tag ref pushed first; cutover failure is a warning) — Verified by a `bats` case asserting a cutover timeout does not fail the tag step
- [x] `shellcheck` clean; `shfmt -d` no diff; `bats` suites for changed scripts pass; `script-review` run

---

---

## Phase `phase-4` — [x]

> **Depends on:** phase-3

Build the idempotent, fail-fast, resumable loop that imports and verifies one plan at a time,
advancing only when the current plan verifies `SOURCE=gitbug`.

- **Consumes:** the chunked per-plan import + timeout from Phase 3; `plan-resolve.sh`
  (`SOURCE`/`PLAN_BUG_ID`); `plan-project.sh` (byte-stable projection); the shared store lock.
- **Produces:** a migration-loop script that, for each plan file, imports then verifies (`SOURCE=gitbug`
  **and** a `kind:plan` bug in the JSON for its slug **and** a byte-stable projection) before
  advancing, stops+reports on the first failure, and skips already-verified plans on re-run.

Phase 3 checklist all `[x]` (the loop is built on the chunked, timeout-bounded import).

1. Enumerate `plans/*.md` (excluding `INDEX.md` / template) as the migration work-list.
2. For each plan in order: run `plan-import.sh import --file <plan>` (idempotent upsert-by-slug)
   under the shared store lock.
3. **Verify before advancing**: `plan-resolve.sh <label>` returns `SOURCE=gitbug` with a non-empty
   `PLAN_BUG_ID`, the locked `git bug bug --format json | jq` shows a `kind:plan` bug for the slug,
   and the plan's projection is byte-stable. Only advance when all three hold.
4. **Fail-fast**: on the first import-or-verify failure, STOP and report exactly which plan failed
   and why (D1); do not continue to the next plan.
5. **Resumable**: on re-run, skip any plan that already verifies `SOURCE=gitbug`, so a retry
   continues from the wedge.

- [x] The loop imports + verifies one plan at a time; advances only on a full three-way verify
- [x] Fail-fast: the first per-plan failure stops the run and names the plan — Verified by a `bats` case injecting a verify failure and asserting the loop stops + reports that plan
- [x] Idempotent + resumable: a re-run skips already-verified plans — Verified by a `bats` case running the loop twice and asserting the second run skips done plans
- [x] `route-verify` fixtures cover the advance / stop / skip decision branches
- [x] `shellcheck` clean; `shfmt -d` no diff; `bats` suites for changed scripts pass; `script-review` run

---

---

## Phase `phase-5` — [x]

> **Depends on:** phase-4

Wire the live migration as an explicit gated step and run it in-plan against the real shared store
until every plan resolves `SOURCE=gitbug`.

- **Consumes:** the Phase 4 verified loop; the Phase 3 chunk+timeout mechanism; the real git-bug
  store under the common git dir.
- **Produces:** an explicit gated live-migration entry point (dogfooded in-plan; kept wired as the
  land-time backstop per D6); the real store holding a `kind:plan` bug for every plan.

Phase 4 checklist all `[x]`.

1. Wire the live migration into an explicit, gated step (gated behind a clean `plan-import.sh
   round-trip` report, run under `with_store_lock`), reachable both for the in-plan dogfood run and
   as the idempotent land-time backstop — replacing the read-only `round-trip`-only wiring
   (`591b43b`).
2. **Dogfood it in-plan**: run the Phase 4 loop against the real store. On any per-plan failure,
   stop and report (D1), retry the resumable loop until it converges.
3. **Reach the hard bar**: re-run until `KIND_PLAN_COUNT` covers every plan file and each plan
   resolves `SOURCE=gitbug`; if a plan repeatedly wedges, retry the resumable loop (fresh process
   per plan) rather than accepting a tail (D1).
4. **Verify end state**: `git bug bug --format json | jq '[.[] | select(any(.labels[]?; . == "kind:plan"))] | length'` is non-zero and
   covers all plans; `plan-resolve.sh` returns `SOURCE=gitbug` with a real `PLAN_BUG_ID` for a
   spot-checked migrated plan; the reversible `SOURCE=file` fallback still resolves any label not in
   the store.

- [ ] Live migration wired as an explicit gated step (gated on `round-trip`, run under the store lock), replacing round-trip-only wiring
- [ ] Dogfood run executed in-plan; every per-plan failure stopped + reported + resumed
- [ ] **All plans resolve `SOURCE=gitbug`**; `KIND_PLAN_COUNT` covers every plan file (hard bar)
- [ ] Dual-form Dewey labels still resolve; the `SOURCE=file` fallback still resolves an un-imported label — Verified by a `plan-resolve.sh` spot check on a Dewey label and an out-of-store label
- [ ] `shellcheck` clean; `shfmt -d` no diff; `bats` suites for changed scripts pass; `script-review` run

---

---

## Phase `phase-6` — [x]

> **Depends on:** phase-5

Update the plan-tracking documentation to reflect the now-populated store and the git-bug version
decision, and close the seven bugs this plan resolves.

Phase 5 checklist all `[x]`.

1. Update `gitbug-plan-grammar.md` (D5 store-lock section) to state that every store access routes
   through the shared lock, and record that git-bug 0.10.1 is the latest release (no upstream fix)
   and the chunk+timeout+resume workaround is the permanent mechanism.
2. Update `.claude/PROJECT.md` to reflect the store as populated (`SOURCE=gitbug` for all plans) and
   the additive INDEX subcommand as the reusable CLI; update the mechanism-script roster.
3. Update `CLAUDE.md` where it describes SOURCE=file as the plan state (the plan-numbering section's
   "still SOURCE=file" note).
4. Run `/context-review`; resolve all Must-fix items (CLAUDE.md ≤ 100 lines, skill descriptions
   WHEN-only).
5. Add a CHANGELOG entry for each phase; update the Evolution series progress table.
6. Close the seven bugs (`809dfaf`, `85c2956`, `7282464`, `aa5d54f`, `6aacd5b`, `9bd5bc3`,
   `591b43b`) with the resolving commit references.

- [ ] `gitbug-plan-grammar.md` updated (shared-lock discipline + 0.10.1-is-latest note + chunk/timeout/resume workaround)
- [ ] `.claude/PROJECT.md` updated (store populated; additive INDEX subcommand; script roster)
- [ ] `CLAUDE.md` SOURCE=file / git-bug version notes corrected
- [ ] Key reference documents in CLAUDE.md's overview table updated to reflect current API — **N/A** (no new foundational reference doc; overview table unchanged)
- [ ] Stale skill references removed from CLAUDE.md — **N/A** (no skill renamed or removed by this plan)
- [ ] `/context-review` run; all Must-fix items resolved
- [ ] CHANGELOG entries added for all phases; Evolution table updated
- [ ] The seven bugs closed with commit references
- [ ] `markdownlint` clean; `check-doc-links.sh` passes; `skill-review` run on any changed skill

---

---

## Phase `phase-7` — [x]

> **Depends on:** phase-6

Land this plan as the next computed patch tag (≥ `0.3.12`) via the master-safe land path.

Phase 6 checklist all `[x]`.

1. Run `plan-land-prep.sh --plan 2026-07-29-verified-git-bug-store-migration-and-mechanical-land
   --final-phase 7`: compute the prospective version (max origin tag + `patch`), stamp `> **Landed:**`,
   fill the INDEX row **via the Phase 2 additive subcommand**, append implementation history, and
   squash to one commit on `wt/claude`.
2. Open the plan-final PR via `gh-pr-create` (canonical title/body, prospective version noted);
   Claude STOPs at a merge-ready PR — the maintainer merges.
3. After the maintainer merges, run `plan-tag-on-merge.sh`: verify the merge, assert `actual ==
   prospective`, push only the annotated tag ref (with the `plan:` trailer) on the merge commit,
   then run the **non-blocking** land-time cutover (D6).

- [ ] `plan-land-prep.sh` run; prospective version computed; `Landed:` stamped; INDEX row filled additively; branch squashed
- [ ] Plan-final PR opened; CI + `gh-pr-review` clean; STOP at merge-ready (maintainer merges)
- [ ] After merge: `plan-tag-on-merge.sh` verified the merge, asserted version, pushed the tag ref; land-time cutover ran non-blocking
- [ ] `plans/INDEX.md` row shows the concrete `0.3.12` tag URL

---
