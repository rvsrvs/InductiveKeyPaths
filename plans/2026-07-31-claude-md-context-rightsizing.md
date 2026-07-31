# CLAUDE.md context rightsizing

> **Release:** patch
> **Landed:** 0.3.20
>
> Generated projection of the `kind:plan` git-bug graph — do not edit by hand.
> Regenerate with `plan-project.sh plan <id>`; edit the bug, not the generated projection.

---

## Overview

`CLAUDE.md` is standing context loaded on every agent turn. The `context-review` skill treats
line count as a **Should fix** when it exceeds **100**, with a **target ≤ 80** for
frequently-loaded config files (`context-review` Agent A). Bug `f4f3fc5` was filed when the file
was **137** lines; it has since grown to **~191** lines. The growth is almost entirely
narrative that restates rules already enforced by hooks, scripts, skills, and
`.claude/PROJECT.md` — not new protected invariants.

This plan rightsizes `CLAUDE.md` into a **short map**: load-bearing hard rules kept verbatim
(or compressed to a hard rule + enforcer pointer), procedures reduced to skill pointers, and
long model prose moved or cited from existing homes. It does **not** raise the ceiling, does
**not** delete protected invariants, and does **not** change Swift or `Package.swift`.

This is a **tooling/meta plan** — `CLAUDE.md`, `AGENTS.md` (marker sync only), optional
`.claude/PROJECT.md` prose absorption, CHANGELOG, and git-bug close. No library sources.

Architectural decisions live in the **Decision Log** (D1–D6) below — that section is the
Architectural Notes stand-in for this tooling plan (no separate `## Architectural Notes`).

### Delivered vs. deferred

| | Current state | This plan’s end state |
|---|---|---|
| `CLAUDE.md` line count | ~191 (filed at 137) | **≤ 80** (acceptance); intermediate commits may land ≤ 100 only if explicitly noted |
| Shape | Manual + essays (Tools / Working guidelines dominate) | **Map**: hard rules + pointers; enforcers named |
| Protected invariants | Present but buried in long prose | Present, **short**, still load-bearing (§18.7) |
| Plan / git-bug model prose | Dense paragraph in CLAUDE.md | Pointer to `.claude/PROJECT.md` (+ grammar skill) |
| Bash-5 / scripting policy essay | Full restatement in CLAUDE.md | **One** short HARD block (mandate + four-facet marker) + pointers |
| `AGENTS.md` | Longer skill map (OK) | Shared law **markers** + worktree table still match CLAUDE.md |
| Bug `f4f3fc5` | open, `deferred` | **closed** with resolution comment |

### Unchanged behaviors

- All **protected invariants** remain load-bearing (never softened/deleted per
  `coding-standards` → `references/context/01-ContextEngineering.md` §18.7):
  zero-warnings; `Package.swift` dependency approval; session/worktree branch discipline +
  worktree→branch table; worktree path discipline; Evolution.md hard-errors pointer;
  brew bash-5 / bash-only scripting mandate.
- Hooks and scripts that enforce those rules stay as they are (this plan only shortens standing
  prose, does not rewire enforcement).
- `AGENTS.md` skill map and vendor-neutral procedure maps may remain longer than CLAUDE.md —
  the 100-line ceiling applies to **CLAUDE.md** only.
- `check-agents-claude-sync.sh` contract unchanged: worktree→branch **table rows** and
  hard-constraint **markers** must agree; wording need not be identical.
- No Swift API, no `Package.swift`, no dependency changes.
- Master-safe land rules unchanged (bot never merges / never pushes `master`).

---

## Non-Goals

- Does **not** raise the context-review 100-line ceiling or the 80-line target.
- Does **not** split CLAUDE.md into multiple auto-loaded fragments (usually increases total
  standing context).
- Does **not** implement bare-mention / section-anchor doc tooling (`0d38566` — separate).
- Does **not** rightsize `AGENTS.md` to ≤ 80 (out of scope; only marker/table sync).
- Does **not** trim skill bodies, workflows, or `learnings.md` except where a CLAUDE.md cut
  requires a one-line cross-link fix.
- Does **not** change Evolution.md prohibitions or coding-standards rule content.
- Does **not** close unrelated open bugs (`0d38566`, `9fc4e06`, `f38d50b`, design bugs, etc.).
- Does **not** add a commit-gate `wc -l CLAUDE.md` check (Open Questions default: advisory only).

---

## Risks & Mitigations

| Risk | Likelihood | Mitigation |
|---|---|---|
| Accidental deletion of a protected invariant while cutting | Med | Phase 1 classification table locks keep/move/delete; Phase 2 checklist asserts each §18.7 item and every `check-agents-claude-sync.sh` marker still present; Agent F / context-review must not flag allowlist breach |
| Agents stop following a rule because rationale was moved | Med | Every cut keeps a **hard rule line** + named enforcer (hook/script/skill); no “rule only in PROJECT.md with no CLAUDE mention” for protected items |
| AGENTS.md drifts after CLAUDE compress | Med | Phase 3 runs `check-agents-claude-sync.sh`; fix markers/table only |
| Line count still > 80 after soft cuts | Med | D2 target is ≤ 80; appendix budgets **sum to 72** body targets with ≤ 8 structure slack; if stuck at 81–100, Phase 2 re-opens classification rather than raising the ceiling |
| Human review of classification stalls | Low | Classification ships **in the plan** (Decision Log + appendix); plan-review acceptance unlocks Phase 2 |

---

## Global Constraints

- Tooling/meta only — no Swift, no `Package.swift`, no dependency edits.
- Protected invariants (§18.7) may only be classified `load-bearing`.
- Every CLAUDE.md edit preserves worktree path discipline note (context-review Must-fix if absent).
- Docs-only phase gates (Phases 1–4): `markdownlint` clean; `check-doc-links.sh` green where
  links change; `markdown-review` skill on changed markdown; `check-agents-claude-sync.sh`
  green when CLAUDE.md or AGENTS.md changes; `/context-review` on Phase 4.
- No Swift phase-gate cats 1–2 (`XcodeRefreshCodeIssuesInFile` / `BuildProject`) — N/A.
- No `plans/INDEX.md` edit on this feature branch (master-only fill).
- Plan lands as merge-ready PR; bot never merges or pushes `master`.

---

## Decision Log

| ID | Decision | Context | Options considered | Outcome |
|---|---|---|---|---|
| D1 | Classify-then-cut, not unattended trim | Bug deferred rightsizing for human review | (a) drive-by delete in another phase; (b) classify lock then apply; (c) raise ceiling | **(b)** |
| D2 | Acceptance = `wc -l CLAUDE.md` ≤ **80** | context-review target ≤ 80; ceiling 100 is “Should fix” only | (a) ≤ 100 only; (b) ≤ 80; (c) “materially shorter” | **(b)** |
| D3 | Map shape: hard rule + enforcer pointer | Hooks already enforce most long essays | (a) keep full essays; (b) rule+enforcer; (c) enforcer-only with no CLAUDE rule | **(b)** for protected + high-churn rules |
| D4 | Move plan/git-bug model narrative to PROJECT.md | Dense CLAUDE paragraph duplicates PROJECT | (a) keep in CLAUDE; (b) pointer + PROJECT; (c) skill only | **(b)** |
| D5 | Do not rightsize AGENTS skill map | Ceiling is CLAUDE-specific; AGENTS is offline map | (a) shrink both; (b) CLAUDE only + marker sync | **(b)** |
| D6 | No new auto-loaded CLAUDE fragments | Fragmentation increases standing cost | (a) CLAUDE + CLAUDE.tools.md etc.; (b) single short file | **(b)** |
| D7 | One bash/scripting HARD block | Dual budget (Tools bash-5 + WG four facets) blew ≤ 80 | (a) keep both essays; (b) merge into one HARD block | **(b)** — preserve `Scripting-language policy` marker phrase |

### D1 — Classify-then-cut

`f4f3fc5` was filed because unattended trim of protected law is unsafe. Phase 1 produces a
row-level classification (keep / compress-in-place / move-to-pointer / delete-as-obvious).
Phase 2 applies only that table. Softening a §18.7 item is a Must-fix against this plan.
Plan-review acceptance of this plan counts as classification sign-off for the appendix as
shipped (Phase 1 re-validates against the live file and may only tighten, not expand, budgets).

### D2 — Target ≤ 80 lines

context-review’s Should-fix fires above **100**; the plan **acceptance target** is ≤ **80**.
Closing `f4f3fc5` requires meeting ≤ 80 via `wc -l` / `context-size.sh`, not merely clearing
Agent A’s >100 Should-fix. Phase 4 checks both:

1. Agent A silent on line count (implies ≤ 100).
2. Hard acceptance: `wc -l CLAUDE.md` ≤ 80.

### D3 — Hard rule + enforcer pointer

Example compressions (normative intent for Phase 2):

| Topic | Keep in CLAUDE.md | Point to |
|---|---|---|
| Brew bash-5 + scripting policy | One HARD block including the exact marker phrase `Scripting-language policy` | `coding-standards` → `bash/01-…` §5.1.5; `block-zsh-hazards.sh`; policy commit gate + PreToolUse hooks |
| Never push/merge `master` | 2–3 line HARD rule | `.claude/PROJECT.md`; `block-master-push.sh` |
| Worktree preflight | One command + HALT + **table** | `enforce-worktree-branch.sh` |
| Repeatable-process | 2–3 line principle | `context/01-…`, `workflow/01-…` |
| Plan/git-bug model | Markers + “see PROJECT.md” | `.claude/PROJECT.md`; plan-archive grammar |

### D4 — PROJECT.md owns plan-tracking narrative

CLAUDE.md retains checklist markers, date-slug vs Dewey deprecation one-liner, and
“state lives in git-bug; plans are projections.” Full dual-form / bleve / import / land model
stays in PROJECT.md (and skill grammar), not standing context.

### D5 — AGENTS.md length out of scope

`check-agents-claude-sync.sh` only requires table + marker agreement. The skill map may stay
long so non-Claude tools keep a full catalog without bloating CLAUDE.md.

### D6 — Single short CLAUDE.md

No `CLAUDE.*.md` include chain. Pointers go to on-demand skills and PROJECT.md.

### D7 — One bash/scripting HARD block

Do not budget Tools bash-5 and Working-guidelines four-facet policy as two essays. Merge into
one short HARD block under Tools (or a single shared subsection) that still contains the
`Scripting-language policy` marker required by `check-agents-claude-sync.sh`.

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

---

## Phase `phase-0` — [x]

> **Depends on:** _none (root)_

Record the live baseline and confirm the bug under track is still open before editing.

- **Consumes:** `CLAUDE.md`, `AGENTS.md`, git-bug `f4f3fc5`
- **Produces:** baseline numbers in the phase commit message / checklist notes

Working tree clean enough to start (or only this plan file uncommitted).

1. Run worktree preflight:  
   `bash "$(git rev-parse --show-toplevel)/.claude/scripts/enforce-worktree-branch.sh" --preflight --rebase`
2. Record `wc -l CLAUDE.md AGENTS.md`.
3. Confirm `f4f3fc5` is `open` via  
   `git bug bug show f4f3fc5 --field status`  
   (under `with_store_lock` when using plan-bug helpers). Do **not** use  
   `git bug bug status <id>` for a read — that is the status **transition** command family  
   (`status close` / `status open`).
4. Confirm no unrelated dirty edits that would mix into this plan’s commits.

- [x] Preflight green on `wt/claude` (or assigned worktree)
- [x] Baseline line counts recorded (expect CLAUDE.md ≫ 100)
- [x] `f4f3fc5` confirmed open via `git bug bug show … --field status`
- [x] Working tree ready for Phase 1 (plan file may be the only new path)

---

---

## Phase `phase-1` — [x]

> **Depends on:** phase-0

Produce an authoritative keep / compress / move / delete table for every CLAUDE.md section so
Phase 2 cannot invent cuts under pressure, with body budgets that **arithmetically sum to ≤ 80**.

- **Consumes:** current `CLAUDE.md`; §18.7 allowlist; context-review Agent A/F criteria;
  `check-agents-claude-sync.sh` `constraint_markers`
- **Produces:** classification table (appendix below, re-validated against live file); sign-off

Phase 0 checklist all `[x]`.

1. Walk each `##` section and each major block inside **Tools** and **Working guidelines**,
   including: Tools opener (prefer skills / Bash scope), INDEX pointer, build-via-Xcode rule;
   Working-guidelines learnings.md / learning-capture bullet.
2. Tag every block as exactly one of:
   - `keep` — already map-shaped or protected table/command
   - `compress` — same home, shorter hard rule + enforcer
   - `move` — body lives elsewhere; CLAUDE keeps a pointer (name the target path)
   - `delete` — delete-as-obvious only (never §18.7)
3. Fill / re-validate the **Classification appendix**. Every §18.7 topic must appear as `keep` or
   `compress` (never `move` with zero remaining CLAUDE mention, never `delete`).
4. Sum the Target lines column — must be ≤ 80 (appendix ships at **72** body targets + ≤ 8
   structure slack for `---` / blank lines / headings).
5. Plan-review of `plans/2026-07-31-claude-md-context-rightsizing.md` already accepts the shipped
   appendix; only re-open human review if live-file walk requires a **budget increase** (never
   expand past 80 without plan amendment).

- [x] Classification appendix complete for every major live block (including Tools opener and learnings bullet)
- [x] No §18.7 item classified `delete` or `move`-without-CLAUDE-mention
- [x] Target line budget column **sums to ≤ 80** (verified arithmetic, not just a total row label)
- [x] `markdownlint` clean on this plan file if edited
- [x] `markdown-review` skill run on this plan file if edited; findings fixed
- [x] Phase does **not** yet rewrite CLAUDE.md (classification only)

---

---

## Phase `phase-2` — [x]

> **Depends on:** phase-1

Rewrite `CLAUDE.md` to the map shape in D2–D4 / D7 so `wc -l` is ≤ 80 and protected invariants
plus sync markers remain explicit.

- **Consumes:** Phase 1 classification appendix
- **Produces:** rightsized `CLAUDE.md`

Phase 1 checklist all `[x]` (classification accepted).

1. Apply cuts section-by-section in classification order (Tools and Working guidelines first —
   largest savings). Merge bash-5 + scripting policy into **one** HARD block (D7).
2. Preserve:
   - project overview + reference table (tight)
   - implement-a-plan skill pointers
   - first-time setup brew block (rationale lines drop — Open Questions default)
   - worktree path discipline + preflight command + full worktree→branch table
   - zero-warnings + Package.swift approval
   - plan label / checklist markers + PROJECT.md pointer for the rest
   - short working-guideline bullets (including a one-line learnings pointer if kept)
3. Prefer one fenced command for preflight (keep under ~10 lines total for that fence).
4. Run `wc -l CLAUDE.md` — must be ≤ 80.
5. Spot-check: every §18.7 topic still greppable from CLAUDE.md.
6. Spot-check: every `check-agents-claude-sync.sh` marker still greppable in CLAUDE.md:
   - `ZERO WARNINGS IS MANDATORY`
   - `require explicit user approval`
   - `git rev-parse --show-toplevel`
   - `wt/vision` (worktree table row)
   - `Scripting-language policy`

- [x] `wc -l CLAUDE.md` ≤ 80
- [x] Worktree→branch table intact (same rows as AGENTS.md)
- [x] Worktree path discipline (`git rev-parse --show-toplevel`) still present
- [x] Zero-warnings + Package.swift approval still present
- [x] Bash-5 / bash-only + `Scripting-language policy` marker still present (one HARD block, D7)
- [x] Never push/merge `master` still present (short form)
- [x] Evolution.md still referenced as migration hard-errors
- [x] All five `check-agents-claude-sync.sh` markers greppable in CLAUDE.md
- [x] No duplicated full skill procedures (one-line `/skill-name` pointers only)
- [x] `markdownlint` clean on `CLAUDE.md`
- [x] `check-doc-links.sh` green on changed markdown
- [x] `markdown-review` skill run on changed markdown; findings fixed
- [x] Verified by — `bash .claude/skills/context-review/scripts/context-size.sh CLAUDE.md`
      reports ≤ 80 lines

---

---

## Phase `phase-3` — [x]

> **Depends on:** phase-2

Keep the dual standing-law surfaces consistent after the compress, without rightsizing the
AGENTS skill map.

- **Consumes:** rightsized `CLAUDE.md`
- **Produces:** AGENTS.md marker/table alignment; PROJECT.md updates only if plan-model prose
  was removed from CLAUDE and is not already complete in PROJECT.md

Phase 2 checklist all `[x]`.

1. Diff hard-constraint presence: every constraint CLAUDE still states must appear in AGENTS
   (wording may differ; markers must match the sync script).
2. Ensure worktree→branch table rows match exactly under `check-agents-claude-sync.sh`.
3. If Phase 2 moved plan/git-bug narrative out of CLAUDE, confirm `.claude/PROJECT.md` already
   covers it; add only the missing sentences (do not duplicate essays into both files).
4. Run `check-agents-claude-sync.sh` — must exit 0.

- [x] `check-agents-claude-sync.sh` exit 0
- [x] AGENTS.md skill map **not** force-shrunk (D5)
- [x] PROJECT.md still the long-form plan-tracking model (D4)
- [x] `markdownlint` clean on touched files
- [x] `check-doc-links.sh` green
- [x] `markdown-review` skill run on touched AGENTS.md / PROJECT.md; findings fixed

---

---

## Phase `phase-4` — [x]

> **Depends on:** phase-3

Prove context-efficiency gates, record the change, and close `f4f3fc5`.

- **Consumes:** rightsized `CLAUDE.md`, synced `AGENTS.md` / `PROJECT.md`, open bug `f4f3fc5`
- **Produces:** CHANGELOG entry; closed `f4f3fc5`; context-review clean on line-count Must-fix

Phase 3 checklist all `[x]`.

1. Run `/context-review` (or equivalent six-dimension audit). Resolve **all Must-fix** items.
   Separately confirm:
   - (a) Agent A does **not** flag CLAUDE.md line count (requires ≤ 100).
   - (b) Hard acceptance: `wc -l CLAUDE.md` ≤ 80 (D2 — not the same as Agent A).
2. Confirm skill `description:` fields remain WHEN-only (this plan should not need description
   edits). Stale skill references in CLAUDE.md: re-scan after rightsizing; remove any leftover
   full procedures that should be `/skill-name` pointers only.
3. Public Swift API / DocC / new skills via `skill-creator`: **N/A** (no Swift, no new skills).
4. CLAUDE.md overview reference table: keep as intentional map (no API surface to refresh).
5. Add CHANGELOG entries covering Phases 0–4 of this plan (batch-at-end OK if every phase is
   represented). Advance the Evolution-series overall-progress table in CHANGELOG.md if this
   plan is in scope of that table; otherwise record **N/A — tooling/meta rightsizing only** in
   the checklist note.
6. Close git-bug `f4f3fc5` with a resolution comment citing this plan label, final `wc -l`, and
   D1/D2. Under store lock helpers (`with_store_lock` / `with_gitbug_lock`):
   - `git bug bug comment new f4f3fc5 -m "…"`
   - `git bug bug status close f4f3fc5`
7. Do **not** stage `plans/INDEX.md` (master-only fill).

- [x] Public symbols DocC — **N/A** (no Swift)
- [x] New skills via skill-creator — **N/A**
- [x] CLAUDE.md overview / reference table intentionally retained as map (no API refresh needed)
- [x] Stale skill procedure blobs removed from CLAUDE.md (or confirmed absent after Phase 2)
- [x] `/context-review` run; Must-fix empty; Agent A line-count Should-fix absent (≤ 100)
- [x] Hard acceptance: `wc -l CLAUDE.md` ≤ 80 (re-check; independent of Agent A)
- [x] CHANGELOG entries for Phases 0–4 added
- [x] Evolution overall-progress table updated **or** noted N/A
- [x] `f4f3fc5` closed with resolution comment (store-locked close path)
- [x] `check-agents-claude-sync.sh` still green
- [x] `markdownlint` clean; `check-doc-links.sh` green
- [x] `markdown-review` skill run on the full CLAUDE/AGENTS/PROJECT/CHANGELOG diff; findings fixed
- [x] No `plans/INDEX.md` in the diff

---

---

## Phase `phase-5` — [x]

> **Depends on:** phase-4

Land the plan-final PR as a **patch** release; concrete version assigned at land.

- **Consumes:** Phases 0–4 complete tree; land path scripts
- **Produces:** merge-ready PR; post-merge patch tag + `Landed:` stamp (land path)

Phase 4 checklist all `[x]`.

1. `git status` — working tree clean after phase commits (or ready for final squash subject).
2. Land via the project land path (`land-branch` / `gh-pr-merge` gate to merge-ready; maintainer
   merges; bot tags). **Release kind is `patch`** from the plan header — do not hard-code a
   version number in commits.
3. Confirm `> **Landed:** X.Y.Z` stamped and annotated tag carries `plan:` trailer for this
   label after maintainer merge + tag-on-merge.

- [x] Working tree clean on the plan branch before PR
- [x] Merge-ready PR opened (bot does not merge)
- [x] Version computed at land (patch bump); not hard-coded in the plan body
- [x] After merge: `Landed:` header + tag trailer present (land path)

---

## Classification appendix (Phase 1 working table)

Baseline (approx. at plan authoring): **CLAUDE.md ~191 lines**.

**Budget arithmetic (locked):** body target sum = **72**. Structure slack (title `#`, `---`,
blank lines between sections) ≤ **8**. **Total ≤ 80**. Phase 1 must re-sum after any edit;
expanding past 80 requires a plan amendment.

| Section / block | Current role | Class | Target lines | Destination if move/compress |
|---|---|---|---|---|
| Title + intro | Identity | `keep` | 3 | — |
| Project overview + ref table | Map | `keep` / light `compress` | 10 | — |
| Implementing a plan | Skill pointers | `keep` | 3 | — |
| First-time setup — brew fence | Setup | `keep` | 5 | — |
| First-time setup — line-by-line rationale | Narrative | `delete` | 0 | Drop (Open Questions default) |
| Tools — prefer skills / Bash scope / INDEX pointer | Principle | `compress` | 3 | scripts INDEX |
| Tools — bash-5 + scripting policy (D7 **merged**) | Protected HARD | `compress` | 5 | bash ref §5.1.5 + hooks; must include marker `Scripting-language policy` |
| Tools — build via Xcode MCP only | Hard rule | `compress` | 2 | hooks + MacroTesting ref |
| Tools — worktree path | Protected | `keep` | 2 | — |
| Tools — worktree preflight + table | Protected | `keep` / light `compress` | 16 | `enforce-worktree-branch.sh`; keep full table |
| Tools — never push/merge master | Protected | `compress` | 3 | PROJECT.md + `block-master-push.sh` |
| Code conventions | Map | `keep` | 5 | coding-standards; zero-warnings + Package.swift markers |
| Plan/phase numbering — markers + release kind | Law | `compress` | 5 | PROJECT.md for full model |
| Plan/phase numbering — git-bug / bleve essay | Narrative | `move` | 0 | PROJECT.md |
| Working guidelines — bullets (incl. learnings one-liner) | Principles | `compress` | 5 | learning-capture skill pointer |
| Working guidelines — Repeatable-process | Essay | `compress` | 3 | context + workflow refs |
| Working guidelines — skill-review transform chains | Essay | `compress` | 2 | skill-review / workflow-promote / script-extract |
| **Body target sum** | | | **72** | + ≤ 8 structure slack → **≤ 80** |

Phase 1 must re-validate this table against the live file (line numbers drift). Rows may split
further for clarity; §18.7 topics and sync markers must not disappear. Do **not** re-split the
bash/scripting HARD block into two budgeted essays (D7).

---

## Open Questions

- **First-time setup rationale:** drop entirely, or one sentence under PROJECT.md? Default:
  **drop from CLAUDE** (setup fence is enough) — accepted for implementation.
- **AGENTS.md optional follow-up:** should a later plan rightsize AGENTS for non-Claude tools, or
  is the long skill map intentional forever? Default: **out of scope (D5)** — accepted.
- **Mechanical ceiling guard:** add a commit-gate `wc -l CLAUDE.md` check, or keep
  context-review advisory only? Default: **no new gate in this plan** — accepted; reopen if
  regressions reappear within one release.

---

## Implementation History

- projection fix: preamble re-emit + checklist sync (this commit)
