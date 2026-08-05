# README as Project Hub

> **Release:** patch
> **Landed:** 0.3.39

---

## Overview

`README.md` is today 15 lines — a stub that leaves the real project context hidden in
`.claude/PROJECT.md`. This plan elevates `README.md` to the single authoritative entry point
for both human contributors and AI agents: it absorbs the Purpose paragraph and Reference
Documents table from `PROJECT.md`, links into the wiki for deep process content, and becomes
the file that `CLAUDE.md` and `AGENTS.md` point to for project context. Deep content that
currently bloats `PROJECT.md` (plan-numbering spec, mechanism-script tables,
skill-configuration table, wiki-federation details) migrates to wiki pages. `CLAUDE.md` and
`AGENTS.md` become portable: their project-overview sections are replaced by a single "See
`README.md`" pointer, leaving only hard rules that must stay in those files.

### Delivered vs. deferred

| | Prior plan end state | This plan end state |
|---|---|---|
| `README.md` | 15-line stub | Unified hub: purpose, reference docs, agent note, wiki links |
| `.claude/PROJECT.md` | 241-line agent context doc | Retired |
| `CLAUDE.md` project overview | Duplicated table of Vision.md etc. | Single "See `README.md`" pointer |
| `AGENTS.md` project overview | Same duplicated table | Same single pointer |
| Deep process content | Inline in `PROJECT.md` | Wiki pages (plan numbering, scripts, skill config) |
| Wiki access guidance for agents | Absent | README.md § For Agents + wiki pages |

### Unchanged behaviors

- All existing types, operators, and call-sites in `Sources/` remain unchanged
- All existing tests pass without modification
- `CLAUDE.md` hard rules (worktree table, build constraints, session-start procedure,
  zero-warnings rule) remain byte-for-byte identical; only the project-overview section changes
- `AGENTS.md` hard constraints block remains unchanged
- `check-agents-claude-sync.sh` exits 0 before and after all changes

### Non-goals

- No changes to Swift source, tests, or `Package.swift`
- No changes to the hard-rule content in `CLAUDE.md` or `AGENTS.md` (worktree table,
  build constraints, session-start procedure, zero-warnings rule)
- No restructure of the wiki forest itself
- No changes to `check-agents-claude-sync.sh` behavior — only the sections it does not
  watch change

---

## Risks & Mitigations

| Risk | Likelihood | Mitigation |
|---|---|---|
| `check-agents-claude-sync.sh` fails after CLAUDE.md edit | Low | Script watches worktree-branch table and hard-constraint markers, not the project-overview section; verify with `--check` in Phase 6 |
| Wiki pages not reachable in offline / fresh-clone context | Known, accepted | Reference Documents table stays in `README.md` (always in repo); wiki access is supplemental |
| `PROJECT.md` references from scripts or other files | Low | Phase 1 audit catches every live reference before any file moves |

---

## Global Constraints

Every phase must respect these project-wide invariants:

- No Swift source changes — `-warnings-as-errors` and Swift 6 strict concurrency apply to
  all builds; this plan deliberately avoids touching Swift files
- All modified `.md` files must pass `markdownlint-cli2` with zero issues before commit
- All modified `.md` files must pass `vale` with zero errors (warnings advisory)
- `check-doc-links.sh` must exit 0 — no dangling relative `.md` links or `#fragment`
  references after any phase that moves or deletes files
- No force-push to `master`; no direct commits to `master` — all work lands via PR from
  the assigned worktree branch

---

## Architectural Notes

This plan adopts a hub-and-spoke documentation model: `README.md` is the read-facing hub
(short, stable, always in the main repo), and the GitHub wiki is the write-facing spoke
(rich, process-oriented, searchable via `/wiki-query`). The split reflects a read-model /
write-model separation: agents and new contributors need the reference table and purpose
statement on the first file they open; they do not need to read 241 lines of process
documentation to start working.

`PROJECT.md` is retired rather than thinned because a stub redirect adds maintenance
surface without benefit — all readers will be better served by the destination files
directly. The Reference Documents table is the one piece of `PROJECT.md` that cannot move
to the wiki, because agents in offline or fresh-clone sessions must be able to read it
without wiki access.

---

## Decision Log

| ID | Decision | Context | Options considered | Outcome |
|---|---|---|---|---|
| D1 | Deep content → wiki, not `references/` | PROJECT.md bloats each plan with cumulative script-table history | `references/` dir under `.claude/`; wiki pages | Wiki: already tooled (`wiki-query`, `push-wiki.sh`), better navigable, right abstraction for cross-plan narrative |
| D2 | Keep Reference Documents table in README.md (not wiki-only) | Agents in fresh clones or offline sessions need the ordered reading list | Wiki-only; README + wiki | README.md: this table is short, stable, and critical for session start |
| D3 | Retire PROJECT.md rather than thin it | A thin redirect adds noise; references update to README.md or wiki directly | Keep as redirect stub; delete | Retire in same plan; all live references updated in-place |
| D4 | CLAUDE.md and AGENTS.md project-overview sections genericized | Today they duplicate the reference-doc table, making them project-specific templates | Keep project-specific pointers; replace with README pointer | Generic "See `README.md`"; hard rules stay (they must, by definition) |

### D1 — Deep content to wiki

The `references/` directory under `.claude/` was considered as an alternative destination
for PROJECT.md's process content. It was rejected because wiki pages are already tooled for
agent access (`/wiki-query`, `push-wiki.sh`), render in GitHub's native wiki UI for human
readers, and express the right abstraction level for cross-plan narrative — they are mutable
living documents rather than plan-specific read-only references.

### D2 — Reference Documents table stays in README.md

Moving the ordered reference-documents table to the wiki would break session start for
agents working in offline or fresh-clone contexts. The table is short (five rows), stable
(changes only when a foundational document is added), and critical — it must remain in the
main repo on a path every agent reads first.

### D3 — Retire PROJECT.md rather than thin it

A redirect stub (`See README.md and wiki.`) would require maintaining one more file whose
content is purely derivative. Every reference to `PROJECT.md` that is not in an immutable
plan file can be updated in-place to point at the authoritative destination. Post-migration,
the file serves no purpose and is deleted.

### D4 — CLAUDE.md and AGENTS.md overview sections genericized

The project-overview tables in `CLAUDE.md` and `AGENTS.md` are verbatim copies of the
Reference Documents table from `PROJECT.md`. Keeping three copies of the same table creates
silent divergence risk. Replacing them with a single `README.md` pointer leaves the hard
rules — which are the actual reason those files exist — as the sole content, making both
files portable to future forks without project-specific edits.

---

## Phases at a Glance

| # | Title | Delivers |
|---|---|---|
| 0 | Housekeeping | Clean tree |
| 1 | Audit | Inventory every live reference to PROJECT.md; confirm content-destination map |
| 2 | Wiki pages | Plan Numbering, Mechanism Scripts, Skill Configuration, Wiki-Federation wiki pages |
| 3 | README rewrite | Unified hub: purpose, reference docs table, agent note, wiki links |
| 4 | CLAUDE.md update | Project overview → "See `README.md`"; PROJECT.md reference removed |
| 5 | AGENTS.md update | Same |
| 6 | Retire PROJECT.md | Delete file; link-check passes |
| 7 | Exports, Docs, CHANGELOG | Final lint and sync pass; CHANGELOG entry |
| 8 | Commit & Tag | Land-ready commit |

---

## Phase 0 — Housekeeping

### Goal

Confirm clean tree before Phase 1.

### Prerequisites

None — first phase.

### Steps

1. Run `git status` — confirm working tree is clean.

### Checklist

- [x] Working tree clean
- [x] No annotated release tag created here

---

## Phase 1 — Audit

### Goal

Enumerate every live reference to `.claude/PROJECT.md` across the repo and confirm the
content-destination map before any file is touched.

### Prerequisites

Phase 0 checklist all `[x]`.

### Interfaces

Consumes: `.claude/PROJECT.md` (section inventory), all repo files (`grep` reference scan),
`check-agents-claude-sync.sh` (scope confirmation)
Produces: confirmed content-destination map (in-checklist), list of live PROJECT.md
references (in-checklist)

### Steps

1. From the repo root: `grep -r "PROJECT\.md" .` — list every file and line number.
2. Confirm content-destination map:

   | PROJECT.md section | Destination |
   |---|---|
   | Purpose paragraph | README.md § About |
   | Reference Documents ordered table | README.md § Reference Documents |
   | Plan and Phase Numbering (date-slug grammar, version binding, Dewey) | Wiki: `Development/Plan-Numbering` |
   | Example executables | README.md (2 lines) |
   | Mechanism scripts tables | Wiki: `Development/Mechanism-Scripts` |
   | Skill Configuration table | Wiki: `Development/Skill-Configuration` |
   | Wiki federation section | Wiki: `Development/Wiki-Federation` |

3. Read `check-agents-claude-sync.sh` — confirm it watches only the worktree-branch table
   and hard-constraint markers (not the project-overview section).

### Checklist

- [x] Every live `PROJECT.md` reference listed with file and line
- [x] Content-destination map confirmed against actual PROJECT.md sections
- [x] `check-agents-claude-sync.sh` scope confirmed — project-overview section not watched
- [x] swiftformat: N/A (no Swift source)
- [x] swiftlint: N/A (no Swift source)

---

## Phase 2 — Wiki Pages

### Goal

Create the destination wiki pages so README.md links are live before the README is written.

### Prerequisites

Phase 1 checklist all `[x]`.

### Interfaces

Consumes: `.claude/PROJECT.md` (section content to absorb), `wiki/` vault (existing pages)
Produces: `wiki/Development/Plan-Numbering.md`, `wiki/Development/Mechanism-Scripts.md`,
`wiki/Development/Skill-Configuration.md`, `wiki/Development/Wiki-Federation.md`
(created or updated and pushed)

### Steps

1. In the `wiki/` vault at the package root, check whether each page already exists;
   create or update:
   - `Development/Plan-Numbering.md` — absorb "Plan and Phase Numbering" section from
     PROJECT.md verbatim; add a footer linking back to `plans/INDEX.md`.
   - `Development/Mechanism-Scripts.md` — absorb all mechanism-script tables from
     PROJECT.md (plans 3.6 through 2026-07-30-executable-discovery-optimization).
   - `Development/Skill-Configuration.md` — absorb the Skill Configuration table.
   - `Development/Wiki-Federation.md` — absorb the wiki federation section (or confirm it
     already exists and is current).
2. Run `wiki-lint` on all created/updated pages; fix any violations.
3. Run `markdownlint-cli2` and `vale` on all created/updated pages; fix any violations.
4. Push with `push-wiki.sh`.

### Checklist

- [x] `Development/Plan-Numbering.md` created/updated and pushed
- [x] `Development/Mechanism-Scripts.md` created/updated and pushed
- [x] `Development/Skill-Configuration.md` created/updated and pushed
- [x] `Development/Wiki-Federation.md` created/confirmed and pushed
- [x] `wiki-lint` clean on all pages
- [x] `markdownlint-cli2` clean on all pages
- [x] `vale` clean on all pages
- [x] swiftformat: N/A (no Swift source)
- [x] swiftlint: N/A (no Swift source)

---

## Phase 3 — README Rewrite

### Goal

Replace the 15-line stub with a unified entry point for both human contributors and AI
agents.

### Prerequisites

Phase 2 checklist all `[x]`.

### Interfaces

Consumes: `README.md` (current stub), `.claude/PROJECT.md` (Purpose paragraph and
Reference Documents table)
Produces: `README.md` (rewritten unified hub)

### Steps

1. Rewrite `README.md` with this structure:

   ```markdown
   # InductiveKeyPath

   [Purpose paragraph — verbatim from PROJECT.md § Purpose]

   ## For Agents and Contributors

   This file is the entry point for both humans and AI agents. Deep process
   content is in the wiki — access it with `/wiki-query <topic>` in an agent
   session.

   ## Reference Documents

   [Verbatim ordered table from PROJECT.md § Reference Documents]

   ## Example Executables

   Run as part of pre-commit validation:
   - `InductiveKeyPathExamples`
   - `KeyPathAlgebraExamples`

   ## Documentation

   Pre-built DocC documentation is in `docs/`. To regenerate:

       swift package generate-documentation

   See `BUILDING-DOCS.md` for full instructions.

   ## Development Process

   Plans follow a date-slug naming scheme (`plans/YYYY-MM-DD-title.md`).
   See [plans/INDEX.md](plans/INDEX.md) for current status and history.

   Deep detail in the wiki:
   - Plan and phase numbering → Development/Plan-Numbering
   - Mechanism scripts → Development/Mechanism-Scripts
   - Skill configuration → Development/Skill-Configuration
   - Wiki federation → Development/Wiki-Federation
   ```

2. Run `markdownlint-cli2` and `vale` on the new README.md; fix violations.

### Checklist

- [x] README.md contains Purpose paragraph (from PROJECT.md)
- [x] README.md contains Reference Documents ordered table
- [x] README.md has "For Agents and Contributors" section with `/wiki-query` note
- [x] README.md links to the four wiki pages created in Phase 2
- [x] README.md retains DocC documentation section
- [x] `markdownlint-cli2` clean
- [x] `vale` clean
- [x] swiftformat: N/A (no Swift source)
- [x] swiftlint: N/A (no Swift source)

---

## Phase 4 — CLAUDE.md Update

### Goal

Replace the project-overview table with a `README.md` pointer; remove the `PROJECT.md`
reference outside hard-rule blockquotes.

### Prerequisites

Phase 3 checklist all `[x]`.

### Interfaces

Consumes: `CLAUDE.md` (current project-overview section and Plan-and-phase-numbering
section)
Produces: `CLAUDE.md` (updated, with README pointer and corrected wiki link)

### Steps

1. Replace the `## Project overview` table (Vision.md, VisionSupplement.md, etc.) with:

   ```markdown
   ## Project overview

   See `README.md` — it is the entry point for both agents and human contributors,
   and links into the wiki for deep process detail.
   ```

2. In `## Plan and phase numbering`, replace `Full model: .claude/PROJECT.md` with
   `Full model: [[Development/Plan-Numbering]]`.
3. Search for any remaining `.claude/PROJECT.md` references outside hard-rule blockquotes;
   remove or reroute each. (Hard-rule blockquotes are excluded — the Non-goals section
   prohibits changing hard-rule content.)
4. Run `markdownlint-cli2` on CLAUDE.md.
5. Run `vale` on CLAUDE.md.

### Checklist

- [x] `## Project overview` references `README.md`, not the Vision.md table
- [x] No remaining `.claude/PROJECT.md` references in CLAUDE.md outside hard-rule blockquotes
- [x] Hard rules (build constraints, zero-warnings, session-start, worktree table) unchanged
- [x] `markdownlint-cli2` clean on CLAUDE.md
- [x] `vale` clean on CLAUDE.md
- [x] swiftformat: N/A (no Swift source)
- [x] swiftlint: N/A (no Swift source)

---

## Phase 5 — AGENTS.md Update

### Goal

Apply the same surgery to AGENTS.md.

### Prerequisites

Phase 4 checklist all `[x]`.

### Interfaces

Consumes: `AGENTS.md` (current project-overview section, identified by the
`## Project overview` heading through its closing `---` separator)
Produces: `AGENTS.md` (updated, with README pointer)

### Steps

1. Replace the `## Project overview` section (from the `## Project overview` heading to
   its closing `---` separator) with:

   ```markdown
   ## Project overview

   See `README.md` — it is the entry point for both agents and human contributors,
   and links into the wiki for deep process detail.
   ```

2. Remove any remaining references to `.claude/PROJECT.md`.
3. Run `markdownlint-cli2` on AGENTS.md.
4. Run `vale` on AGENTS.md.
5. Run `check-agents-claude-sync.sh --check` — confirm the script still exits 0.

### Checklist

- [x] `## Project overview` references `README.md`
- [x] No remaining references to `.claude/PROJECT.md` in AGENTS.md
- [x] Hard constraints block unchanged
- [x] `check-agents-claude-sync.sh --check` exits 0
- [x] `markdownlint-cli2` clean on AGENTS.md
- [x] `vale` clean on AGENTS.md
- [x] swiftformat: N/A (no Swift source)
- [x] swiftlint: N/A (no Swift source)

---

## Phase 6 — Retire PROJECT.md

### Goal

Delete `.claude/PROJECT.md` and confirm no dangling references remain.

### Prerequisites

Phase 5 checklist all `[x]`.

### Interfaces

Consumes: `.claude/PROJECT.md` (to delete), repo root (grep for remaining references)
Produces: `.claude/PROJECT.md` deleted; repo passes `check-doc-links.sh`

### Steps

1. `grep -r "PROJECT\.md" .` from the repo root — confirm zero live references remain
   outside of plan files (plan files are immutable records; references there are acceptable).
2. Delete `.claude/PROJECT.md`.
3. Run `check-doc-links.sh` — confirm no dangling links.

### Checklist

- [x] `grep -r "PROJECT\.md"` returns only references inside `plans/` files
- [x] `.claude/PROJECT.md` deleted
- [x] `check-doc-links.sh` exits 0
- [x] swiftformat: N/A (no Swift source)
- [x] swiftlint: N/A (no Swift source)

---

## Phase 7 — Exports, Docs, CHANGELOG

### Goal

Final lint and sync pass across all modified files; add CHANGELOG entry covering all phases.
No new public Swift symbols or skills are introduced (this plan is docs/markdown only), so
the exports step is N/A.

### Prerequisites

Phase 6 checklist all `[x]`.

### Interfaces

Consumes: `README.md`, `CLAUDE.md`, `AGENTS.md` (all modified in prior phases);
`CHANGELOG.md` (for entry addition)
Produces: `CHANGELOG.md` (new entry, all phases covered); repo passes all lint and sync
gates

### Steps

1. `check-doc-links.sh` — no dangling markdown links across the repo.
2. `check-agents-claude-sync.sh` — CLAUDE.md and AGENTS.md still in sync on watched
   sections.
3. `markdownlint-cli2` on README.md, CLAUDE.md, AGENTS.md, and any other changed files.
4. `vale` on README.md, CLAUDE.md, and AGENTS.md.
5. Add a CHANGELOG entry summarising the restructure (what moved, what was retired).
   Verify CHANGELOG entries exist for all prior phases 1–6; add any missing entries.
   Update any overall-progress tables in CHANGELOG.md.

### Checklist

- [x] `check-doc-links.sh` exits 0
- [x] `check-agents-claude-sync.sh` exits 0
- [x] `markdownlint-cli2` clean on all changed markdown files
- [x] `vale` clean on README.md, CLAUDE.md, and AGENTS.md
- [x] CHANGELOG entry added
- [x] All phases 1–6 have CHANGELOG entries; overall-progress table updated if present
- [x] swiftformat: N/A (no Swift source)
- [x] swiftlint: N/A (no Swift source)

---

## Phase 8 — Commit & Tag

### Goal

Create the land-ready commit.

### Prerequisites

Phase 7 checklist all `[x]`.

### Steps

1. Run `/context-review` — resolve all Must-fix items before proceeding.
2. Confirm final stale-skill-reference sweep: no skill references in CLAUDE.md point at
   skills that were renamed or removed as part of this plan.
3. Run `markdownlint-cli2` final pass on all touched markdown files; fix any remaining
   issues.
4. Run the `git-commit` skill.

### Checklist

- [x] `/context-review` run; all Must-fix items resolved
- [x] No stale skill references remaining in CLAUDE.md
- [x] `markdownlint-cli2` final pass clean on all touched files
- [x] Commit message names plan label `2026-08-04-readme-as-project-hub`
- [x] No annotated release tag created here
- [x] Header still has `> **Release:** patch` and `> **Landed:** _assigned at land_`

---

## Implementation History

- `c5379931` Plan 2026-08-04-readme-as-project-hub · Phase 0 — Housekeeping
- `657cb539` Plan 2026-08-04-readme-as-project-hub · Phase 1 — Audit
- `3ebf47aa` Plan 2026-08-04-readme-as-project-hub · Phase 2 — Wiki Pages
- `8adab040` Plan 2026-08-04-readme-as-project-hub · Phase 3 — README Rewrite
- `a34c583e` Plan 2026-08-04-readme-as-project-hub · Phase 4 — CLAUDE.md Update
- `75379ff2` Plan 2026-08-04-readme-as-project-hub · Phase 5 — AGENTS.md Update
- `96f150a3` Plan 2026-08-04-readme-as-project-hub · Phase 6 — Retire PROJECT.md
- `ab16d1b4` Plan 2026-08-04-readme-as-project-hub · Phase 7 — Exports, Docs, CHANGELOG
- `f7090ac8` Plan 2026-08-04-readme-as-project-hub · Phase 8 — Commit & Tag
