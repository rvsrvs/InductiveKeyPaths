# Claude Workflow Uplift to Grok Workflows

> **Release:** patch
> **Landed:** 0.3.23
>
> Generated projection of the `kind:plan` git-bug graph — do not edit by hand.
> Regenerate with `plan-project.sh plan <id>`; edit the bug, not the generated projection.

---

## Overview

Claude Code runs multi-agent orchestration as **JavaScript harness workflows** under
`.claude/workflows/*.js` (`plan-implement`, `plan-review`, `skill-review`, `wiki-audit`). Grok
Build has a parallel orchestration surface — **Rhai** scripts under `.grok/workflows/*.rhai` —
but this repository ships **no** project Rhai workflows. Skills still say “invoke the Workflow
tool by name,” so Grok sessions fall back to hand-rolled subagent emulation (lost journal
resume, STOP triage, and uniform phase barriers).

This plan **uplifts all four Claude workflows** to equivalent Grok Rhai workflows, wires
**dual-dispatch** from the skills (and a thin **wiki-audit** skill for discoverability), and
extends governance so `.rhai` under `.grok/workflows/` is an allowed harness dialect. Claude
`.js` remains the Claude source of truth for this plan; Rhai ports are **behavioral mirrors**,
not a JS retirement.

**Maintenance trajectory (memorialized, not fully solved here):** dual trees are an
intentional short-term cost. This plan **files design bugs** (`kind:bug` + label `design`) and
documents a follow-on path to **minimize dual maintenance** (shared contracts, parity checks,
eventual shared IR or single source). It does **not** implement a shared IR or codegen in this
land. Whether the project should later add a third entity kind (`kind:design`) is tracked as
design bug **`e0a4d80`** — status quo remains `kind:plan` | `kind:bug` only.

### Delivered vs. deferred

| | Current state | This plan’s end state |
|---|---|---|
| Grok workflow registry | Empty / no `.grok/workflows/` | Four Rhai ports: same `meta.name` as Claude |
| Skill invoke path | Claude Workflow only (or ad-hoc subagents on Grok) | Dual-dispatch: Claude → JS; Grok → Rhai |
| Dual-dispatch contract | Implicit / broken on Grok | Documented at **`.grok/workflows/README.md`** + template in Phase 1 |
| Scripting policy | JS harness-only under `.claude/workflows/`; silent on `.rhai` | `.rhai` allowed **only** under `.grok/workflows/` (**mandatory** gate + policy update) |
| `wiki-audit` | Workflow-only (no skill wrapper) | Rhai port + **thin skill** invoke path |
| Dual-tree maintenance | Not designed | Design bugs filed + plan section; no IR/codegen yet |
| Workflow testing (`f38d50b`) | Open P2 | **Still open** — touchpoints only |
| Kind taxonomy (`kind:design`?) | Only `kind:plan` \| `kind:bug` | Unchanged this land; evaluation in **`e0a4d80`** |
| Swift / Package.swift | N/A | **Unchanged** |

### Unchanged behaviors

- Public Copyable optic API surface (names, operators, macro spellings).
- `Package.swift` dependencies (no add/remove/bump).
- Master-safe land path (bot never merges or pushes `master`).
- Claude `.js` workflow **semantics** for Claude Code sessions (ports must not regress Claude).
- Mechanism scripts remain brew bash 5 under `.claude/scripts/` (not rewritten in Rhai).
- Feature branches still never stage `plans/INDEX.md` (master-only land fill).
- `f38d50b` remains open unless a separate plan closes it.
- Reserved git-bug **kinds** stay `plan` | `bug` unless a future plan adopts the outcome of `e0a4d80`.

---

## Non-Goals

- Retire or delete Claude `.claude/workflows/*.js`.
- Shared IR / codegen / single-source generation of both dialects (follow-on; design bugs only).
- Full close of `f38d50b` (coverage suites, promote `workflow-review` to a workflow, lower/raise audit).
- Port or rewrite **`workflow-create` / `workflow-review`** for Rhai (remain Claude-JS authoring/review; Rhai quality bar = dual-runtime contract + host N/A map + lightweight review against create-workflow refs).
- Add third git-bug entity kind `kind:design` (evaluate in **`e0a4d80`** only).
- New Swift public symbols, Evolution migration rows, or DocC for library types.
- `Package.swift` dependency changes.
- Wiki vault content changes (wiki-audit remains report-only).
- Implementing the untracked DO discovery draft plan.
- Nested workflows, or requiring host features Rhai lacks without an N/A map.

---

## Risks & Mitigations

| Risk | Likelihood | Mitigation |
|---|---|---|
| Rhai host API gaps vs Claude (`pipeline`, isolation, budgets) | Med | Per-workflow N/A map in contract; fail-closed residual; do not invent fake APIs; Phase 0 records live host surface |
| Dual-dispatch misfire (wrong harness) | Med | Deterministic detect rule (D2); helper + bats; fail-closed when host/path disagree |
| JS ↔ Rhai drift after land | Med | Same `meta.name` + phase titles; parity checklist every port phase; design bug for parity gate |
| Dual trees become permanent debt | High (if ignored) | Design bugs filed (D6); follow-on table; contract single path |
| Host lacks `validate_only` | Med | Fallback: manual dry-run + residual N/A in checklist (fail-closed, not hang) |
| Phase stalls mid-plan | Low | After Phase 1 (contract + dual-dispatch **template**), ports 2–5 are independent; each commits with green gates |

---

## Global Constraints

- Swift 6 strict concurrency; `-warnings-as-errors` on first-party targets (if any Swift is touched — expected: **none**).
- Zero warnings mandatory when Swift is present.
- No unapproved `Package.swift` dependency changes.
- No `nonisolated(unsafe)` / `@unchecked Sendable` unless this plan documents why (it does not).
- Mechanism scripts: brew bash 5 only (`#!/opt/homebrew/bin/bash`); no Python/Perl for project logic.
- Harness dialects: **JS only** under `.claude/workflows/`; **Rhai only** under `.grok/workflows/` (this plan adds the Rhai allowance to policy/gates).
- Never push or merge `master`; land ends at merge-ready PR.
- Do not stage `plans/INDEX.md` on this feature branch.
- git-bug store access only under `with_store_lock` / `with_gitbug_lock` when filing design bugs.
- Design memorialization uses **`kind:bug` + label `design`** (not a third `kind:`).

---

## Decision Log

> **Architectural Notes stand-in:** tooling dual-runtime plan; Decision Log D1–D7 is the
> architectural record.

| ID | Decision | Context | Options considered | Outcome |
|---|---|---|---|---|
| D1 | Hand-maintained Rhai mirrors of each Claude workflow | Grok cannot run Claude JS; need real Grok workflows now | (a) IR+codegen; (b) hand mirrors; (c) subagent emulate forever | **(b)** for this land |
| D2 | Dual-dispatch by deterministic harness detect | Skills hardcode Claude Workflow | (a) detect rule; (b) env-only; (c) try Claude then fall back | **(a)** — see rule below |
| D3 | Same `meta.name` as Claude | Invocations should match skill names | (a) same names; (b) `grok-` prefix | **(a)** → `.grok/workflows/<name>.rhai` |
| D4 | Allow `.rhai` only under `.grok/workflows/` | Policy silent on Rhai; JS harness-only remains | (a) ignore gate; (b) explicit harness allowance | **(b)** mandatory gate |
| D5 | Leave `f38d50b` open | Full workflow test suite is larger than dual-port | (a) close via this plan; (b) touchpoint only | **(b)** |
| D6 | Memorialized dual-maintenance reduction | Dual trees are temporary debt | (a) ignore; (b) design bugs + plan section; (c) IR now | **(b)** |
| D7 | Contract path + wiki-audit skill + dual-dispatch template in Phase 1 | Review: remove choose-at-commit ambiguity | (a) coding-standards sibling; (b) `.grok/workflows/README.md`; (c) leave open | **(b)** + thin wiki-audit skill + Phase 1 template |

### D1 — Hand-maintained Rhai mirrors

Each Claude workflow is ported to a Rhai script that preserves:

1. `meta.name` / description / phase titles (where the host allows).
2. Input args schema per workflow (see contract):
   - `plan-review`: `plan`, `planFile`
   - `plan-implement`: `plan`, `endPhase`, `pauseBeforePR`, `pauseBeforeMerge` (inert), resume id if host supports
   - `skill-review`: `target` (and deep-path flags the skill already uses)
   - `wiki-audit`: `vault` (default `'.'` matching Claude JS)
3. Completion status shapes handled by the wrapping skill (`COMPLETE`, `STOPPED`,
   `DISCOVER_ERROR`, `AGENT_ERROR`, and plan-review’s `verdict` / `findings` /
   `designConcerns` as applicable).

Claude JS remains the reference for Claude Code. Ports may document intentional host
gaps (N/A map) rather than invent APIs.

### D2 — Dual-dispatch (deterministic rule)

**Host detection** (single rule for skills + helper):

| Host signal | Branch |
|---|---|
| Session is Grok Build (agent reports Grok workflow tool / Grok rules overlay in force) | **Grok path** |
| Session is Claude Code (Claude Workflow primitive available) | **Claude path** |
| Ambiguous | **Fail-closed** — error naming both tools; do not guess |

**Invocation once host is known:**

| Host | Workflow file must exist | Invoke |
|---|---|---|
| Claude | `.claude/workflows/<name>.js` | Claude `Workflow({ name, args })` |
| Grok | `.grok/workflows/<name>.rhai` | Grok `workflow` tool `{ name, args }` |
| Missing file for host | — | **Fail-closed** with path in error |

Optional helper `.claude/scripts/detect-agent-harness.sh` (brew bash 5; full
`# when:` / `# usage:` / `# approved:` header for executable INDEX) prints
`HARNESS=claude|grok` for scripts/bats; skills still apply the table above.

Phase 1 **Produces** a dual-dispatch **skill paragraph template** + helper so ports 2–5 only
apply it (no soft “prefer Phase 2 first”).

### D3 — Naming

| Claude | Grok path |
|---|---|
| `.claude/workflows/plan-review.js` | `.grok/workflows/plan-review.rhai` |
| `.claude/workflows/plan-implement.js` | `.grok/workflows/plan-implement.rhai` |
| `.claude/workflows/skill-review.js` | `.grok/workflows/skill-review.rhai` |
| `.claude/workflows/wiki-audit.js` | `.grok/workflows/wiki-audit.rhai` |

### D4 — Scripting / harness policy

Extend project policy (coding-standards workflow ref +
`check-scripting-language-policy.sh` and/or companion check + PreToolUse if needed):

- **JS:** only under `.claude/workflows/`
- **Rhai:** only under `.grok/workflows/`
- **Bash:** mechanism elsewhere
- No Python/Perl

### D5 — `f38d50b`

This plan may add a comment on `f38d50b` listing dual-dispatch and Rhai ports as
related surface. It does **not** close the bug or ship a full workflow test harness.

### D6 — Dual-tree maintenance (design bugs + future work)

**Problem:** Two dialect trees will drift unless shared structure is extracted later.

**This plan delivers:**

1. Follow-on table (below).
2. **Design bugs** filed under store lock as **`kind:bug` + label `design`** (Phase 1), at minimum:
   - Shared **workflow contract** maintenance
   - Mechanical **parity / drift detector**
   - Spike / RFC for **shared IR or single-source** generation (not implemented here)
3. Exports records bug IDs in CHANGELOG / Provenance.

**Out of this plan’s implementation scope:** codegen, IR, retiring either dialect.

### D7 — Locked product choices (plan-review)

| Choice | Lock |
|---|---|
| Dual-runtime contract path | **`.grok/workflows/README.md`** (created with first Rhai dir; contract body written Phase 1) |
| wiki-audit Grok invoke | **Thin skill** `.claude/skills/wiki-audit/SKILL.md` (or expand existing map only if a skill already exists — prefer new thin skill if absent) wrapping workflow by name |
| Port independence | Phase 1 ships dual-dispatch **template**; Phases 2–5 only consume Phase 1 + Claude JS reference |

### Follow-on: minimize dual maintenance

| Horizon | Work |
|---|---|
| Near | Contract at `.grok/workflows/README.md`; skill dual-dispatch only |
| Mid | Parity script in bats / route-verify-style checks on workflow meta |
| Far | Single source (IR or generated ports) via design-bug spike; later plan |

### Host smoke (`validate_only`)

If the Grok host supports `workflow` **`validate_only`**, use it for compile/smoke.
If not: **fail-closed fallback** — document residual N/A and run a one-shot live dry path (or
skip with explicit residual in commit body). Checklists must not hang forever on a missing API.

---

## Bugs addressed

| Bug | Phase(s) | Closure criterion |
|---|---|---|
| `f38d50b` | 1, 6 | **Not** closed — optional comment only |
| `e0a4d80` | — | **Not** closed — evaluate third `kind:` vs `design` label (filed plan-review) |
| _(new design)_ shared workflow contract maintenance | 1 | Filed `kind:bug` + `design` |
| _(new design)_ JS↔Rhai parity/drift gate | 1 | Filed `kind:bug` + `design` |
| _(new design)_ shared IR / single-source spike | 1 | Filed `kind:bug` + `design` |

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
| phase-7 | [ ] not-started |

---

## Phase `phase-0` — [x]

> **Depends on:** _none (root)_

Establish inventory, Grok host surface notes, and clean baseline before policy or Rhai ports.

- **Consumes:** none (audit).
- **Produces:** inventory notes in phase commit message (four Claude workflows; empty Grok
  registry; skill invoke list; **live Grok workflow host surface** — tool name, Rhai dialect,
  known APIs: `agent`/`parallel`/`phase`/`validate_only`/journal if any).

Working tree clean enough for phase work (aside intentional untracked noise such as DO draft).

1. Worktree pre-flight: `enforce-worktree-branch.sh --preflight` (use `--rebase` only when clean).
2. List `.claude/workflows/*.js` and record `meta.name` / phases for each.
3. Confirm `.grok/workflows/` absent or empty.
4. List skills that invoke Workflow by name (`plan-implement`, `plan-review`, `skill-review`) and `wiki-audit`’s workflow-only status.
5. Record **Grok host workflow surface** from live tool/docs (create-workflow skill + `workflow` tool schema): dialect path, `meta` shape, `agent`/`parallel`/`phase`, smoke flags, resume/journal if present. Do not invent APIs.
6. Note `f38d50b` still open; note `e0a4d80` open (kind taxonomy evaluation).
7. No product Swift changes.

- [x] Pre-flight passed on assigned worktree branch
- [x] Four Claude workflows inventoried
- [x] Grok workflow path empty/absent confirmed
- [x] Skill invoke list recorded
- [x] Grok host workflow surface recorded (commit message)
- [x] `f38d50b` open status noted
- [x] No product code changes this phase

---

---

## Phase `phase-1` — [x]

> **Depends on:** phase-0

Define the dual-dispatch contract at a **fixed path**, ship harness detect + dual-dispatch
**template**, allow `.rhai` under `.grok/workflows/` in governance/gates, and file design bugs
for long-term dual-maintenance reduction (D6).

- **Consumes:** Phase 0 inventory + host surface notes.
- **Produces:**
  - **`.grok/workflows/README.md`** — dual-runtime contract (args, status, N/A map, parity checklist)
  - Dual-dispatch **skill paragraph template** (in contract or sibling snippet under
    `.grok/workflows/`) + optional **`.claude/scripts/detect-agent-harness.sh`** (full executable header)
  - Policy + gate updates (mandatory `.rhai` restriction)
  - **Three design bugs** filed as `kind:bug` + `design` (IDs stamped in Provenance)

Phase 0 checklist all `[x]`.

1. Create `.grok/workflows/` and write **`.grok/workflows/README.md`** contract: required `meta`
   fields; per-workflow args (`plan`/`planFile`, implement flags, `target`, `vault`); status
   objects; host N/A table; parity checklist for ports.
2. Ship dual-dispatch template (copy-paste skill section) implementing D2; optional
   `detect-agent-harness.sh` with `# when:` / `# usage:` / `# approved:` and bats.
3. Update scripting-language policy text and **deterministic gate(s)** so `.rhai` is allowed
   only under `.grok/workflows/`; JS remains only under `.claude/workflows/` (**mandatory**).
4. Update `.grok/rules/02-skills.md` (and CLAUDE/AGENTS map lines if needed) to state dual-dispatch.
5. Under store lock, file design bugs (D6) via `/log-bug` … `design` (stamps `kind:bug` + `design`):
   - shared workflow contract maintenance
   - JS↔Rhai drift/parity detector
   - shared IR / single-source spike
6. Optional: one-line comment on `f38d50b` pointing at dual-dispatch surface.
7. bats for policy/detect; `shellcheck` / `shfmt` on new scripts.

- [x] Dual-runtime contract at **`.grok/workflows/README.md`**
- [x] Dual-dispatch template produced for ports 2–5
- [x] Harness detect path documented (helper shipped with executable header if used)
- [x] Policy + gate allow `.rhai` only under `.grok/workflows/` (**mandatory**)
- [x] `.grok/rules` dual-dispatch note present
- [x] Three design bugs filed (`kind:bug` + `design`); IDs in Provenance
- [x] `f38d50b` still open; `e0a4d80` still open
- [x] Verified by — policy bats / detect bats if shipped
- [x] `shellcheck` + `shfmt -d -i 4 -ci` clean on new/changed scripts
- [x] `script-review` on new scripts; findings fixed
- [x] Swift phase-gate categories 1–2 N/A (no Swift)
- [x] Swift phase-gate categories 3–5 N/A (`shellcheck`/`shfmt`/`script-review`/`markdown-review` stand in)
- [x] If any Swift introduced: full Swift phase gate applies instead of N/A
- [x] `markdown-review` on policy/contract docs; findings fixed

---

---

## Phase `phase-2` — [x]

> **Depends on:** phase-1

Ship `.grok/workflows/plan-review.rhai` and dual-dispatch in the `plan-review` skill so Grok
runs the same Review → Verify → Synthesize shape as Claude.

- **Consumes:** Phase 1 contract (`.grok/workflows/README.md`) + dual-dispatch template; Claude `plan-review.js`.
- **Produces:** `plan-review.rhai`; updated `plan-review` skill.

Phase 1 checklist all `[x]`.

1. Port `plan-review.js` phases to Rhai using Grok host APIs from Phase 0 notes.
2. Preserve args: `plan`, `planFile`.
3. Preserve skill-facing results: `status`, `verdict`, `findings`, `designConcerns`.
4. Smoke: `validate_only` if available; else fail-closed fallback (D host smoke).
5. Apply Phase 1 dual-dispatch template to `.claude/skills/plan-review/SKILL.md`.
6. Document host N/A differences in contract or commit.

- [x] `.grok/workflows/plan-review.rhai` present; `meta.name` = `plan-review`
- [x] Args/status parity with `.grok/workflows/README.md` contract
- [x] Smoke green (`validate_only` or documented fallback)
- [x] `plan-review` skill dual-dispatch applied from Phase 1 template
- [x] Verified by — contract parity checklist + smoke
- [x] Lightweight Rhai review against create-workflow refs (not Claude `workflow-review` full JS path)
- [x] `markdown-review` on skill; findings fixed
- [x] Swift phase-gate categories 1–2 N/A
- [x] Swift phase-gate categories 3–5 N/A (`markdown-review` + smoke stand in)
- [x] If any Swift introduced: full Swift phase gate applies

---

---

## Phase `phase-3` — [x]

> **Depends on:** phase-2

Ship `.grok/workflows/plan-implement.rhai` and dual-dispatch in `plan-implement` so Grok can
run remaining phases with Discover → Implement → Review barriers.

- **Consumes:** Phase 1 contract + dual-dispatch template; Claude `plan-implement.js`.
- **Produces:** `plan-implement.rhai`; updated `plan-implement` skill.

Phase 1 checklist all `[x]` (**independent of Phase 2** — dual-dispatch template is Phase 1 output).

1. Port Discover / Implement / Review loop, ledger skip, STOPPED triage handoff expectations,
   and COMPLETE / `isFinalPhase` signals the skill already handles.
2. Preserve args: `plan`, `endPhase`, `pauseBeforePR`, `pauseBeforeMerge` (inert); resume id if
   host supports — else N/A in contract.
3. Apply Phase 1 dual-dispatch template to `plan-implement` skill.
4. Smoke per host-smoke rule; document live-run residual for long unattended runs.

- [x] `.grok/workflows/plan-implement.rhai` present
- [x] Args/status parity with contract (resume/journal N/A documented if needed)
- [x] Smoke green (`validate_only` or fallback)
- [x] `plan-implement` skill dual-dispatch from template
- [x] Verified by — contract parity checklist + smoke
- [x] Lightweight Rhai review against create-workflow refs
- [x] `markdown-review` on skill; findings fixed
- [x] Swift phase-gate categories 1–2 N/A
- [x] Swift phase-gate categories 3–5 N/A
- [x] If any Swift introduced: full Swift phase gate applies

---

---

## Phase `phase-4` — [x]

> **Depends on:** phase-3

Port deep `skill-review` workflow and dual-dispatch when `--deep` / deep path is used.

- **Consumes:** Phase 1 contract + dual-dispatch template; Claude `skill-review.js`.
- **Produces:** `skill-review.rhai`; updated `skill-review` skill deep path.

Phase 1 checklist all `[x]`.

1. Port Signals → Review dimensions → Synthesize.
2. Preserve args including **`target`** and deep-path flags; skill-facing verdict schema as consumed today.
3. Dual-dispatch only on deep/workflow path (shallow prose path unchanged).
4. Smoke per host-smoke rule.

- [x] `.grok/workflows/skill-review.rhai` present
- [x] Args/status parity with contract (includes **`target`**)
- [x] Deep path dual-dispatch from template
- [x] Smoke green
- [x] Verified by — contract parity checklist + smoke
- [x] Lightweight Rhai review against create-workflow refs
- [x] `markdown-review` on skill; findings fixed
- [x] Swift phase-gate categories 1–2 N/A
- [x] Swift phase-gate categories 3–5 N/A
- [x] If any Swift introduced: full Swift phase gate applies

---

---

## Phase `phase-5` — [x]

> **Depends on:** phase-4

Port report-only `wiki-audit` and ship a **thin skill** invoke path without writing/deleting wiki pages.

- **Consumes:** Phase 1 contract + dual-dispatch template; Claude `wiki-audit.js`.
- **Produces:** `wiki-audit.rhai`; **`.claude/skills/wiki-audit/SKILL.md`** (thin); AGENTS/CLAUDE map line.

Phase 1 checklist all `[x]`.

1. Port Discover → per-page Verify parallel → Synthesize (report-only).
2. Preserve args: **`vault`** (default `'.'` as in Claude JS).
3. Create thin skill that dual-dispatches to workflow `wiki-audit` (report-only emphasis).
4. Smoke per host-smoke rule; emphasize no wiki mutations.

- [x] `.grok/workflows/wiki-audit.rhai` present
- [x] Args/status parity with contract (includes **`vault`**)
- [x] Thin skill shipped; dual-dispatch from template
- [x] Report-only invariant preserved
- [x] Smoke green
- [x] Verified by — contract parity checklist + smoke
- [x] Lightweight Rhai review against create-workflow refs
- [x] `markdown-review`; findings fixed
- [x] Swift phase-gate categories 1–2 N/A
- [x] Swift phase-gate categories 3–5 N/A
- [x] If any Swift introduced: full Swift phase gate applies

---

---

## Phase `phase-6` — [x]

> **Depends on:** phase-5

Record Fixed/Added tooling notes, verify dual-dispatch maps, ensure design-bug IDs are
visible, and confirm no library export churn.

- **Consumes:** Phases 1–5 deliverables.
- **Produces:** CHANGELOG entries; Provenance with design-bug IDs; optional INDEX harvest for `.rhai`.

Phases 2–5 checklists all `[x]` (all four ports present).

1. Audit: **no** new public Swift symbols expected.
2. CHANGELOG: Added Rhai workflows + dual-dispatch; policy allowance; design-bug IDs (including
   `e0a4d80` as open evaluation, not closed).
3. Evolution.md: **N/A — no migration-law change**.
4. Vision.md: **N/A — no API redesign**.
5. `/context-review` if CLAUDE/AGENTS maps changed; else **N/A — law files maps only**.
6. Stale skill refs: dual-dispatch present for the four; wiki-audit skill mapped.
7. Confirm `f38d50b` and design bugs still open; `e0a4d80` still open.
8. Confirm no `plans/INDEX.md` in feature-branch diff.
9. Optional: extend executable INDEX harvest to `.grok/workflows/*.rhai` if one-line cheap; else skip under parity design bug.

- [x] CHANGELOG entries for dual-runtime workflows + policy
- [x] CHANGELOG overall-progress / Evolution-adjacent tables: **N/A — Fixed/Added-only tooling notes**
- [x] Design-bug IDs in CHANGELOG or plan Provenance
- [x] New public symbols DocC: **N/A — no new public symbols**
- [x] Vision.md: **N/A — no API redesign**
- [x] CLAUDE overview API docs: **N/A — no public API redesign**
- [x] New library skills: **N/A** (thin wiki-audit skill is tooling, not library)
- [x] Stale skill references removed or dual-dispatch present
- [x] Evolution.md: **N/A — no migration-law change**
- [x] `f38d50b` still open
- [x] Design bugs still open (not closed as “fixed product”); `e0a4d80` still open
- [x] No `plans/INDEX.md` in branch diff
- [x] `/context-review` or **N/A — maps-only / unchanged law bulk**
- [x] `markdown-review` on changed markdown; findings fixed
- [x] `XcodeRefreshCodeIssuesInFile` N/A (no Swift) or clean if Swift present
- [x] BUILD CHECK — **N/A — no Swift** (or `BuildProject` green if any Swift slipped in)
- [x] `swiftformat .` / `swiftlint` / `code-review`: **N/A — no Swift** (or green if any)

---

---

## Phase `phase-7` — [ ]

> **Depends on:** phase-6

Land via master-safe path; concrete version from **`patch`** at land.

- **Consumes:** Phase 6 complete tree.
- **Produces:** merge-ready PR; after maintainer merge, bot tag with
  `plan: 2026-07-31-claude-workflow-uplift-to-grok-workflows` and `> **Landed:** X.Y.Z`.

Phase 6 checklist all `[x]`.

1. `git status` — clean of implementation work (intentional untracked DO draft OK).
2. `land-branch` / plan-final: push → PR → review → **STOP** at merge-ready.
3. Maintainer merges; bot pushes annotated tag ref only + INDEX fill post-merge.
4. Confirm `> **Landed:** X.Y.Z` stamped.

- [ ] Working tree clean at land prep (except intentional untracked noise)
- [ ] Merge-ready PR opened
- [ ] Maintainer merge + bot tag with plan trailer
- [ ] `> **Landed:** X.Y.Z` stamped; INDEX row filled post-merge only

---
