# session-refine skill

> **Release:** patch
> **Landed:** 0.3.46
> **Spec:** docs/specs/2026-08-06-session-refine-design.md
> **Depends on:** _none_

---

## Overview

Delivers the `session-refine` skill: a cross-session harness synthesis tool that reads
`learnings.md`, `memory/MEMORY.md`, and the current session context to propose and
auto-apply targeted CRUD operations (CAPTURE, NEW_MEMORY, NEW_SKILL, SDO_FIX) to the
memory and skill layers. Distinct from `session-audit` (which audits one session's
behavior) and `learning-capture` (which records one lesson reactively); this skill
synthesizes across sessions to close the recurrence loop that currently requires manual
escalation.

### Delivered vs. deferred

| | Prior plan end state | This plan end state |
|---|---|---|
| Context script | Not present | `session-refine-context.sh` emitting 4 sections with recurrence detection |
| Skill body | Not present | `SKILL.md` with 4-step workflow, CRUD schema, synthesis agent brief |
| Tests | Not present | `tests/run-tests.sh` covering recurrence counter and section completeness |
| Cross-session persistence | Not applicable | Deferred to celld v2 (see spec § Future) |
| CLAUDE.md escalation | Manual (`learning-capture` recurrence + user judgement) | Unchanged (v1 scope) |

### Unchanged behaviors

- `session-audit` — unchanged; `session-refine` is additive, not a replacement
- `learning-capture` — unchanged; `session-refine` delegates CAPTURE ops to it
- `skill-creator` — unchanged; `session-refine` delegates NEW_SKILL ops to it
- `context-review` — unchanged; SDO_FIX edits produce input for it, not replace it
- All Swift public API — no Swift files touched in this plan

---

## Non-Goals

- CLAUDE.md edits (blast radius too high for auto-apply; reserved for manual escalation or a future plan)
- Workflow script creation (delegate to `workflow-promote` / `workflow-create`)
- Persistent cross-session proposal queue — celld v2, not this plan
- New `Package.swift` dependencies — none required
- Any changes to the Swift library surface

---

## Risks & Mitigations

| Risk | Likelihood | Mitigation |
|---|---|---|
| Synthesis agent proposes vague or uncited CRUD operations | Med | CRUD schema confidence gate: `high` requires explicit citation; `med` for plausible; below `med` silently dropped |
| SDO_FIX corrupts a skill's trigger condition | Low | `skill-signals.sh` run after any SDO_FIX apply; single-line edit is trivially reverted |
| Recurrence counter false-positives (two unrelated lessons share a tag) | Low | Tag is only a grouping hint; synthesis agent must confirm semantic similarity before flagging RECURRING |
| Script fails on empty or missing `learnings.md` | Low | Phase 1 tests cover the empty-file case explicitly |

---

## Global Constraints

- Bash-5 shebang (`#!/opt/homebrew/bin/bash`) on every shell script — no stock `/bin/bash`, no zsh
- No Python, no Perl, no JavaScript outside `.claude/workflows/*.js`
- Skill `description:` field is triggering conditions only (SDO rule) — no workflow summary
- `session-refine` delegates to existing skills; it does not re-implement their logic
- celld integration deferred; no external network dependencies in v1

---

## Phases at a Glance

| # | Title | Delivers |
|---|---|---|
| 0 | Housekeeping | Verify branch state; triage any open items |
| 1 | Context Script | `session-refine-context.sh` + `tests/run-tests.sh` |
| 2 | Skill Body | `SKILL.md` with full 4-step workflow and inlined agent brief |
| 3 | Exports, Docs, CHANGELOG | CHANGELOG entry; `context-review` pass |
| 4 | Commit & Tag | Plan-final commit; release kind recorded |

---

## Architectural Notes

_This tooling plan makes no changes to the Swift library surface. The Decision Log (§§D1–D4)
below serves as the full architectural record, following the precedent set by
2026-07-31-claude-md-context-rightsizing._

---

## Decision Log

| ID | Decision | Context | Options considered | Outcome |
|---|---|---|---|---|
| D1 | Input scope | Session context is ephemeral; persistent record is in git files | (A) session context only; (B) persistent record only; (C) both | C — both; persistent record provides recurrence signal; session context provides the friction brief |
| D2 | Output model | Need balance between automation and safety | (A) report only; (B) propose + confirm + apply top items; (C) full CRUD apply | B — top 1–2 high-confidence items auto-applied after user confirmation |
| D3 | CRUD op set | Four distinct harness write targets | Fewer ops (combine NEW_MEMORY into CAPTURE) vs. more granular | Four ops: CAPTURE (learnings.md), NEW_MEMORY (memory/*.md), NEW_SKILL (skill stub), SDO_FIX (description: field) |
| D4 | Cross-session persistence | Proposals lost on session end | Git files (v1); celld Durable Objects (v2) | v1 uses git files; celld deferred until stable and S3 available |

### D1 — Input scope: both session context and persistent record

The synthesis agent needs two signals to make confident proposals: what just happened (session
context — friction, corrections, what was attempted) and what has already been learned across
sessions (persistent record — `learnings.md` recurrence, `memory/MEMORY.md`). Session context
alone misses systemic patterns; persistent record alone misses the current trigger. The
invoking Claude supplies the session brief from its context window; the `session-refine-context.sh`
script supplies the persistent record deterministically.

### D2 — Output model: propose + confirm + apply top items

Full auto-apply (D) risks unreviewed edits to skill files and memory. Report-only (A) requires
the user to manually execute what could be automated. The middle path — surface a typed CRUD
table, ask for confirmation, auto-apply only the top 1–2 `confidence: high` items — matches
`learning-capture`'s escalation pattern and keeps blast radius minimal. `SDO_FIX` and
`NEW_MEMORY` are the only direct file edits; `CAPTURE` and `NEW_SKILL` delegate to existing
skills that already own their file-write logic.

### D3 — Four CRUD ops

`CAPTURE` vs `NEW_MEMORY` is a real distinction: a one-liner belongs in `learnings.md` (fast
to capture, fast to read); a structured observation with Why/How-to-apply belongs in
`memory/<slug>.md`. Collapsing them into one op forces the synthesis agent to guess the right
format. `NEW_SKILL` and `SDO_FIX` are already distinct targets (a new skill file vs. a
one-line description edit); conflating them would require the apply step to conditionally
branch on content length — better to keep them named.

### D4 — celld v2 deferred

celld (https://github.com/denoland/celld) would give each project a named Durable Object
holding a queryable proposal queue (pending/applied/rejected/superseded), recurrence counters
updated on every run, and full apply history. This solves the main weakness of v1: rejected
proposals in session 12 are invisible in session 20. Prerequisites: celld stability for local
dev, an available S3-compatible bucket, and evidence (from v1 usage) that cross-session
persistence is the binding constraint. Until those conditions are met, git files are the
correct durable store.

---

## Phase 0 — Housekeeping

### Goal

Verify the branch is clean and on the correct worktree assignment before Phase 1 begins.

### Prerequisites

None (first phase of this plan).

### Steps

1. Run `git status` — confirm working tree is clean (spec doc committed in aa9a317c).
2. Run `plan-bug-enumerate.sh --kind bug` — confirm no blocking open bugs relevant to this
   plan.
3. Confirm `.claude/skills/session-refine/` does not yet exist.

### Checklist

- [x] Working tree clean
- [x] No blocking open bugs
- [x] `.claude/skills/session-refine/` absent (will be created in Phase 1)
- [x] No annotated release tag created in this phase (tags are assigned at land)

---

## Phase 1 — Context Script

### Goal

Write and test the deterministic bash-5 script that gathers the persistent record and
recurrence signal for the synthesis agent.

### Interfaces

- **Consumes:** `learnings.md` (format: `- YYYY-MM-DD [tag] lesson`), `memory/MEMORY.md`,
  `.claude/skills/*/SKILL.md` (frontmatter `description:` field)
- **Produces:** `.claude/skills/session-refine/scripts/session-refine-context.sh`,
  `.claude/skills/session-refine/tests/run-tests.sh`

### Prerequisites

Phase 0 checklist all `[x]`.

### Steps

1. Create `.claude/skills/session-refine/scripts/` and `tests/` directories.

2. Write `session-refine-context.sh` emitting four labelled sections to stdout:

   - `=== LEARNINGS ===` — full `learnings.md` content with line numbers (`cat -n`)
   - `=== RECURRENCE TABLE ===` — tag counts via:

     ```bash
     grep -oE '\[[^]]+\]' "$LEARNINGS" | sort | uniq -c | sort -rn
     ```

     Prefix each line with `RECURRING` when count ≥ 2, else `NEW`.
   - `=== MEMORY INDEX ===` — full `memory/MEMORY.md` content
   - `=== SKILL DESCRIPTIONS ===` — for each `.claude/skills/*/SKILL.md`, emit
     `<skill-name>: <description: value>` (one line per skill)

   Script must handle gracefully: missing `learnings.md` (emit empty LEARNINGS section),
   missing `memory/MEMORY.md` (emit empty MEMORY INDEX section), zero skills found.

3. Write `tests/run-tests.sh` covering:

   - **Recurrence detection** — inject a synthetic `learnings.md` with 3 `[tooling]` entries
     and 1 `[design]` entry; verify RECURRING appears for `tooling`, NEW for `design`
   - **All four sections present** — verify all four `=== ... ===` headers appear in output
     on a normal run
   - **Empty learnings.md** — verify script exits 0 and emits empty LEARNINGS section
   - **No SKILL.md files** — verify script exits 0 and emits empty SKILL DESCRIPTIONS section

4. Run `tests/run-tests.sh` — require zero failures.

5. Invoke `/script-review` on `session-refine-context.sh` — fix any Must-fix findings.

6. Run markdown gate on any `.md` files created:

   ```bash
   /opt/homebrew/bin/bash "$(git rev-parse --show-toplevel)/.claude/skills/git-commit/scripts/markdown-gate.sh"
   ```

### Checklist

- [x] `session-refine-context.sh` present with `#!/opt/homebrew/bin/bash` shebang
- [x] All four sections emitted correctly on a real run (manual spot-check)
- [x] Recurrence counter flags correctly: RECURRING for ≥ 2 same-tag entries
- [x] Empty `learnings.md` handled without error
- [x] `tests/run-tests.sh` present and exits 0 with zero failures
- [x] `/script-review` run; zero Must-fix findings
- [x] `XcodeRefreshCodeIssuesInFile` — N/A (no Swift files modified)
- [x] `BuildProject` — N/A (no Swift files modified)
- [x] `swiftformat .` — N/A (no Swift files modified)
- [x] `swiftlint` — N/A; `/script-review` is the bash lint gate (via `shellcheck`), equivalent to categories 3–4 for Swift
- [x] `/code-review` (low effort) — N/A; `/script-review` covers bash script quality
- [x] Markdown gate clean on any `.md` files

---

## Phase 2 — Skill Body

### Goal

Write `SKILL.md` with the complete 4-step workflow, CRUD schema, and synthesis agent brief
inlined.

### Interfaces

- **Consumes:** `session-refine-context.sh` output (4 sections); CRUD op schema from spec
- **Produces:** `.claude/skills/session-refine/SKILL.md`

### Prerequisites

Phase 1 checklist all `[x]`.

### Steps

1. Run `/skill-creator session-refine` to scaffold the skill directory structure under
   `.claude/skills/session-refine/`.

2. Write `.claude/skills/session-refine/SKILL.md` with frontmatter:

   ```yaml
   ---
   name: session-refine
   description: >
     This skill should be used when the user asks to improve or tune the harness,
     after a plan phase completes and recurring friction was felt, or when
     learnings.md has grown and has not been pruned in a while.
   allowed-tools: [Bash, Agent, Skill]
   ---
   ```

3. Write the skill body with four numbered steps:

   - **Step 1 — Gather the persistent record** (run `session-refine-context.sh`; capture
     output)
   - **Step 2 — Synthesize CRUD proposals** (dispatch synthesis agent with script output +
     session brief; agent must use the typed CRUD schema)
   - **Step 3 — Present and confirm** (display table; ask for confirmation; default: apply
     `confidence: high` items only, top 2 maximum)
   - **Step 4 — Apply** (dispatch per op: CAPTURE → `/learning-capture`; NEW_MEMORY → write
     file + MEMORY.md pointer; NEW_SKILL → `/skill-creator`; SDO_FIX → edit `description:`
     field in place)

4. Inline the synthesis agent brief in Step 2 as a blockquote prompt template. The brief
   must specify:

   - The CRUD schema (four ops, exact column names)
   - The confidence assignment rule (`high` requires citation; `med` for plausible; below
     `med` dropped)
   - The CAPTURE vs NEW_MEMORY decision rule (one-liner → CAPTURE; structured body → NEW_MEMORY)

5. Run `skill-signals.sh` and verify no blocking signals:

   ```bash
   /opt/homebrew/bin/bash "$(git rev-parse --show-toplevel)/.claude/skills/skill-review/scripts/skill-signals.sh" session-refine
   ```

6. Run markdown gate.

7. Invoke `/skill-review` on `SKILL.md` — fix any Must-fix findings.

### Checklist

- [x] `SKILL.md` present with correct frontmatter (name, description SDO-compliant,
  allowed-tools)
- [x] Description is triggering conditions only — no workflow summary
- [x] All four steps present and correctly sequenced
- [x] CRUD schema table present with all four ops and all columns
- [x] Synthesis agent brief inlined with confidence rule and CAPTURE vs NEW_MEMORY decision
- [x] `skill-signals.sh` — no blocking signals (FRONTMATTER_PRESENT=yes, NAME_MATCHES_DIR=yes,
  DESCRIPTION_PRESENT=yes, DESC_THIRD_PERSON=yes, BODY_WORDS ≤ 3000)
- [x] `/skill-review` run; zero Must-fix findings
- [x] `swiftformat .` — N/A (no Swift files modified)
- [x] `swiftlint` — N/A (no Swift files modified); `/skill-review` serves as the quality gate for SKILL.md
- [x] `/code-review` (low effort) — N/A; `/skill-review` is the equivalent quality gate for SKILL.md
- [x] Markdown gate clean

---

## Phase 3 — Exports, Docs, CHANGELOG

### Goal

Record the CHANGELOG entry, run `context-review`, and verify no standing documents need
updating.

### Prerequisites

Phase 2 checklist all `[x]`.

### Steps

1. Add a CHANGELOG entry under the next unreleased patch heading:

   ```text
   ### Added
   - `session-refine` skill: cross-session harness synthesis; proposes and auto-applies CRUD
     operations (CAPTURE, NEW_MEMORY, NEW_SKILL, SDO_FIX) to memory and skill layers based
     on recurrence signals from learnings.md and session context.
   ```

2. Run `/context-review` — resolve all Must-fix items before proceeding.

3. Verify CLAUDE.md does not need to list `session-refine` explicitly — it will appear in the
   skill catalog automatically via its `SKILL.md` frontmatter.

4. Verify `session-audit/SKILL.md` description still accurately distinguishes `session-audit`
   (one-session, behavior gaps) from `session-refine` (cross-session, harness CRUD). If the
   description needs a minor SDO clarification, apply it here.

5. Run markdown gate on all staged `.md` files.

### Checklist

- [x] CHANGELOG entries verified for all prior phases with missing entries added
- [x] `/context-review` run; all Must-fix items resolved
- [x] CLAUDE.md does not duplicate `session-refine` procedures (it may list the skill name
  in the skills inventory if relevant)
- [x] Stale skill references removed from CLAUDE.md — N/A (no skills being removed)
- [x] `session-audit` description still clearly distinct from `session-refine`
- [x] New skills created (invoked `skill-creator`); CLAUDE.md updated if needed
- [x] `swiftformat .` — N/A (no Swift files modified)
- [x] Reformatted files staged — N/A
- [x] `swiftlint` — N/A (no Swift files modified)
- [x] `/code-review` (low effort) — N/A (no Swift files modified)
- [x] All new public symbols have doc comments — N/A (no Swift files touched; declared in Non-Goals)
- [x] `Vision.md` reflects current API — N/A (no Swift files touched; declared in Non-Goals)
- [x] Any overall-progress tables in CHANGELOG.md updated — N/A
- [x] Markdown gate clean on all staged files

---

## Phase 4 — Commit & Tag

### Goal

Create the plan-final commit on `wt/slot4`.

### Prerequisites

Phase 3 checklist all `[x]`.

### Steps

1. `git status` — confirm working tree is clean or only has the files for this phase's commit.
2. Stage all new and modified files from Phases 0–3.
3. Commit via `/git-commit`:

   ```text
   Plan 2026-08-06-session-refine-skill · Phase 4 — Commit & Tag

   Delivers the session-refine skill: cross-session harness synthesis tool
   that reads learnings.md, memory index, and session context to propose and
   auto-apply CRUD operations (CAPTURE, NEW_MEMORY, NEW_SKILL, SDO_FIX).
   Includes session-refine-context.sh script with recurrence detection and
   a full test suite.
   Release kind: patch (concrete version assigned at land)
   ```

4. Do **not** create an annotated release tag on this branch. The tag is applied by
   `plan-tag-on-merge.sh` (or maintainer process) on the master merge commit.

### Checklist

- [x] Working tree clean after final commit
- [x] Commit message names plan label and release kind
- [x] No release annotated tag created on `wt/slot4`
- [x] Header still has `> **Release:** patch` and `> **Landed:** _assigned at land_`

---

## Open Questions

None. All design decisions are resolved in the spec (`docs/specs/2026-08-06-session-refine-design.md`).
The celld v2 path is documented in the spec as a future upgrade, not an open question for this plan.

---

## Implementation History

- `3b42b1db` Plan 2026-08-06-session-refine-skill · Phase 0 — Housekeeping
- `27fad340` Plan 2026-08-06-session-refine-skill · Phase 1 — Context Script
- `e16e5aa5` Plan 2026-08-06-session-refine-skill · Phase 2 — Skill Body
- `bbbf9e1c` Plan 2026-08-06-session-refine-skill · Phase 3 — Exports, Docs, CHANGELOG
- `3291a8e9` Plan 2026-08-06-session-refine-skill · Phase 4 — Commit & Tag
