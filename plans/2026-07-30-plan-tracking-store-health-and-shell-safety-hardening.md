# Plan 2026-07-30 — Plan-tracking store health and shell-safety hardening

> **Release:** patch
> **Landed:** 0.3.19

---

## Overview

This is a tooling/meta plan: it modifies the `.claude/` script, hook, skill, and workflow
infrastructure only — it touches no Swift and no library API. It fixes a cluster of
plan-tracking / git-bug store-health defects surfaced during a triage sweep on 2026-07-30
(after the store-flock-scoping fix landed as PR #75), plus a standing shell-safety hazard, and
closes out two stale high-priority STOP bugs.

The triage found the git-bug plan store is behaving as a **landed-plan archive**, not the live
coordination layer the CRDT-DAG design intended, and that its query surface is unreliable. All
figures below are snapshots **as of the 2026-07-30 triage** — motivating observations, not
acceptance criteria (the store grows continuously; Phase 2 Step 4 recounts empirically at
execution time):

- **No completed plan is ever marked closed.** Of 33 `kind:plan` bugs, **0** are `closed`; 32
  carry a `landed:<X.Y.Z>` label yet remain `open`. Every "what's outstanding" query is wrong
  (bug `8001ee5`).
- **The bleve index is stale/incomplete.** `git bug ls` surfaces only **3 of 135** bugs and
  `--format json` fails on ~19, while per-ref `git bug bug show` and `refs/bugs/*` enumeration
  work fine — so triage had to read refs directly (bug filed in Phase 1).
- **Live per-phase DAG tracking is dormant.** `plan-import.sh` runs only at land (from
  `plan-cutover.sh`), so every in-progress plan resolves `SOURCE=file` and `phase-ledger`'s
  per-phase git-bug flip (gated on `SOURCE==gitbug`) never fires (bug `e636deb`).

**Delineation is the through-line.** Plans and bugs share one git-bug store, distinguished only
by the `kind:plan` / `kind:bug` discriminator label. Today that distinction is not enforced at
the view layer: completed plans are never `closed`, and any "list the bugs" query surfaces the
33 `kind:plan` bugs intermixed with real defects. This plan makes the two **disjoint views** the
invariant — every list is kind-scoped, a completed plan is `closed`, and **a plan item never
appears in a bug view** (and vice versa). Closing landed plans (`8001ee5`) and the kind-scoped
enumeration (Phase 2) are the two halves of that one guarantee.

Alongside these, a recurring shell-safety hazard is made enforceable: the Claude `Bash` tool
runs raw commands in **zsh**, not the brew bash-5 every script assumes, which silently
mis-runs bash-isms (`mapfile` absent → empty arrays → repo-wide `--fix`/`rm`; read-only `status`/
`path` vars abort loops) — bug `4f22e63`, a recurrence of the class first seen in `ea4be97`.

### Delivered vs. deferred

| | Before this plan | After this plan |
|---|---|---|
| Plan/bug delineation | one store; "list bugs" shows 33 `kind:plan` bugs intermixed with defects | disjoint kind-scoped views; a plan never appears in a bug listing (D6) |
| Landed plan closure | `landed:` stamped, status stays `open` (0/33 closed) | one-shot idempotent back-fill closes all landed plans; land-path close hardened; `landed ⇒ closed` invariant asserted |
| Store query surface | `git bug ls` returns 3/135; json fails on ~19 | ref-based enumeration fallback the plan-tracking scripts use when the index is stale; the upstream limitation documented |
| Live in-progress DAG | import at land only; every in-progress plan `SOURCE=file` | plan imported at review-approval (idempotent per slug) → `SOURCE=gitbug` → per-phase flip activates; reversible `SOURCE=file` fallback intact |
| Shell safety | CLAUDE.md prose only ("don't use `mapfile` in raw calls") | a `PreToolUse` guard that denies zsh-hazardous raw commands, with bats coverage |
| Stale STOP bugs | `98cfbf0`, `d817662` open, untracked plan | triaged and closed (superseded or won't-fix) |
| Swift library | shipped | **unchanged** |

> The canonical Lens/Prism/Traversal rows of the plan-template Delivered-vs-deferred table are
> intentionally absent: this is a meta/tooling plan with no optic-API deliverables. The Decision
> Log (D1–D6) stands in for a titled "Architectural Notes" section, per the plan-create
> convention for tooling plans.

### Already fixed — out of scope

The two other high-priority plan-implement bugs found in triage — `d9d2614` (capture the phase
agent's final handoff) and `5eddbb1` (auto-triage stop-causes into prioritized, de-duplicated
bugs) — were **already implemented** in plan `2026-07-29-plan-dag-hardening-self-triage`
(landed 0.3.10): `plan-implement.js` `stopWithTriage()` + `plan-stop-triage.sh`,
`plan-stop-triage.bats` 11/11 green. They were verified and **closed during the 2026-07-30
triage**. This plan does not touch them.

### Unchanged behaviors

Explicit regression contract — must be identical after this plan:

- All `Sources/`, `Package.swift`, and every `.swift` file — byte-for-byte unchanged; the
  package still builds with zero warnings.
- The single shared definitions of `with_store_lock` / `with_gitbug_lock`
  (`.claude/scripts/lib/gitbug-store-lock.sh`) are unchanged, and the PR #75 lock-scoping
  invariant holds: no store flock is ever held across arg validation, network work, or any
  slow operation.
- The reversible `SOURCE=file` fallback still resolves and drives plan/phase skills for any
  plan not present in git-bug; a Dewey label still resolves `SOURCE=file`.
- Every existing plan-tracking bats suite (`plan-bug`, `plan-import`, `plan-cutover`,
  `plan-project`, `plan-resolve`, `plan-store-lock`, `plan-concurrency`, `plan-stop-triage`)
  still passes.

---

## Global Constraints

- **All scripting code is bash** — every deterministic mechanism script under `.claude/scripts/`
  or any skill's `scripts/` dir is a bash `.sh` file with the `#!/opt/homebrew/bin/bash`
  shebang. No Python/Node/Ruby for mechanism. Workflow `.js` files are the Workflow tool's
  surface (not mechanism scripting) and remain the sole exception.
- **Shell scripts** pass `shellcheck -x` with zero findings and are formatted with
  `shfmt -i 4 -ci`.
- **bats** suites for every new or changed script pass; new suites wire into
  `.claude/scripts/tests/run-tests.sh`.
- **All git-bug store access** goes through the shared `with_store_lock` / `with_gitbug_lock`
  helpers, and honors the PR #75 rule: **validate first, grab the flock, perform the pre-planned
  store writes, release — never bracket validation, a network round trip, or any slow work.**
- **git-bug 0.10.1 write-deadlock** is a known upstream hazard; every multi-write store
  operation added here must be chunkable (one write per process), timeout-guarded, and
  idempotent so a wedged write can be retried/resumed, never leaving a half-applied state.
- **No Swift changes** — do not edit `Sources/`, `Package.swift`, or any `.swift` file.
- **Worktree discipline** — `enforce-worktree-branch.sh --preflight --rebase` before any work;
  resolve `.claude/` paths via `git rev-parse --show-toplevel`; stay on the worktree's assigned
  branch (`wt/slot4` for this worktree); never switch/rebase/detach to route around the branch
  lock.
- **Code-review gate for bash/markdown/JS-only phases** — every phase touches only bash,
  markdown, hooks, and workflow `.js`, so `/script-review` (changed scripts) + `/markdown-review`
  (changed markdown) + `node --check` & `/workflow-review` (changed workflow `.js`) is the
  intentional review gate; the absence of a Swift `/code-review` line is by design.

---

## Phases at a Glance

| # | Title | Delivers | Bugs |
|---|---|---|---|
| 0 | Housekeeping | Clean tree, tag check, file the bleve-index bug, acknowledge done/closed bugs, record gates | — |
| 1 | Landed ⇒ closed | Idempotent back-fill close of landed plans + land-path close hardening + invariant test (delineation half 1) | `8001ee5` |
| 2 | Enumeration + delineation | Kind-scoped ref-based enumeration (bug view excludes plans); documented index limitation (delineation half 2) | index bug (Phase 0), `D6` |
| 3 | Live in-progress DAG import | Import a plan at review-approval → `SOURCE=gitbug` → per-phase flip activates | `e636deb` |
| 4 | Shell-safety guard | `PreToolUse` hook denying zsh-hazardous raw commands; CLAUDE.md rule enforceable | `4f22e63` |
| 5 | STOP-bug triage | Triage + close the two coding-standards-split STOP bugs (no reimplementation) | `98cfbf0`, `d817662` |
| 6 | Exports, Docs, CHANGELOG | CLAUDE.md/PROJECT.md updates, CHANGELOG, `/context-review`, skill-graph refresh | — |
| 7 | Commit & Tag | `patch` annotated tag (version computed at land) | — |

---

## Decision Log

| ID | Decision | Context | Options considered | Outcome |
|---|---|---|---|---|
| D1 | `8001ee5` fixed by a one-shot idempotent back-fill + land-path hardening | 32 historical landed plans never closed; land path may also be unreliable under the write-deadlock | (a) back-fill only; (b) harden land only; (c) both | Both — a reusable `plan-bug-backfill-close.sh` closes historical landed plans, and `cmd_land`'s close gains chunk/timeout/resume so it persists |
| D2 | `e636deb` import hook attaches at **plan-review approval**, not plan-create | A plan must be real before it enters the live DAG; importing every draft would pollute the store with abandoned drafts | (a) plan-create; (b) plan-review approval; (c) first phase-implement | plan-review approval (recommended); revisit in `/plan-review` (OQ1) |
| D3 | The bleve-index breakage gets a ref-based enumeration **fallback**, not a git-bug patch | `git bug ls` is unreliable (3/135); git-bug 0.10.1 is upstream | (a) patch git-bug; (b) rebuild-only; (c) ref-based fallback + document | Ref-based fallback used by the plan-tracking scripts; an advisory rebuild attempt; the limitation documented |
| D4 | `4f22e63` fixed by a **blocking** `PreToolUse` deny-guard for a bounded hazardous-construct set | The tool's shell is zsh and cannot be changed from inside the repo | (a) prose only; (b) re-exec wrapper (impossible); (c) deny-guard | Narrow deny-guard hook (`mapfile`/`readarray`, `status=`/`path=` assignment, unguarded array-into-`--fix`/`rm`), fail-closed with a remedy message |
| D5 | `98cfbf0` / `d817662` resolved by **triage + close**, not reimplementation | STOP markers of an untracked plan with no file/INDEX row/branch | (a) reimplement; (b) triage + close | Triage: confirm the coding-standards-split plan's status, then close as superseded or won't-fix |
| D6 | `kind:plan` and `kind:bug` are **disjoint views**; a plan never appears in a bug listing | One store holds both, distinguished only by the discriminator label; today "list bugs" shows plans too | (a) separate stores; (b) kind-scoped views + closed-when-done | Kind-scoped enumeration (Phase 2) is the only sanctioned list path; every plan carries exactly one of `kind:plan`/`kind:bug`; completed plans are `closed` (Phase 1) |

### D1 — Back-fill plus land-path hardening

The `landed:` labels on the 32 historical plans were back-stamped by the import/retrofit path
(`plan-import.sh` stamps `kind:plan` + `landed:` but never sets status; `plan-cutover.sh`
imports at land with all phases already complete). Nothing ever closes them, and the live
`cmd_land` close (`plan-bug.sh:284`) can silently fail if it hits the git-bug 0.10.1
write-deadlock (exit 124 leaves the `landed:` label but the status `open`). The fix is both: a
reusable `plan-bug-backfill-close.sh` that closes every `kind:plan` bug carrying a `landed:`
label (idempotent, chunkable, timeout-guarded), and a hardening of `cmd_land`'s close along
the same chunk/timeout/resume lines so future lands actually persist the close.

### D2 — Import at review-approval

`plan-import.sh import` is already idempotent per slug, so an early import at review-approval
composes with the later `plan-cutover.sh` round-trip at land (a second import is a no-op; the
round-trip still gates archive). Attaching at review-approval (rather than plan-create) means a
plan enters the live DAG only once it is approved to implement — drafts that are abandoned in
review never pollute the store. plan-create remains file-only. This is the recommended landing
point; `/plan-review` confirms it (OQ1) before Phase 3 implements.

### D3 — Ref-based enumeration fallback

`git bug ls` (bleve) is the only fast list view, but it is unreliable here (returns 3/135;
`--format json` times out on ~19 bugs) and there is no repair script. Rather than depend on a
patched git-bug, Phase 2 adds a small `plan-bug-enumerate.sh` that lists bug ids straight from
`refs/bugs/*` and reads each under the store lock, giving the plan-tracking scripts a reliable
enumeration path when the index is stale. An advisory cache-rebuild attempt is included, but the
fallback is the contract. The git-bug 0.10.1 limitation is documented in the grammar reference.

### D4 — Blocking deny-guard for zsh hazards

The Claude `Bash` tool executes in zsh and its shell cannot be changed from inside the repo, so
the only enforcement point is a `PreToolUse` hook. It denies a **narrow, high-signal** set of
zsh-hazardous constructs in raw commands — `mapfile`/`readarray` (absent in zsh → silent empty
array), assignment to the read-only `status`/`path` specials, and an unguarded array expansion
piped into a mutating command (`--fix`, `rm`, `--restore`) — and returns a deny decision whose
message points at the remedy (put the logic in a `#!/opt/homebrew/bin/bash` script, or wrap in
`/opt/homebrew/bin/bash -c`). It is fail-closed but bounded, to keep false-positives rare; bats
fixtures pin both the allow and deny sets.

### D6 — Plans and bugs are disjoint views

The store keeps one namespace with a `kind:plan` / `kind:bug` discriminator (D3 of the CRDT-DAG
plan). Nothing today enforces that split at the view layer: `git bug ls` returns both, and
because completed plans are never `closed`, an "open items" query is dominated by finished
plans. This plan makes the split an invariant with two mechanisms, not one: (1) every completed
plan is `closed` (Phase 1), so it drops out of any open view; and (2) the only sanctioned list
path is the kind-scoped `plan-bug-enumerate.sh --kind plan|bug` (Phase 2), so a bug listing is
`kind:bug`-only and a plan listing is `kind:plan`-only — **a plan can never show up as a bug**.
Every bug must carry exactly one discriminator; a kindless or dual-kind bug is a delineation
violation the enumeration flags. The bare `git bug ls` bug-view callers (`plan-implement`,
`phase-implement`, `git-worktree`, `plan-create`) are repointed at the kind-scoped path.

### D5 — Triage, don't reimplement

`98cfbf0` (Phase 12) and `d817662` (Phase 6) are plan-implement STOP markers auto-filed by
`plan-stop-triage.sh` for a plan `2026-07-30-coding-standards-split` that has no plan file, no
INDEX row, and no branch in this clone. They are symptoms, not defects to fix. Phase 5 confirms
whether that work is being resumed elsewhere (then these are superseded/duplicate) or abandoned
(then won't-fix) and closes them with the reason; it HALTs for maintainer input rather than
guessing (OQ4).

---

## Phase 0 — Housekeeping

### Goal

Confirm a clean tree, confirm the current max tag as the tagging base, file the bleve-index bug
(the one store-health item not yet tracked), acknowledge the already-closed/done bugs, and
record the review gate for this plan.

### Prerequisites

None (entry phase).

### Steps

1. Run `enforce-worktree-branch.sh --preflight --rebase`; confirm `wt/slot4` is on-branch and
   rebased onto `origin/master`. Run `git status` — working tree clean except this plan file.
2. Run `git tag --list '0.3.*' | sort -V | tail -1` — record the current max tag as the base the
   `patch` bump computes from at land (do **not** hard-code the version here).
3. File the git-bug store bleve-index bug via `/log-bug` (labels `kind:bug`, `priority:high`):
   "`git bug ls` surfaces only 3 of 135 bugs; `--format json` fails on ~19; per-ref `show`
   and `refs/bugs/*` work." Record its id in this plan's Open Questions as the Phase 2 anchor.
4. Acknowledge in the ledger that `d9d2614` and `5eddbb1` are **already implemented (0.3.10) and
   closed** — out of scope — and that `8001ee5`, `e636deb`, `4f22e63`, `98cfbf0`, `d817662` are
   the in-scope set.
5. Note that all phases use `/script-review` + `/markdown-review` + `node --check` /
   `/workflow-review` as the review gate (no Swift `/code-review`).

### Checklist

- [x] `enforce-worktree-branch.sh --preflight --rebase` green; working tree clean except this plan file
- [x] Current max `0.3.*` tag recorded as the land-time bump base
- [x] Bleve-index bug filed (`kind:bug`, `priority:high`); id recorded in Open Questions
- [x] Done/closed bugs (`d9d2614`, `5eddbb1`) and in-scope set acknowledged in the ledger
- [x] Ledger records the bash/markdown/JS review gate for this plan

---

## Phase 1 — Landed ⇒ closed (bug `8001ee5`)

### Goal

Close every completed/landed plan-bug and make future lands actually persist their close, so the
store stops reporting finished plans as open.

### Interfaces

- **Consumes:** `.claude/scripts/plan-bug.sh` (`land` / `cmd_land`, line ~284);
  `.claude/scripts/lib/gitbug-store-lock.sh`; the `kind:plan` + `landed:` label grammar
  (`plan-labels.sh`).
- **Produces:** `.claude/scripts/plan-bug-backfill-close.sh` (new); a hardened
  `cmd_land` close; `plan-bug-backfill-close.bats` (new) + a `landed ⇒ closed` invariant
  assertion; the 32 historical landed plans closed in the store.

### Prerequisites

Phase 0 checklist all `[x]`.

### Steps

1. Write `plan-bug-backfill-close.sh`: enumerate `kind:plan` bugs carrying a `landed:` label
   (use the Phase 2 ref-based enumeration once it exists, or a direct ref scan here and refactor
   in Phase 2), and for each open one run `git bug bug status close` under `with_store_lock`. It
   must be **idempotent** (skip already-closed), **chunked** (one close per process invocation),
   and **timeout-guarded** with a resume note on a wedged write (git-bug 0.10.1). Print
   `CLOSED=<id>` / `SKIP=<id>` per bug and a summary.
2. Harden `cmd_land`'s `git bug bug status close` along the same chunk/timeout/resume lines
   so a future land persists the close (a wedged close must be retryable, never leaving
   `landed:`-but-open). Keep it inside the existing `with_store_lock cmd_land` scope (PR #75
   invariant — no network, no validation under the lock).
3. Add a `landed ⇒ closed` invariant check to `plan-project.sh`/`plan-resolve.sh` (or a small
   `plan-bug-verify.sh` reused by their bats): any `kind:plan` bug with a `landed:` label must be
   `closed`.
4. Run the back-fill against the store to close the 32 historical landed plans; verify
   `0` landed-but-open remain.
5. Write `plan-bug-backfill-close.bats` (hermetic repo fixture, `git` push/fetch shimmed, per the
   existing `plan-bug.bats` pattern): idempotent re-run is a no-op; a landed-open bug is closed; a
   non-landed open plan is left open; the invariant assertion passes after back-fill and fails on a
   seeded landed-but-open bug.

### Checklist

- [x] `plan-bug-backfill-close.sh` created; idempotent, chunked, timeout-guarded; store access via `with_store_lock` only
- [x] `cmd_land` close hardened (chunk/timeout/resume); PR #75 lock-scoping invariant preserved
- [x] `landed ⇒ closed` invariant asserted in the read-path/verify script + its bats
- [x] Back-fill run; `0` landed-but-open `kind:plan` bugs remain (verified)
- [x] Delineation half 1 confirmed: no completed plan appears in an open-items view (all landed plans `closed`)
- [x] `plan-bug-backfill-close.bats` passes; wired into `run-tests.sh`
- [x] `shellcheck -x` + `shfmt -i 4 -ci` clean on all changed scripts
- [x] `/script-review` run on changed scripts; findings fixed

---

## Phase 2 — Store enumeration resilience + plan/bug delineation (bleve-index breakage; D6)

### Goal

Give the plan-tracking scripts a reliable, **kind-scoped** way to enumerate the store when the
bleve index is stale/incomplete — so a bug listing shows only `kind:bug` and a plan listing only
`kind:plan` (D6) — and document the git-bug 0.10.1 limitation.

### Interfaces

- **Consumes:** `refs/bugs/*`; `git bug bug show <id>`; `with_store_lock`; the grammar reference
  `plan-archive/references/gitbug-plan-grammar.md`.
- **Produces:** `.claude/scripts/plan-bug-enumerate.sh` (new) listing bug ids/status/labels from
  refs; the plan-tracking readers (`plan-resolve.sh`, `plan-project.sh`, `plan-bug-backfill-close.sh`)
  switched to it where they currently enumerate via `git bug bug --format json` (which the stale
  index breaks); `plan-bug-enumerate.bats` (new);
  a documented note on the index limitation + advisory rebuild.

### Prerequisites

Phase 1 checklist all `[x]`.

### Steps

1. Write `plan-bug-enumerate.sh`: list distinct bug ids from `refs/bugs/*`, optionally read each
   (`git bug bug show`, plain format for status/title; JSON only where it succeeds) under
   `with_store_lock`, and emit a stable TSV (`id`, `status`, `labels`, `title`). Support a
   `--kind plan|bug` filter and a `--label <k>` filter. This is the reliable fallback the index
   cannot provide.
2. Make `--kind plan|bug` the **delineation contract** (D6): a `--kind bug` listing excludes
   every `kind:plan` bug and vice versa; a bug that carries neither discriminator, or both, is
   emitted to a `--strict` warning channel as a delineation violation (so kindless/dual-kind
   bugs are surfaced, not silently mis-filed).
3. Repoint the bare `git bug ls` bug-view callers — `plan-implement/SKILL.md` (lines 60, 224),
   `phase-implement/SKILL.md:75`, `git-worktree/SKILL.md:121`, and `plan-create/SKILL.md`
   (lines 57, 84) — at `plan-bug-enumerate.sh --kind bug`, so no operator-facing bug listing ever
   shows a plan item. (`log-bug/SKILL.md:60` only documents `git bug ls` as an erroring form — it
   is not a caller and is left unchanged.) Keep the fast `ls` path only where its result is
   verified complete and kind-scoped.
4. Investigate an index rebuild (removing `$GIT_COMMON_DIR/git-bug/cache` + a serialized
   re-`ls`); record empirically whether it recovers all 135 bugs or whether the incompleteness is
   an upstream 0.10.1 limitation. Document the finding, the fallback contract, and the
   plan/bug delineation rule in `gitbug-plan-grammar.md`.
5. Write `plan-bug-enumerate.bats`: enumerates all seeded bugs from refs even when `ls`
   under-reports; `--kind bug` excludes seeded `kind:plan` bugs (and vice versa); a seeded
   kindless bug is flagged under `--strict`; runs under the store lock without deadlock.

### Checklist

- [x] `plan-bug-enumerate.sh` created; reads `refs/bugs/*`, filters by kind/label, store access via `with_store_lock`
- [x] `--kind` is the delineation contract: bug view excludes `kind:plan` (and vice versa); kindless/dual-kind flagged under `--strict`
- [x] Bare `git bug ls` bug-view callers (`plan-implement`, `phase-implement`, `git-worktree`, `plan-create`) repointed at `--kind bug`; no bug view shows a plan
- [x] Index-rebuild finding + fallback + delineation rule documented in `gitbug-plan-grammar.md`
- [x] `plan-bug-enumerate.bats` passes (incl. kind-exclusion + kindless-flag cases); wired into `run-tests.sh`
- [x] `/skill-review` run on the repointed skills (`plan-implement`, `phase-implement`, `git-worktree`, `plan-create`); findings fixed
- [x] `shellcheck -x` + `shfmt -i 4 -ci` clean; `/script-review` run; `/markdown-review` on the grammar doc

---

## Phase 3 — Live in-progress DAG import (bug `e636deb`)

### Goal

Import an approved plan into git-bug at review time so in-progress plans resolve `SOURCE=gitbug`
and `phase-ledger`'s existing per-phase flip activates — making the store the live coordination
layer, not just a landed-plan archive.

### Interfaces

- **Consumes:** `plan-import.sh import` (idempotent per slug); `plan-resolve.sh` (SOURCE /
  `PLAN_BUG_ID`); `phase-ledger` SKILL.md (SOURCE-gated flip, ~L42); `plan-review` skill;
  `plan-index.sh` (INDEX projection).
- **Produces:** a review-approval import hook (in `plan-review`); INDEX projection coherent for
  unlanded (version-pending) imported plans; the reversible `SOURCE=file` fallback preserved;
  updated `plan-import.bats` / `plan-resolve.bats` coverage for an early-imported in-progress plan.

### Prerequisites

Phase 2 checklist all `[x]` (enumeration fallback available for coherence checks). OQ1 resolved
by `/plan-review` (import hook location confirmed as review-approval per D2).

### Steps

1. Add a review-approval step to the `plan-review` skill's **`SKILL.md` post-verdict prose**
   (the "On workflow completion" / `COMPLETE` commit routing, not the `.claude/workflows/plan-review.js`
   review logic) that runs `plan-import.sh import` for the approved plan (idempotent per slug), so
   the plan becomes a `kind:plan` bug with per-phase nodes at `not-started`, and resolves
   `SOURCE=gitbug` thereafter.
2. Confirm `phase-ledger`'s `SOURCE==gitbug` branch now fires for the imported in-progress plan
   (per-phase `phase-status` flip + re-projection), and the `SOURCE=file` else-branch remains the
   reversible fallback for any not-yet-imported/Dewey plan.
3. Keep the INDEX projection coherent for an unlanded imported plan: version stays
   `— (pending)` / release-kind row, no premature `landed:`; the later `plan-cutover.sh`
   round-trip at land still composes (second import is a no-op).
4. Extend `plan-import.bats` / `plan-resolve.bats`: an early-imported in-progress plan resolves
   `SOURCE=gitbug` with an empty `landed:`; a phase flip persists; INDEX row stays pending;
   re-import is a no-op.

### Checklist

- [x] Review-approval import hook added to `plan-review`; idempotent per slug
- [x] In-progress imported plan resolves `SOURCE=gitbug`; `phase-ledger` per-phase flip fires
- [x] `SOURCE=file` fallback still resolves for non-imported/Dewey plans (regression contract)
- [x] INDEX projection coherent for unlanded imported plans; land-time cutover round-trip still composes
- [x] `plan-import.bats` / `plan-resolve.bats` extended and passing
- [x] `/skill-review` run on the changed `plan-review` skill; findings fixed
- [x] `shellcheck -x` + `shfmt -i 4 -ci` clean; `/script-review` + `/markdown-review` run

---

## Phase 4 — Shell-safety guard (bug `4f22e63`)

### Goal

Make "never run under zsh, only brew bash-5" enforceable: a `PreToolUse` hook that denies raw
`Bash` commands containing zsh-hazardous constructs, with a remedy message.

### Interfaces

- **Consumes:** `.claude/settings.json` (`hooks.PreToolUse[].matcher == "Bash"`); the existing
  hook pattern (`block-raw-build.sh`, `block-master-push.sh`); CLAUDE.md Bash-5 block; bug
  `ea4be97` (the run-linters empty-array corruption precedent).
- **Produces:** `.claude/hooks/block-zsh-hazards.sh` (new); its registration in `settings.json`;
  `.claude/scripts/tests/block-zsh-hazards.bats` (new); a CLAUDE.md cross-reference from the
  Bash-5 block to the enforcing hook.

### Prerequisites

Phase 3 checklist all `[x]`.

### Steps

1. Write `block-zsh-hazards.sh`: read the `PreToolUse` stdin JSON, extract `.tool_input.command`
   (via `jq`), and emit a `permissionDecision: "deny"` with a remedy message when the command
   contains a bounded hazardous set: `mapfile`/`readarray`; assignment to the read-only
   specials (`status=`, `path=`); an array expansion (`"${arr[@]}"`) piped/adjacent to a mutating
   command (`--fix`, `rm`, `--restore`). Otherwise exit 0 (allow). Mirror `block-raw-build.sh`'s
   decision-JSON shape exactly.
2. Register it in `settings.json` under the `Bash` `PreToolUse` matcher, appended after the
   existing guards.
3. Add a one-line cross-reference in CLAUDE.md's Bash-5 block pointing at the enforcing hook (the
   prose rule stays; it now names its enforcement).
4. Write `block-zsh-hazards.bats`: deny fixtures (`mapfile -t A < f`; `status=$(…)`;
   `markdownlint --fix "${files[@]}"` with no prior non-empty guard) and allow fixtures (a plain
   `git status`; a single `#!/opt/homebrew/bin/bash` script invocation; a guarded
   `[[ ${#a[@]} -gt 0 ]] && rm "${a[@]}"`). Assert deny returns the decision JSON and allow exits 0.

### Checklist

- [x] `block-zsh-hazards.sh` created; denies the bounded hazard set; allow-path exits 0; decision JSON matches the existing hook shape
- [x] Registered in `settings.json` under the `Bash` `PreToolUse` matcher
- [x] CLAUDE.md Bash-5 block cross-references the enforcing hook (prose unchanged otherwise)
- [x] `block-zsh-hazards.bats` passes (allow + deny fixtures); wired into `run-tests.sh`
- [x] `shellcheck -x` + `shfmt -i 4 -ci` clean; `/script-review` + `/markdown-review` run

---

## Phase 5 — STOP-bug triage (bugs `98cfbf0`, `d817662`)

### Goal

Resolve the two stale plan-implement STOP bugs for the untracked `2026-07-30-coding-standards-split`
plan by triaging their real status and closing them with a reason — no reimplementation.

### Interfaces

- **Consumes:** git-bug `98cfbf0`, `d817662`; `plans/INDEX.md`; `git branch -a`; any
  coding-standards-split work in sibling worktrees.
- **Produces:** a close (with comment) on both bugs, or a filed follow-up plan if the work is
  live and untracked.

### Prerequisites

Phase 4 checklist all `[x]`.

### Steps

1. Determine the status of `2026-07-30-coding-standards-split`: check `plans/` (no file was
   present at triage), `plans/INDEX.md` (no row), `git branch -a` / sibling worktrees, and the
   `standards-split`-labeled bug cluster (`b2ce1b4` … `e5624a2`, `4f5fade`) for whether the work
   is live elsewhere.
2. If the work is **live/untracked**: HALT and surface to the maintainer — the correct resolution
   is to create/register a real plan for it (out of scope for this plan); do not close blindly.
3. If the work is **abandoned/superseded**: close `98cfbf0` and `d817662` with a comment stating
   the reason and cross-referencing the standards-split cluster.
4. Record the outcome in the ledger.

### Checklist

- [x] coding-standards-split status determined (live-elsewhere vs abandoned/superseded)
- [x] If live: maintainer surfaced, follow-up-plan recommendation recorded (bugs left open, not guessed closed) — N/A: abandoned/superseded path (landed 0.3.14)
- [x] If abandoned: `98cfbf0` + `d817662` closed with a reason comment; store close verified (Phase 1 close path)
- [x] Outcome recorded in the ledger

---

## Phase 6 — Exports, Docs, CHANGELOG

### Goal

Reflect the new tooling in the project docs and run the doc/skill gates.

### Interfaces

- **Consumes:** all prior phases' scripts/hooks/skills.
- **Produces:** updated `CLAUDE.md` (store-health + shell-safety notes, hook reference),
  `.claude/PROJECT.md` (new scripts/hooks registered), `CHANGELOG.md` (Added/Changed), a
  `skill-graph` refresh if any skill changed, and a `/context-review` pass.

### Prerequisites

Phases 1–5 checklists all `[x]`.

### Steps

1. Update `CLAUDE.md`: the plan-tracking store-health invariant (`landed ⇒ closed`), the
   enumeration fallback, the review-approval import, and the shell-safety hook — as lean map
   entries/pointers, not expanded prose (respect the context-review line ceiling; see bug
   `f4f3fc5`).
2. Register the new scripts/hooks in `.claude/PROJECT.md` (script inventory, hook list).
3. Add `CHANGELOG.md` entries (Added: back-fill/enumerate scripts, zsh-hazard hook; Changed:
   land-path close hardening, review-approval import), and advance the Evolution-series
   overall-progress table row (the sole plan-progress table a tooling/meta plan must advance;
   CHANGELOG.md heading ~L5218).
4. Refresh `skill-graph` if `plan-review`/`phase-ledger` skill wiring changed.
5. Run `/context-review` (CLAUDE.md / settings / hook drift audit) and fix findings.

### Checklist

- [x] CLAUDE.md updated as lean map entries; line-ceiling respected
- [x] Stale skill references pruned from CLAUDE.md (confirmed); changed skills (`plan-review`, `plan-implement`, `phase-implement`, `git-worktree`, `plan-create`) reflected in CLAUDE.md if needed
- [x] `.claude/PROJECT.md` registers the new scripts + hook
- [x] CHANGELOG.md Added/Changed entries present
- [x] CHANGELOG.md Evolution-series overall-progress table row advanced
- [x] N/A — "all new public symbols have doc comments": no `.swift`/public-API changes in this plan
- [x] N/A — "key reference documents in CLAUDE.md overview table updated": no reference-document set changed
- [x] `skill-graph` refreshed if skill wiring changed — N/A: skill wiring already landed in Phases 2–3; no new skill graph edge this phase
- [x] `markdownlint` clean; `check-doc-links.sh` passes; `check-agents-claude-sync.sh` passes
- [x] `/context-review` run; findings fixed; `/markdown-review` on all changed markdown

---

## Phase 7 — Commit & Tag

### Goal

Land the plan as a single `patch` release, with the concrete version computed at land.

### Prerequisites

Phases 0–6 checklists all `[x]`.

### Steps

1. Ensure the working tree is clean and all suites green (`run-tests.sh` aggregator; changed
   workflow `.js` pass `node --check`).
2. Follow the master-safe land model: commit as the bot, open a merge-ready PR, STOP for the
   maintainer to merge; after merge the bot pushes only the annotated tag ref.
3. The land-time tagger computes the concrete version from the current max tag + the declared
   `patch` bump and stamps `> **Landed:** X.Y.Z` here and the `plan:` trailer on the tag.

### Checklist

- [ ] All suites green; `node --check` on any changed workflow `.js`; working tree clean
- [ ] Merge-ready PR opened as the bot; maintainer merge awaited (never self-merge, never push master)
- [ ] After merge: annotated tag pushed by the bot; `> **Landed:**` stamped; INDEX row version filled

---

## Non-Goals

- **Not** upgrading, patching, or forking git-bug itself; the 0.10.1 write-deadlock and
  index-staleness are worked around (chunk/timeout/resume + ref-based enumeration), not fixed
  upstream.
- **Not** reimplementing `d9d2614` / `5eddbb1` — already shipped in 0.3.10 and closed.
- **Not** changing the store-lock helper definitions or the PR #75 lock-scoping invariant.
- **Not** changing the `SOURCE=file` fallback semantics — it stays a reversible fallback.
- **No** Swift, `Sources/`, or `Package.swift` changes.
- **Not** re-doing the coding-standards split (Phase 5 only triages/closes its STOP bugs).

## Risks & Mitigations

| Risk | What goes wrong | Recovery |
|---|---|---|
| R1 — write-deadlock during back-fill | Closing 32 bugs wedges a `git bug bug status close` (git-bug 0.10.1) | One-close-per-process + timeout + idempotent resume; re-run continues where it stopped; nothing half-applied |
| R2 — early import breaks INDEX coherence | An unlanded imported plan drifts the INDEX/projection | Gate the review-approval import behind the round-trip check; keep `SOURCE=file` fallback reversible; version stays pending until land |
| R3 — zsh guard false-positives | The deny-guard blocks a legitimate command | Keep the deny set narrow + high-signal; deny message states the remedy; bats pins allow fixtures; guard is append-only after existing hooks |
| R4 — coding-standards-split status unknown | Phase 5 can't tell live-vs-abandoned | HALT and ask the maintainer; leave bugs open with a recommendation rather than guessing a close |

## Open Questions

- **OQ1 — import hook location.** D2 recommends **plan-review approval**; alternatives are
  plan-create (imports drafts too) or first phase-implement (later). Resolve in `/plan-review`
  before Phase 3.
- **OQ2 — INDEX projection for unlanded imported plans.** How does the INDEX row represent an
  imported-but-unlanded plan (version pending) without drifting from the file projection? Settle
  the projection rule in Phase 3.
- **OQ3 — is the bleve index repairable on 0.10.1?** Phase 2 determines empirically whether a
  cache rebuild recovers all 135 bugs or the incompleteness is an upstream limitation; the
  ref-based fallback ships regardless.
- **OQ4 — coding-standards-split.** Is it being resumed elsewhere? Phase 5 needs maintainer input
  before closing `98cfbf0` / `d817662`.
- **OQ5 — bleve-index bug id.** Filed in Phase 0 as `aaf8251` (`kind:bug`, `priority:high`):
  "git bug ls under-reports store (3 of 135); --format json fails on ~19; refs enumeration
  works." This is the Phase 2 anchor.

---

## Implementation History

- `be4705f` Plan 2026-07-30-plan-tracking-store-health-and-shell-safety-hardening · Phase 0 — Housekeeping
- `17417e6` Plan 2026-07-30-plan-tracking-store-health-and-shell-safety-hardening · Phase 3 — Live in-progress DAG import
- `be89223` Plan 2026-07-30-plan-tracking-store-health-and-shell-safety-hardening · Phase 4 — Shell-safety guard
- `3b75021` Plan 2026-07-30-plan-tracking-store-health-and-shell-safety-hardening · Phase 5 — STOP-bug triage
- `9731c08` Plan 2026-07-30-plan-tracking-store-health-and-shell-safety-hardening · Phase 6 — Exports, Docs, CHANGELOG
