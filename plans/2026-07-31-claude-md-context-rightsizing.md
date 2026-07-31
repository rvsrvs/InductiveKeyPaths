# CLAUDE.md context rightsizing

> **Release:** patch
> **Landed:** 0.3.20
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
| phase-5 | [ ] not-started |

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

- [ ] Preflight green on `wt/claude` (or assigned worktree)
- [ ] Baseline line counts recorded (expect CLAUDE.md ≫ 100)
- [ ] `f4f3fc5` confirmed open via `git bug bug show … --field status`
- [ ] Working tree ready for Phase 1 (plan file may be the only new path)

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

- [ ] Classification appendix complete for every major live block (including Tools opener and learnings bullet)
- [ ] No §18.7 item classified `delete` or `move`-without-CLAUDE-mention
- [ ] Target line budget column **sums to ≤ 80** (verified arithmetic, not just a total row label)
- [ ] `markdownlint` clean on this plan file if edited
- [ ] `markdown-review` skill run on this plan file if edited; findings fixed
- [ ] Phase does **not** yet rewrite CLAUDE.md (classification only)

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

- [ ] `wc -l CLAUDE.md` ≤ 80
- [ ] Worktree→branch table intact (same rows as AGENTS.md)
- [ ] Worktree path discipline (`git rev-parse --show-toplevel`) still present
- [ ] Zero-warnings + Package.swift approval still present
- [ ] Bash-5 / bash-only + `Scripting-language policy` marker still present (one HARD block, D7)
- [ ] Never push/merge `master` still present (short form)
- [ ] Evolution.md still referenced as migration hard-errors
- [ ] All five `check-agents-claude-sync.sh` markers greppable in CLAUDE.md
- [ ] No duplicated full skill procedures (one-line `/skill-name` pointers only)
- [ ] `markdownlint` clean on `CLAUDE.md`
- [ ] `check-doc-links.sh` green on changed markdown
- [ ] `markdown-review` skill run on changed markdown; findings fixed
- [ ] Verified by — `bash .claude/skills/context-review/scripts/context-size.sh CLAUDE.md`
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

- [ ] `check-agents-claude-sync.sh` exit 0
- [ ] AGENTS.md skill map **not** force-shrunk (D5)
- [ ] PROJECT.md still the long-form plan-tracking model (D4)
- [ ] `markdownlint` clean on touched files
- [ ] `check-doc-links.sh` green
- [ ] `markdown-review` skill run on touched AGENTS.md / PROJECT.md; findings fixed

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

- [ ] Public symbols DocC — **N/A** (no Swift)
- [ ] New skills via skill-creator — **N/A**
- [ ] CLAUDE.md overview / reference table intentionally retained as map (no API refresh needed)
- [ ] Stale skill procedure blobs removed from CLAUDE.md (or confirmed absent after Phase 2)
- [ ] `/context-review` run; Must-fix empty; Agent A line-count Should-fix absent (≤ 100)
- [ ] Hard acceptance: `wc -l CLAUDE.md` ≤ 80 (re-check; independent of Agent A)
- [ ] CHANGELOG entries for Phases 0–4 added
- [ ] Evolution overall-progress table updated **or** noted N/A
- [ ] `f4f3fc5` closed with resolution comment (store-locked close path)
- [ ] `check-agents-claude-sync.sh` still green
- [ ] `markdownlint` clean; `check-doc-links.sh` green
- [ ] `markdown-review` skill run on the full CLAUDE/AGENTS/PROJECT/CHANGELOG diff; findings fixed
- [ ] No `plans/INDEX.md` in the diff

---

---

## Phase `phase-5` — [ ]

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

- [ ] Working tree clean on the plan branch before PR
- [ ] Merge-ready PR opened (bot does not merge)
- [ ] Version computed at land (patch bump); not hard-coded in the plan body
- [ ] After merge: `Landed:` header + tag trailer present (land path)

---
