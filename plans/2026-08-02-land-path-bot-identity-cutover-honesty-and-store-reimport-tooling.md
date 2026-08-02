# Land-path bot identity, cutover honesty, and store reimport tooling

> **Release:** patch
> **Landed:** _assigned at land_

**Label / filename:** `2026-08-02-land-path-bot-identity-cutover-honesty-and-store-reimport-tooling`  
**Source:** session audit after 0.3.24 land — agent free-handed bot `gh auth switch`, hand-ran cutover migrate, and invented bulk reimport; repeatable-process debt.

---

## Overview

After plan-final land of forest-ingest write-root (0.3.24), post-merge and store-hygiene work required large ad-hoc shell because skills stopped at prose while the mechanism lived only in agent judgment:

1. **Bot identity** — `assert-bot-identity.sh` HALTs when maintainer `gh` is active; agents improvised `gh auth switch` + restore.
2. **Cutover timeout honesty** — land path wraps `plan-cutover.sh migrate` in a fixed 120s outer timeout equal to the per-plan timeout, then labels every exit 124 as “deadlock” even when the walk was only slow SKIP verifies.
3. **Store repair** — bulk reimport, round-trip-only mismatched reimport, and retire+rebind of a dual-node polluted plan-bug had no scripted entry points; fence/backtick phase parsing gaps produced false mismatches.

This plan scripts those paths end-to-end (P0–P2 from the audit, plus P3 UX: default PLAN when one open plan exists; document expected land-phase review FAIL class). **Tooling only** — no Swift / Package.swift.

### Delivered vs. deferred

| | Before | After this plan |
|---|---|---|
| Bot land identity | Manual `gh auth switch` | `with-bot-identity.sh` wraps land ops; skill Step 4 one-shot |
| Post-merge tag | Multi-step agent prose | `tag-after-merge.sh --plan --prospective` |
| Cutover outer timeout | 120s fixed + always “deadlock” | Honest class + budget ≫ remaining work or no outer kill of chunked migrate |
| Migrate progress | stdout only, no resume journal | `--resume-log` with timestamps + last slug |
| Bulk reimport | Agent for-loop | `plan-import.sh reimport` |
| Dual-node pollution | Manual label rm | `plan-bug.sh retire` |
| Phase parse false mismatch | Fence/`Phase \`slug\`` gaps | Fixed parsers (session WIP) |
| `/plan-implement` no PLAN | Hard error | Default single open `kind:plan` |

### Unchanged behaviors

- Master-safe land: bot never merges, never pushes `master`.
- Tag ref only on merge commit; INDEX fill via correction PR only.
- Classifier / wiki-ingest product contracts unchanged.
- No Swift library / Package.swift changes.

---

## Non-Goals

- Upgrading git-bug past 0.10.1.
- Live multi-wiki publish / kit install.
- Full rewrite of plan-project projection fidelity beyond round-trip gate needs.
- Auto-merge or polling GitHub for merge events.
- Rewriting all historical plan files to one heading style (only tooling + the one dual-node rebind already done for swiftlint).

---

## Risks & Mitigations

| Risk | Likelihood | Mitigation |
|---|---|---|
| Bot switch leaves wrong `gh` active | Med | `with-bot-identity` trap/restore always; bats cover restore on failure |
| Longer cutover blocks land step | Low | Cutover remains best-effort; tag already pushed before cutover |
| Retire orphans store bugs | Med | Retire stamps `retired:` + `kind:bug`; never deletes comments |
| Default PLAN wrong with multiple open plans | Low | Only auto-select when exactly one open `kind:plan`; else list and exit 2 |

---

## Global Constraints

- Brew bash-5 only; no Python/Perl for project logic.
- Zero warnings; tooling gates: `shellcheck`, `shfmt -d -i 4 -ci`, `bats`, `script-review`.
- No `Package.swift` dependency changes.
- No unapproved master push.
- Feature branch never stages `plans/INDEX.md` (index-fill post-merge only).

---

## Phases at a Glance

| # | Title | Delivers |
|---|---|---|
| 0 | Housekeeping — fence/backtick import fix | Session WIP parsers + bats + swiftlint named headings |
| 1 | with-bot-identity | `with-bot-identity.sh` + bats; land scripts may call it |
| 2 | tag-after-merge | Skill script + `gh-pr-merge` Step 4 rewrite |
| 3 | Cutover timeout honesty | `plan-tag-on-merge.sh` budget + message class |
| 4 | Migrate resume-log | `plan-migrate.sh` / cutover `--resume-log` |
| 5 | reimport + retire | `plan-import.sh reimport`, `plan-bug.sh retire` |
| 6 | plan-implement UX | Default PLAN; land-phase FAIL docs |
| 7 | Exports, Docs, CHANGELOG | Skills, CHANGELOG, script INDEX if required |
| 8 | Commit & Tag | Land path |

---

## Decision Log

| ID | Decision | Context | Options considered | Outcome |
|---|---|---|---|---|
| D1 | Bot wrapper, not assert-only | Admin default `gh` is normal | Always require bot pre-login / wrapper | **Wrapper** `with-bot-identity.sh` |
| D2 | No fixed 120s outer kill of chunked migrate | Outer=inner budget killed healthy SKIPs | Raise fixed / drop outer / scale | **Scale or drop** outer; never mislabel 124 as deadlock without wedge |
| D3 | reimport is import loop + round-trip summary | Already idempotent phase-status | New binary / wrap import | **Subcommand on plan-import** |
| D4 | retire strips slug+kind:plan only | Comments immutable in git-bug | Delete bug / dual labels | **Retire + fresh import** for rebind |
| D5 | Default PLAN only if exactly one open | Ambiguous multi-plan sessions | Always require PLAN / pick newest | **Exactly one open** |

### D1 — Bot identity wrapper

Land ops must run as non-admin `rvsrvs-reduced`. Operators often have maintainer `gh` active. A wrapper switches, runs the command, restores previous account on EXIT (including failure).

### D2 — Cutover timeout honesty

Chunked migrate already has per-plan timeouts. An outer land timeout equal to one plan budget is a **budget bug**, not proof of bleve deadlock. Messages must distinguish `budget` vs `wedge` (named slug).

### D3 — reimport subcommand

`import` already re-applies phase-status when a slug exists. `reimport` is the operator entry: progress lines, optional `--mismatched` (round-trip first), final summary.

### D4 — retire

git-bug cannot delete phase comments. Dual-node pollution is fixed by retiring the slug from the polluted bug and importing fresh.

### D5 — Default PLAN

When `parse-args.sh` receives no PLAN and exactly one open `kind:plan` bug exists, use its slug; otherwise fail with the open list.

---

## Phase 0 — Housekeeping — fence/backtick import fix

### Goal

Land the session WIP that fixes false round-trip mismatches (fence-aware `phase_block`, backtick phase headings, unit tests; swiftlint named headings already matching store).

### Interfaces

- **Consumes:** stashed session WIP
- **Produces:** fixed `plan-import.sh` + bats; swiftlint plan headings if still needed on this tip

### Prerequisites

Clean rebase onto `origin/master`.

### Steps

1. Restore stashed fence/backtick + bats changes.
2. Confirm unit tests pass.
3. Do **not** stage `plans/INDEX.md`.

### Checklist

- [x] Fence + backtick parsers present
- [x] `bats` filters for phase_block / phase_numbers / phase_node_slug green
- [x] No `plans/INDEX.md` in commit
- [x] Swift BUILD N/A

---

## Phase 1 — with-bot-identity

### Goal

Provide a restore-safe wrapper so land ops never require manual `gh auth switch`.

### Interfaces

- **Consumes:** `gh auth status`, expected bot login (`EXPECTED_BOT_LOGIN` / `rvsrvs-reduced`)
- **Produces:** `.claude/scripts/with-bot-identity.sh`

### Prerequisites

Phase 0 checklist all `[x]`.

### Steps

1. Implement `with-bot-identity.sh [--bot LOGIN] -- <cmd…>`:
   - Record previous active `gh` user (if any).
   - `gh auth switch --user <bot>` when needed.
   - Run command under `set -e`; on EXIT trap restore previous user.
   - Exit with the command’s status.
2. Add bats (mock `gh` if needed, or skip without dual accounts).
3. Document in `assert-bot-identity.sh` header and `gh-pr-merge` skill.

### Checklist

- [x] Script executable, brew bash-5 shebang
- [x] Always restores previous identity
- [x] Verified by — bats or dry-run on host with dual accounts
- [x] `shellcheck` / `shfmt -d` clean
- [x] Swift N/A

---

## Phase 2 — tag-after-merge

### Goal

One script for “merged” → tag + cutover attempt + INDEX fill status + open-bug summary.

### Interfaces

- **Consumes:** `plan-tag-on-merge.sh`, `with-bot-identity.sh`, `gh pr view`
- **Produces:** `.claude/skills/gh-pr-merge/scripts/tag-after-merge.sh`; skill Step 4 calls it

### Prerequisites

Phase 1 checklist all `[x]`.

### Steps

1. Implement `tag-after-merge.sh --plan <label> --prospective <X.Y.Z> [--pr <n>]`.
2. Under bot identity: verify MERGED, run `plan-tag-on-merge.sh`, confirm tag on origin, print INDEX_FILL_PR / STATUS, open-bug count.
3. Rewrite `gh-pr-merge` Step 4 to invoke this script only.

### Checklist

- [x] Script present and documented in skill
- [x] Uses with-bot-identity (no bare switch in skill prose)
- [x] `shellcheck` / `shfmt` clean
- [x] Swift N/A

---

## Phase 3 — Cutover timeout honesty

### Goal

Stop mislabeling land cutover wall-clock kills as bleve deadlocks; give migrate a budget that can finish SKIP-heavy walks.

### Interfaces

- **Consumes:** `plan-tag-on-merge.sh`, `plan-cutover.sh migrate`
- **Produces:** updated timeout policy + messages (`CUTOVER_TIMEOUT_CLASS=budget|wedge|error`)

### Prerequisites

Phase 2 checklist all `[x]`.

### Steps

1. Change land cutover: either no outer timeout, or outer = `max(LAND_CUTOVER_TIMEOUT_MIN, per_plan * pending_estimate)` with a high floor (e.g. 30m) for full store walks.
2. Prefer writing migrate stdout to a temp log; on 124, if log has no WEDGED line → class=budget; if WEDGED → class=wedge.
3. Warning text must not say “deadlock” for class=budget; tell operator `plan-cutover.sh migrate` (resumable).

### Checklist

- [x] Message distinguishes budget vs wedge
- [x] Healthy SKIP-only walk is not killed at 120s by default
- [x] Tag path still succeeds if cutover fails
- [x] Swift N/A

---

## Phase 4 — Migrate resume-log

### Goal

Persist migrate progress so retries and land diagnostics name the last slug.

### Interfaces

- **Consumes:** `plan-migrate.sh` loop
- **Produces:** `--resume-log <path>` on migrate/cutover; lines `TS SKIP|MIGRATE|WEDGED slug`

### Prerequisites

Phase 3 checklist all `[x]`.

### Steps

1. Add `--resume-log` to `plan-migrate.sh` (and pass-through from `plan-cutover.sh migrate`).
2. Append timestamped progress lines; on wedge die after writing WEDGED.
3. Land cutover uses a temp resume-log for classification (Phase 3).

### Checklist

- [x] Resume-log written for SKIP/MIGRATE/WEDGED
- [x] bats cover log lines (fixture)
- [x] `shellcheck` / `shfmt` clean
- [x] Swift N/A

---

## Phase 5 — reimport + retire

### Goal

Operator entry points for bulk store repair without agent for-loops.

### Interfaces

- **Produces:** `plan-import.sh reimport [--file|--all|--mismatched]`; `plan-bug.sh retire --slug S [--reason R]`

### Prerequisites

Phase 4 checklist all `[x]`.

### Steps

1. `reimport`: loop import_one with progress; if `--mismatched`, run round-trip first and only reimport failures; end with round-trip summary.
2. `retire`: under store lock, remove `slug:<S>` and `kind:plan`, add `kind:bug` and `retired:<reason>` (kebab reason).
3. bats for reimport dry path / retire label set (fixture repo).

### Checklist

- [x] reimport and retire documented in script headers
- [x] bats green
- [x] `shellcheck` / `shfmt` clean
- [x] Swift N/A

---

## Phase 6 — plan-implement UX

### Goal

Default PLAN when unambiguous; document expected final-phase review FAIL class.

### Interfaces

- **Produces:** `plan-implement/scripts/parse-args.sh` update; `plan-implement/SKILL.md` note; optional `phase-review` note

### Prerequisites

Phase 5 checklist all `[x]`.

### Steps

1. If PLAN omitted: enumerate open `kind:plan`; if exactly one, use its slug; else print list and exit 2.
2. Document in plan-implement COMPLETE/STOPPED notes: post-merge checklist items (tag/INDEX/merge) marked `[x]` before maintainer merge is **expected process noise**, not a product defect — agent still STOPs at merge-ready PR.
3. No workflow Rhai change required unless parse-args is the sole entry.

### Checklist

- [x] parse-args default behavior tested (unit or bats)
- [x] Skill prose updated
- [x] Swift N/A

---

## Phase 7 — Exports, Docs, CHANGELOG

### Goal

Document scripts in skill surfaces and CHANGELOG; refresh approved-script discovery if the project indexes scripts.

### Prerequisites

Phase 6 checklist all `[x]`.

### Steps

1. Update `gh-pr-merge/SKILL.md` Step 1/4 fully.
2. Update `plan-implement/SKILL.md` for default PLAN + land FAIL class.
3. CHANGELOG entries for phases 0–6.
4. If `.claude/scripts/INDEX.md` lists executables, add new scripts.

### Checklist

- [x] Skills point only at scripts (no bare switch)
- [x] CHANGELOG updated
- [x] No INDEX.md plan ledger staged
- [x] Swift N/A

---

## Phase 8 — Commit & Tag

### Goal

Squash/land via master-safe path; prospective patch version at land.

### Prerequisites

Phase 7 checklist all `[x]`.

### Steps

1. Working tree clean of this plan’s work (phase commits or final squash via land-prep).
2. `plan-land-prep` / PR / STOP at merge-ready.
3. Maintainer merges; bot `tag-after-merge.sh`.

### Checklist

- [ ] Land-prep / PR ready
- [ ] Prospective version stamped
- [ ] No master push by agent
- [ ] Annotated tag after maintainer merge

---

## Open Questions

None — interview defaults taken from session audit + user “implement all recommended improvements.”
