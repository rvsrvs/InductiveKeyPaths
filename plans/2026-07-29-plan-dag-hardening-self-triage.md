# Plan-DAG hardening & self-triage

> **Release:** patch
> **Landed:** _assigned at land_

---

## Overview

The `2026-07-28-plans-as-a-git-bug-backed-crdt-dag` plan (landed `0.3.9`) built the full
script spine for tracking plans/phases as a git-bug-backed CRDT DAG — but landed **spine-only**:
the live migration never ran, so the git-bug store holds **zero** `kind:plan` bugs and every
resolver falls through the reversible header-fallback path (`plan-resolve.sh` → `SOURCE=file`).
The apparatus is, in effect, built but un-ignited. This plan **hardens and ignites** it: it
routes all store access through one shared lock, runs the live import as a round-trip-gated
cutover so the store actually populates at land, teaches `plan-implement` to capture and
self-triage its own stop-causes into prioritized bugs, and closes a cluster of smaller
reliability gaps surfaced during the `0.3.9` land (grammar-doc orphan, Dewey→date-slug boundary,
`run-linters.sh` empty-arg footgun).

This is a **tooling/meta plan**: it touches only `.claude/` scripts, skills, and markdown —
**no Swift library sources, no `Package.swift`**. It is itself tracked through the git-bug CRDT
DAG it hardens (dog-fooding the apparatus): after Phase 2's cutover ignites the store, this very
plan's tracking flips from `SOURCE=file` to `SOURCE=gitbug`.

Each work item traces to a bug filed during the `0.3.9` triage:

| Bug | Item |
|---|---|
| `591b43b` (lead) | Wire the live `plan-import` into a round-trip-gated cutover/land step so the store populates at land |
| `809dfaf` | Route ALL git-bug store access through a shared `with_store_lock` helper |
| `d9d2614` | Capture the phase agent's final handoff message into `plan-implement`'s STOPPED output |
| `af2bd3c` | Repoint `plan-implement.js` off the retired `.claude/progress` ledger (Discover skip + commit-verify gate) so date-slug plans stop false-STOPping every phase |
| `5eddbb1` | `plan-implement` auto-triages stop-causes into prioritized bugs |
| `bf87a3d` | Make `gitbug-plan-grammar.md` reachable from a SKILL |
| `5301f62` + `598fab7` | `plan-create` guard for the Dewey→date-slug boundary; track the dual-form-removal follow-on |
| `ea4be97` | Guard `run-linters.sh` against an empty-arg repo-wide `--fix` |

### Apparatus state — delivered vs. deferred

| | `0.3.9` end state | This plan's end state |
|---|---|---|
| Store lock | Only `plan-bug.sh` acquires `with_store_lock` (inline); read path unlocked | One shared sourced helper; **every** git-bug access routed through it |
| Live import | Implemented but never invoked; store empty of `kind:plan` bugs | Round-trip-gated cutover runs at land; store populated; `SOURCE=gitbug` |
| Stop-cause handling | `plan-implement` STOPPED drops the phase agent's handoff message | Handoff captured, then auto-triaged into a prioritized `kind:bug` |
| Grammar doc | `gitbug-plan-grammar.md` orphaned (no SKILL references it) | Reachable from a SKILL body |
| Dewey boundary | Documented but unenforced in `plan-create` | Guard warns/blocks on a Dewey label; dual-form-removal follow-on tracked |
| `run-linters.sh` | File-level empty-list guard already added (`c503e5e`); the `--fix` call site itself is unguarded and the caller zsh/`mapfile` footgun is undocumented in-runner | Belt-and-suspenders guard at the `--fix` call site + regression test + in-runner caller caveat |

### Unchanged behaviors

Explicit regression contract — these must behave identically after this plan:

- `plan-resolve.sh` MUST keep the reversible fallback: a not-yet-imported or Dewey label still
  routes `SOURCE=file`. Igniting the store adds `SOURCE=gitbug` for imported date-slug labels;
  it never removes the file fallback.
- `plan-project.sh` output stays byte-stable and idempotent (topological sort, lexical tie-break).
- Dewey labels still resolve everywhere (dual-form resolvers unchanged) — most importantly the
  `plan: Plan3.8` trailer on the immutable `0.3.8` tag.
- `plan-import.sh` stays additive and `--dry-run`-able; files are never moved or deleted.
- The `plan-bug.sh` write path and `with_gitbug_lock` write-retry keep their current semantics;
  only the lock's _definition site_ moves to a shared helper.
- Existing `bats` suites keep passing; the phase aggregator stays wired (161/161 baseline).

---

## Non-Goals

- No Swift library changes, no `Package.swift` dependency changes.
- Does NOT remove the Dewey dual-form resolver branch — that is the separate follow-on plan
  tracked by `598fab7`; this plan only enforces the boundary for _new_ plans and files the
  follow-on's entry-condition tracking.
- Does NOT redesign the git-bug label grammar or the DAG projection model; it hardens the
  existing `0.3.9` mechanism, not replaces it.
- Does NOT add a general workflow-testing harness for `plan-implement` (deferred; see bug
  `f38d50b`); stop-cause capture is scoped to the STOPPED handoff path only.
- Does NOT migrate historical `.claude/progress/*` ledgers (already retired in `0.3.9`).

---

## Risks & Mitigations

| Risk | Likelihood | Mitigation |
|---|---|---|
| Live import corrupts or double-creates plan-bugs (non-idempotent) | Med | Import is idempotent by `slug:<label>` upsert; gate cutover on `plan-import.sh round-trip` reporting OK for every plan; `--dry-run` first; whole step runs under `with_store_lock` |
| git-bug read path deadlocks under contention (the `0.3.9` D5 footgun) | Med | Phase 1 routes **all** access through one shared `with_store_lock` before the import runs; import depends on Phase 1 |
| Store ignition is irreversible / hard to roll back | Med | Import is additive (files stay in place); `SOURCE=file` fallback preserved, so a bad store can be ignored by not trusting `gitbug`; document the refs-global rollback trade (grammar §D5) |
| Cutover populates store in the worktree but not on `origin` at land | Med | Wire cutover into the land path (`gh-pr-merge`/`land-branch`) with a post-land verification that `git bug bug --format json \| jq` shows `kind:plan` non-empty; this is bug `591b43b`'s core assertion |
| Stop-cause auto-triage floods the store with low-value bugs | Low | Define a bounded `priority:` taxonomy; de-dup by stop-cause signature before filing; only file on a genuine STOP, not on clean completion |
| Dewey boundary guard breaks resolution of historical Dewey references | Low | Guard fires only in `plan-create` (authoring new plans); resolvers stay dual-form and untouched; `route-verify` fixtures assert historical Dewey still resolves |

---

## Global Constraints

Project-wide invariants every phase must respect (adapted for a tooling/meta plan):

- **No Swift or `Package.swift` changes** — this plan is `.claude/` scripts, skills, and markdown only.
- All scripts start with the brew bash-5 shebang `#!/opt/homebrew/bin/bash`; never `mapfile` in a raw Bash-tool call (CLAUDE.md hard rule).
- Every mutating array/`--fix`/`rm` command guards a non-empty list before expanding it.
- All git-bug store access runs under the single shared `with_store_lock` (this plan's Phase 1 makes that true globally).
- Mechanism belongs in scripts, judgment in agents (repeatable-process principle); routing decisions get `route-verify` fixtures.
- Changed scripts pass `shellcheck` + `shfmt` + their `bats` suite; changed skills pass `skill-review`; changed markdown passes `markdownlint`.
- Zero-warnings discipline applies to lint gates: a `shellcheck`/`markdownlint` violation is a failure.

---

## Phases at a Glance

| # | Title | Delivers |
|---|---|---|
| 0 | Housekeeping | Clean tree, orient from ledger, confirm `0.3.9` tag |
| 1 | Shared store-lock helper (`809dfaf`) | One sourced `with_store_lock`; all git-bug access routed through it |
| 2 | Live import cutover/land ignition (`591b43b`) | Round-trip-gated live import; store populated; `SOURCE=gitbug` provable |
| 3 | `plan-implement.js` STOP-path hardening (`af2bd3c`, `d9d2614`) | Retired-ledger repoint (Discover + commit-verify off `.claude/progress`) + phase agent's handoff surfaced in STOPPED output |
| 4 | Stop-cause self-triage (`5eddbb1`) | Auto-file prioritized `kind:bug` from stop-causes; `priority:` taxonomy |
| 5 | Grammar-doc reachability (`bf87a3d`) | `gitbug-plan-grammar.md` linked from a SKILL body |
| 6 | Dewey→date-slug boundary guard (`5301f62` + `598fab7`) | `plan-create` guard; dual-form-removal follow-on tracked |
| 7 | `run-linters.sh` empty-arg guard (`ea4be97`) | No repo-wide `--fix` when the file list is empty |
| 8 | Docs, PROJECT.md, CHANGELOG | PROJECT.md/skill updates, CHANGELOG, `/context-review` |
| 9 | Commit & Tag | Land-time computed patch tag (≥ `0.3.10`) via declared release kind |

---

## Decision Log

| ID | Decision | Context | Options considered | Outcome |
|---|---|---|---|---|
| D1 | Single shared `with_store_lock` helper | `0.3.9` only locked `plan-bug.sh`; read path can deadlock a concurrent write | (a) leave per-script inline locks; (b) one sourced helper every script uses | One sourced helper (`lib/gitbug-store-lock.sh`); every git-bug access routes through it |
| D2 | Store ignition is a round-trip-gated cutover at land | Store is empty; nothing runs the live import today | (a) manual one-off import; (b) automatic step in the land path gated by `round-trip` | Automatic, idempotent, gated cutover wired into the land path; additive & reversible |
| D3 | Stop-cause triage files bounded, de-duplicated `kind:bug`s | Auto-triage could flood the store | (a) file every stop; (b) bounded `priority:` taxonomy + signature de-dup | Bounded taxonomy + de-dup; file only on genuine STOP |
| D4 | Dewey boundary enforced at authoring, not resolution | Must not break historical Dewey references | (a) reject Dewey in resolvers; (b) guard only `plan-create` | Guard `plan-create` only; resolvers stay dual-form; `route-verify` pins historical resolution |

### D1 — Single shared `with_store_lock` helper

`0.3.9` fixed the `phase-status` deadlock (978bcd2) by wrapping `plan-bug.sh`'s mutations in an
inline `with_store_lock`, but `plan-project.sh` (read), `plan-resolve.sh` (read), and
`plan-import.sh` still touch the store outside that lock. Because git-bug's read path deadlocks
under contention (the `0.3.9` D5 finding), a concurrent projector read can still hang against a
`plan-bug.sh` write. This plan extracts the lock into one sourced helper —
`.claude/scripts/lib/gitbug-store-lock.sh` exposing `with_store_lock` over the repo-common lock
path — and routes **every** git-bug invocation through it. This is the keystone: the live import
(D2) depends on it.

### D2 — Store ignition is a round-trip-gated cutover at land

The truest dog-food of the CRDT DAG apparatus is to make the store actually populate. Today
nothing invokes `plan-import.sh import`, so the store stays empty and every tool falls through to
`SOURCE=file`. This plan wires an idempotent, `--dry-run`-able live import + `retro-label` into an
explicit cutover step gated on `plan-import.sh round-trip` reporting OK for every plan, wired into
the land path so the store populates at land. The whole step runs under the shared
`with_store_lock`. Post-run verification is executable: `git bug bug --format json | jq` shows
`kind:plan` bugs non-empty **and** `plan-resolve.sh <a-date-slug>` returns `SOURCE=gitbug`. The
import remains additive and reversible (files stay in place; `SOURCE=file` fallback preserved).

### D3 — Stop-cause triage files bounded, de-duplicated bugs

`plan-implement`'s STOPPED path currently drops the phase agent's final handoff message
(`d9d2614`) and does no triage. This plan first surfaces that handoff in the STOPPED output, then
auto-triages the stop-cause into a `kind:bug` carrying a bounded `priority:` label
(`priority:high|med|low`) chosen by the stop-cause class. To avoid flooding the store, bugs are
de-duplicated by a stop-cause signature and filed only on a genuine STOP (never on clean
completion). Capture (Phase 3) is a prerequisite for triage (Phase 4).

### D4 — Dewey boundary enforced at authoring, not resolution

Removing the Dewey dual-form resolver branch is a separate follow-on plan (`598fab7`) whose entry
condition is a clean grep sweep for live Dewey references. This plan does **not** touch the
resolvers — doing so would break the immutable `plan: Plan3.8` tag trailer. Instead it adds a
guard in `plan-create` that warns/blocks when a Dewey label is supplied for a _new_ plan
(`5301f62`), steering authors to date-slugs, and files/updates the dual-form-removal follow-on's
tracking. `route-verify` fixtures assert historical Dewey labels still resolve unchanged.

---

## Phase 0 — Housekeeping

### Goal

Confirm a clean tree on `wt/claude`, orient from the plan ledger, and verify the `0.3.9` tag is
the current max before starting work.

### Prerequisites

`0.3.9` (`2026-07-28-plans-as-a-git-bug-backed-crdt-dag`) landed and tagged.

### Steps

1. Run the worktree pre-flight (`enforce-worktree-branch.sh --preflight --rebase`); HALT if non-zero.
2. `git status` — confirm the working tree is clean (this plan file + INDEX row are the only additions).
3. Confirm the max tag: `git tag --sort=-v:refname | head -1` == `0.3.9`.
4. Orient: run `plan-project.sh ready` (or the file-checklist fallback) and confirm no other plan is in-progress on this branch.

### Checklist

- [x] Worktree pre-flight passed on `wt/claude`
- [x] Working tree clean apart from this plan's own files
- [x] Max tag is `0.3.9`
- [x] No other in-progress plan on this branch

---

## Phase 1 — Shared store-lock helper (`809dfaf`)

### Goal

Extract `with_store_lock` into a single sourced helper and route **every** git-bug store access
(read and write) through it.

### Interfaces

- **Consumes:** the inline `with_store_lock`/`with_gitbug_lock` in `plan-bug.sh`; the git-bug access in `plan-project.sh`, `plan-resolve.sh`, `plan-import.sh`.
- **Produces:** `.claude/scripts/lib/gitbug-store-lock.sh` exposing `with_store_lock` (and `with_gitbug_lock`); all five plan-tracking scripts sourcing it.

### Prerequisites

Phase 0 checklist all `[x]`.

### Steps

1. Create `.claude/scripts/lib/gitbug-store-lock.sh` (brew bash-5 shebang, sourceable) that
   defines `with_store_lock` over the repo-common lock (`${GITBUG_STORE_LOCK:-.git/plan-bug-store.lock}`)
   and the bounded-retry `with_gitbug_lock`.
2. Replace `plan-bug.sh`'s inline definitions with a `source` of the helper (behavior identical).
3. Wrap the git-bug read in `plan-project.sh` and `plan-resolve.sh`, and any direct git-bug call
   in `plan-import.sh`, in `with_store_lock`.
4. Add/extend `bats` coverage under `.claude/scripts/tests/` asserting concurrent read+write no
   longer deadlocks (or a serialization assertion if a true race harness is impractical).

### Checklist

- [x] `lib/gitbug-store-lock.sh` created; single definition of `with_store_lock`
- [x] All five plan-tracking scripts route git-bug access through the shared helper (grep: no second inline `flock` on the store)
- [x] `bats` suite (incl. the new concurrency assertion) passes; aggregator still wired
- [x] `shellcheck` clean on all changed scripts
- [x] `shfmt -d` reports no diff on changed scripts
- [x] `script-review` skill run on changed scripts; findings fixed

---

## Phase 2 — Live import cutover/land ignition (`591b43b`, lead)

### Goal

Wire the idempotent live `plan-import.sh import` + `retro-label` into a round-trip-gated cutover
step in the land path so the git-bug store actually populates with `kind:plan` bugs.

### Interfaces

- **Consumes:** the shared `with_store_lock` (Phase 1); `plan-import.sh import`/`retro-label`/`round-trip`; the land path (`gh-pr-merge`/`land-branch`/`plan-archive`).
- **Produces:** a cutover step that ignites the store; provable `SOURCE=gitbug` for imported date-slug labels.

### Prerequisites

Phase 1 checklist all `[x]` (the import must run under the shared lock).

### Steps

1. Dry-run first: `plan-import.sh import --dry-run` over `plans/*.md`; inspect the planned bugs.
2. Add a cutover step (idempotent, under `with_store_lock`) that runs `round-trip` as a gate and,
   only if it reports OK for every plan, runs the real `import` + `retro-label`.
3. Wire the cutover into the land path so ignition happens at land (this plan's own land is the
   first real ignition — the dog-food).
4. Run the real import in this worktree's store to ignite it now, then verify.

### Checklist

- [x] `plan-import.sh round-trip` reports OK for every plan (cutover gate)
- [x] Cutover step is idempotent (a second run is a no-op) and runs under `with_store_lock`
- [x] Cutover wired into the land path
- [x] Verified by — `git bug bug --format json | jq '[.[]|select(.labels[]?=="kind:plan")]|length'` is non-empty AND `plan-resolve.sh 2026-07-28-plans-as-a-git-bug-backed-crdt-dag` returns `SOURCE=gitbug`
- [x] `SOURCE=file` fallback still works for a Dewey label (`route-verify` / manual)
- [x] `shellcheck` + `shfmt` clean; `script-review` run on changed scripts

---

## Phase 3 — `plan-implement.js` STOP-path hardening: retired-ledger repoint + handoff capture (`af2bd3c`, `d9d2614`)

### Goal

Two coupled fixes to the `plan-implement` workflow's resume/STOP path:

1. **`af2bd3c` — retired-ledger repoint.** `plan-implement.js` still read/expected the retired
   `.claude/progress/<slug>.md` ledger at two sites — the Discover completed-phase read and the
   commit-verify gate — so it always saw zero completed phases (resume never skipped) and every
   phase false-STOPped at the commit-verify gate. Repoint both to the post-`0.3.9` `phase-ledger`
   trace: the plan file's per-phase checklist `[x]` marks for Discover (per-plan, committed;
   correct for `SOURCE=file` and, via the projection, `SOURCE=gitbug`), and "the `Phase N` commit
   landed + clean tree" for commit-verify.
2. **`d9d2614` — handoff capture.** Surface the phase agent's final handoff message in the STOPPED
   output instead of dropping it.

> **Fix 1 landed early (Phase 0 triage):** `af2bd3c` false-STOPped this plan's own Phase 0, so the
> Discover + commit-verify + STOPPED-finding repoint was landed as a triage hotfix during Phase 0
> to unblock the run (it is a prerequisite for the workflow to reach any later phase). When this
> phase runs, its `phase-implement` verifies that repoint is present and completes the handoff
> capture (Fix 2) + the verification fixtures below.

### Interfaces

- **Consumes:** the `plan-implement.js` Discover ledger read, commit-verify gate, and STOP-path emit; the phase agent's final message in that STOP path.
- **Produces:** Discover + commit-verify keyed to the plan-file checklist / phase commit (no `.claude/progress` dependency); a STOPPED output block that includes the captured handoff message.

### Prerequisites

Phase 0 checklist all `[x]` (independent of Phases 1–2).

### Steps

1. Confirm the `af2bd3c` repoint (Discover checklist read, commit-verify `Phase N` + clean-tree gate, STOPPED-finding `file` field) is present and no `.claude/progress` reference remains in `plan-implement.js`.
2. Locate where `plan-implement` (workflow `.js` and/or skill) emits its STOPPED report.
3. Thread the phase agent's final return text into the STOPPED output (labelled clearly).
4. Add `route-verify` fixtures (or workflow parse checks) asserting the STOP branch includes the handoff field AND that Discover treats a fully-`[x]` phase as complete (the `af2bd3c` regression).

### Checklist

- [x] `af2bd3c` repoint present: no `.claude/progress` reference in `plan-implement.js`; Discover uses the plan-file checklist; commit-verify gates on the `Phase N` commit + clean tree
- [x] Verified by — a `route-verify` fixture (or workflow parse check) asserts the STOP branch's output carries the phase agent's final handoff message
- [x] Verified by — a fixture/parse check asserts Discover marks a fully-`[x]` phase complete (skips it) and a not-fully-`[x]` phase incomplete
- [x] If a workflow `.js` changed: `node --check` passes (blocking parse gate)
- [x] `workflow-review` run on the changed workflow `.js` (unconditional code-review-category gate whenever a `.js` changes)
- [x] `shellcheck`/`shfmt` clean on any changed scripts
- [x] `skill-review` run if the `plan-implement` skill body changed

---

## Phase 4 — Stop-cause self-triage (`5eddbb1`)

### Goal

Have `plan-implement` auto-triage a genuine stop-cause into a prioritized, de-duplicated
`kind:bug`, using the captured handoff from Phase 3.

### Interfaces

- **Consumes:** the captured handoff (Phase 3); `plan-bug.sh`/`log-bug` bug-creation path under the shared lock (Phase 1).
- **Produces:** an auto-filed `kind:bug` with a `priority:high|med|low` label; a documented `priority:` taxonomy.

### Prerequisites

Phase 3 checklist all `[x]` (needs the handoff) and Phase 1 (bug creation under the shared lock).

### Steps

1. Define the `priority:` label taxonomy (`priority:high|med|low`) and the stop-cause → priority mapping.
2. On a genuine STOP (not clean completion), compute a stop-cause signature and, if no open bug
   matches it, file a `kind:bug` with the mapped priority and the captured handoff as context.
3. De-duplicate by signature; do not file on clean completion.
4. Add `route-verify` fixtures: STOP → files a bug; clean completion → files nothing; duplicate signature → no second bug.

### Checklist

- [x] `priority:` taxonomy defined and documented (grammar reference / skill)
- [x] STOP files exactly one prioritized `kind:bug`; clean completion files none
- [x] Duplicate stop-cause signature does not create a second bug
- [x] `route-verify` fixtures cover STOP / clean / duplicate branches
- [x] `node --check` on any changed workflow `.js`; `shellcheck`/`shfmt` clean on scripts
- [x] `workflow-review` run on the changed workflow `.js` (unconditional code-review-category gate whenever a `.js` changes)
- [x] `skill-review` run if the `plan-implement` skill body changed

---

## Phase 5 — Grammar-doc reachability (`bf87a3d`)

### Goal

Make `gitbug-plan-grammar.md` reachable from a SKILL body so it is no longer an orphan.

### Interfaces

- **Consumes:** `.claude/skills/plan-archive/references/gitbug-plan-grammar.md`; the `plan-archive` (owner) SKILL body.
- **Produces:** a cross-link from the `plan-archive` SKILL to the grammar reference.

### Prerequisites

Phase 0 checklist all `[x]`.

### Steps

1. Confirm ownership: `plan-archive` owns the grammar reference (per PROJECT.md Skill Configuration).
2. Add a cross-link from `plan-archive/SKILL.md` to `references/gitbug-plan-grammar.md` at the point where the cutover gate / rollback trade is explained.
3. Run `check-doc-links.sh` to confirm no dangling link is introduced.

### Checklist

- [x] `plan-archive/SKILL.md` references `references/gitbug-plan-grammar.md`
- [x] `check-doc-links.sh` passes (no dangling `*.md` link)
- [x] `markdownlint` clean on the changed markdown
- [x] `skill-review` run on `plan-archive`

---

## Phase 6 — Dewey→date-slug boundary guard (`5301f62` + `598fab7`)

### Goal

Add a `plan-create` guard steering new plans to date-slug labels, and track the dual-form-removal
follow-on plan.

### Interfaces

- **Consumes:** `plan-create`'s arg-parsing (`parse-args.sh`/`parse-plan-id.sh`); the dual-form resolvers (read-only, unchanged).
- **Produces:** a boundary guard in `plan-create`; a tracked follow-on entry for `598fab7`.

### Prerequisites

Phase 0 checklist all `[x]`.

### Steps

1. In `plan-create`'s arg path, detect a Dewey-form label for a _new_ plan and warn/block, steering to a date-slug.
2. Add a `route-verify` fixture: a date-slug is accepted; a Dewey input is rejected/warned; historical Dewey labels STILL resolve through the untouched resolvers.
3. File/update the `598fab7` follow-on tracking (its entry condition: a clean grep sweep for live Dewey references).

### Checklist

- [x] `plan-create` guard warns/blocks a Dewey label for a new plan
- [x] Resolvers untouched; historical Dewey resolution asserted by `route-verify`
- [x] Dual-form-removal follow-on (`598fab7`) tracked (bug updated or follow-on stub filed)
- [x] `shellcheck`/`shfmt` clean; `script-review` run on changed scripts
- [x] `skill-review` run on `plan-create`

---

## Phase 7 — `run-linters.sh` empty-arg guard (`ea4be97`)

### Goal

Guarantee `run-linters.sh` can never invoke a repo-wide `markdownlint --fix` from an empty file
list, close the caller-side footgun the bug names as root cause #1, and pin both with a
regression test.

> **Premise correction (from `/plan-review`):** the _file-level_ guard the original bug asked for
> already exists — `run-linters.sh` lines 38-41 (`if [[ ${#files[@]} -eq 0 ]]; then echo "No
> markdown files to lint."; exit 0; fi`, added in `c503e5e`, 2026-07-25, which predates the bug)
> fires on **both** the explicit-args and the staged-fallback paths _before_ the `--fix` call, so
> the corruption vector is already closed. This phase therefore does **not** re-add a redundant
> inner guard as a no-op. It closes the two residual gaps bug `ea4be97` actually names: (1) the
> caller-side zsh/`mapfile` footgun (root cause #1) — no committed caller carries it today, so the
> fix is to document the caveat in the runner itself as a durable in-place warning; and (2)
> belt-and-suspenders + regression coverage so a future refactor cannot silently reintroduce the
> vector. The existing `exit 0` on the no-staged-files path is deliberately **kept**: zero-args =
> lint the staged set is a documented, legitimate no-op mode; the bug's "exit 1 on zero args" was
> written before the file-level guard existed and conflated it with the dangerous empty-expansion
> case, which the guard now catches.

### Interfaces

- **Consumes:** `.claude/skills/markdown-review/scripts/run-linters.sh` (existing file-level guard, lines 38-41); its `tests/run-linters.bats`.
- **Produces:** a belt-and-suspenders `[[ ${#files[@]} -gt 0 ]]` guard at the `--fix` call site; a `bats` regression case pinning the empty-list behavior; an in-runner zsh/`mapfile` caller caveat cross-referencing the CLAUDE.md hard rule.

### Prerequisites

Phase 0 checklist all `[x]`.

### Steps

1. Confirm the existing file-level guard (lines 38-41) still fires on both the explicit-args and staged-fallback paths; do **not** duplicate it.
2. Add a belt-and-suspenders guard `[[ ${#files[@]} -gt 0 ]]` around the `markdownlint-cli2 --fix "${files[@]}"`/verify pair (and any peer mutating call) so a future edit that drops the early guard cannot reintroduce the repo-wide-glob `--fix`.
3. Document the zsh/`mapfile`-empty-array caller caveat in the runner's header comment, cross-referencing the CLAUDE.md hard rule (never `mapfile` in a raw Bash-tool call; use `while IFS= read -r`).
4. Add/extend `bats` cases in `tests/run-linters.bats`: an empty file list (both the no-args and the empty-expansion invocations) runs no `--fix` and exits 0 with the "No markdown files" message; a non-empty list still lints normally.

### Checklist

- [x] Existing file-level guard (lines 38-41) confirmed to fire on both paths; not duplicated
- [x] Belt-and-suspenders guard wraps the `--fix` call site so a future refactor cannot reintroduce the repo-wide-glob vector
- [x] zsh/`mapfile` caller caveat documented in the runner header (CLAUDE.md hard-rule cross-ref)
- [x] `bats` case covers empty-list (no `--fix`, exit 0) and non-empty-list (lints as before)
- [x] `shellcheck` clean; `shfmt -d` no diff
- [x] `script-review` run on `run-linters.sh`

---

## Phase 8 — Docs, PROJECT.md, CHANGELOG

> **Title note:** the plan template names the second-to-last phase "Exports, Docs, CHANGELOG".
> This is a tooling/meta plan with no Swift public-API exports, so the tooling-plan template
> permits the domain-appropriate rename — no "Exports" section applies. Not template drift.

### Goal

Update project documentation, the mechanism-script and skill-configuration tables, and record the
CHANGELOG entry.

### Prerequisites

Phase 7 checklist all `[x]`.

### Steps

1. Update `.claude/PROJECT.md`: note the shared `with_store_lock` helper, the live-import cutover, and the stop-cause self-triage in the Mechanism scripts / Skill Configuration tables.
2. Update any skill bodies changed by Phases 1–7 (`plan-implement`, `plan-archive`, `plan-create`, `markdown-review`) via `skill-creator` where descriptions change.
3. Run `/context-review`; resolve all Must-fix items (CLAUDE.md stays a ≤100-line map; skill descriptions WHEN-only).
4. Add a CHANGELOG entry per phase; update the Evolution progress table.
5. Update `plans/INDEX.md` row if needed (generated projection once the store is ignited).

### Checklist

- [x] PROJECT.md mechanism/skill tables reflect the shared lock, cutover, and self-triage
- [x] CLAUDE.md key-reference-documents overview table reviewed — N/A (no reference-doc set changed; no new API)
- [x] Stale skill references pruned from CLAUDE.md (none expected — confirmed; CLAUDE.md untouched this phase)
- [x] Changed skills updated; `skill-review` clean on every changed skill (`gh-pr-merge`, `plan-archive`, `plan-create` — signals clean)
- [x] `/context-review` run; all Must-fix items resolved (CLAUDE.md unchanged at 154 lines — the >100 finding is pre-existing bug `f4f3fc5`; descriptions stay WHEN-only)
- [x] CHANGELOG per-phase entries added; **both** the Evolution table AND the Evolution-series overall-progress table row advanced
- [x] "All new public symbols have doc comments" — N/A (no Swift / public API touched)
- [x] `markdownlint` clean; `check-doc-links.sh` passes; `shellcheck`/`shfmt`/`bats`/`script-review` green on any script touched this phase (no script touched — docs only)
- [x] `check-agents-claude-sync.sh` passes (if CLAUDE.md/AGENTS.md touched) — passes; neither file changed

---

## Phase 9 — Commit & Tag

### Goal

Land the plan with a land-time-computed patch version tag (≥ `0.3.10`) on the master merge commit.

### Prerequisites

Phase 8 checklist all `[x]`.

### Steps

1. `git status` — confirm the working tree is clean.
2. Land via `gh-pr-merge`: the concrete version is **computed at land** from origin's current max
   tag plus the declared `patch` bump (≥ `0.3.10` — do not hard-code, `0.3.9` is taken).
3. The land path runs the Phase 2 cutover (store ignition) and stamps the `> **Landed:** X.Y.Z`
   header line + the `plan: <label>` tag trailer.
4. Confirm the tag lands on the master merge commit and `plans/INDEX.md` reflects the version.

### Checklist

- [ ] Working tree clean
- [ ] Version computed at land (patch bump ≥ `0.3.10`); not hard-coded
- [ ] Tag on the master merge commit; `> **Landed:**` header + `plan:` tag trailer stamped
- [ ] Live-import cutover ran at land; store populated (`kind:plan` non-empty; `SOURCE=gitbug`)
- [ ] `plans/INDEX.md` Version column reflects the landed tag

---

## Open Questions

- **Ignition timing:** should the store ignite during Phase 2 implementation (in the worktree
  store, immediately dog-fooding this plan's own tracking), at this plan's land only, or both?
  The plan currently does both (Phase 2 step 4 ignites now; Phase 9 wires it into the land path).
  `/plan-review` should confirm this is the intended dog-food.
- **`priority:` taxonomy scope (D3):** is `high|med|low` sufficient, or should stop-cause bugs
  also carry a `type:` (e.g. `type:tooling`) to match the existing triage convention?
- **Cutover reversibility on `origin`:** if a land-time import produces a bad store, what is the
  operator's rollback (refs-global rollback trade, grammar §D5)? Confirm the documented path is
  adequate before relying on land-time ignition.
