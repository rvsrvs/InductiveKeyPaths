---
name: phase-implement
description: Protocol enforcer for implementing a single phase of a PlanN.md plan. Covers pre-flight orientation and prerequisite verification, explicit handoff for implementation, and post-flight build/review/commit/ledger/tag. Requires phase-ledger, code-review, and a PlanN.md that follows the plan-create template.
---

# Phase Implement

Invoke as `/phase-implement M.N` or `/phase-implement M N` where M is the plan number and N is the phase number.
Examples: `/phase-implement 2.1` or `/phase-implement 2 1` → implement Phase 1 of Plan 2.

Parse the arguments by running:

```bash
bash .claude/skills/phase-implement/scripts/parse-args.sh <args>
# e.g. bash .claude/skills/phase-implement/scripts/parse-args.sh 2.1
# outputs: PLAN=2  PHASE=1
```

Use the printed PLAN and PHASE values for all subsequent steps.
If M and N are not provided, infer them from the user's most recent message or ask.

---

## Pre-flight

### 1. Check the ledger

Invoke the `phase-ledger` skill. Any phase recorded there is already in git — skip it.
Resume at the first phase not in the ledger.

### 2. Read orientation material

Read, in this order:
1. **CLAUDE.md** — note the project's key reference documents (listed in its overview table), build command, and lint/format tools
2. **Key reference documents** — read every file listed in CLAUDE.md's overview table (these vary by project)
3. **PlanM.md** — read the full plan: overview, design notes, all phases and their checklists
4. **CHANGELOG.md** — confirm which phases are already recorded as complete

### 3. Verify prerequisites

Find Phase N in PlanM.md. Locate the **Prerequisites** line and the checklist of Phase N−1.
Confirm every item is marked `[x]`.

If any item is unchecked: **stop and report**. Do not proceed until prerequisites are verified.

If the codebase state conflicts with a checked item (e.g. a file is missing but marked `[x]`):
**stop and report the discrepancy**. Ask the user how to proceed before making any changes.

### 4. Surface ambiguities

Before writing any code, use `AskUserQuestion` for anything in Phase N that is:
- Not specified
- Contradictory
- A genuine design choice the plan leaves open

One targeted question beats proceeding on a wrong assumption.

---

## Handoff — implementation

State the following explicitly before writing any code:

> Pre-flight complete. Implementing Phase N of Plan M: [phase title].
> Prerequisites verified. Proceeding with the Steps section of the phase.

Then follow the **Steps** section of Phase N exactly. Where the plan provides
code examples, treat them as the canonical implementation.

Do not add features, abstractions, or error handling beyond what the phase explicitly requires.

After writing each file, run the fast diagnostics tool available for this project
(e.g. `XcodeRefreshCodeIssuesInFile` in Xcode projects) and fix any errors before moving on.

If you discover unexpected state mid-phase, stop and surface it rather than guessing.

---

## Post-flight

Work through these steps in order. Do not skip or reorder them.

### 5. Build check

Run the project's build command (e.g. `BuildProject` in Xcode projects).

**Zero warnings is mandatory.** The project's build configuration treats warnings as errors.
Do not mark a phase complete until the build reports a clean result with an empty error list.
Fix all warnings before proceeding — do not suppress them with attributes unless the plan
explicitly calls for it and documents why.

### 5b. Code review

Invoke the `code-review` skill at **low effort** against every file changed by this phase.
Fix all violations before proceeding.

### 5c. Format and lint

Run the project's format and lint tools as specified in CLAUDE.md.
Both must report zero violations. Stage any auto-reformatted files as part of this phase's
commit — do not let formatting changes bleed into the next phase.

### 6. Mark the checklist

In PlanM.md, change every `[ ]` in Phase N's **Checklist** section to `[x]`.
Do not alter any other phase's checklist.

### 7. Update CHANGELOG.md

Prepend a new entry below `## [Unreleased]` using this structure:

```markdown
## [Plan M — Phase N] — YYYY-MM-DD

### Context

**Plan series:** Plan M (see plan overview).
**Phase goal:** <one sentence from the phase's Goal section>

### Added
- <file> — <what was added and why>

### Changed
- <file> — <what changed and why>

### Removed
- <file> — <what was deleted and why>

### Build
- Clean build ✓ — <one sentence on build state and any caveats>
```

Omit sections with no entries. Also update any overall-progress table at the bottom
of CHANGELOG.md to reflect the newly completed phase.

### 8. Commit

Stage only the files changed by this phase (never `git add -A`).

Commit message format:

```
Plan M · Phase N — <Phase Title>

<2–4 sentence summary matching the CHANGELOG body>

Co-Authored-By: Claude Sonnet 4.6 <noreply@anthropic.com>
```

After committing, invoke the `phase-ledger` skill to append a completion record.

### 8a. Tag if this is the final phase

Check whether Phase N is the last phase in PlanM.md (no higher-numbered phase exists).
If it is, create an annotated tag on the HEAD commit using the version scheme defined
in CLAUDE.md (or the plan's overview section if CLAUDE.md does not specify one).

```bash
git tag -a <version> -m "Plan M complete — <one-line summary>"
git log --oneline -1   # confirm tag landed on correct commit
```

### 9. Stop

Do **not** proceed to Phase N+1. Report completion and wait for the next instruction.

---

## Portability notes

This skill depends only on:
- `phase-ledger` skill — progress bookkeeping
- `code-review` skill — post-implementation review
- A `PlanM.md` that follows the `plan-create` template (Prerequisites, Goal, Steps, Checklist sections)
- `CHANGELOG.md` at the repo root
- CLAUDE.md for project-specific build/lint commands and key reference documents

It does **not** hardcode any project-specific files, tools, or source paths.
Those are read from CLAUDE.md during Step 2 of every invocation.
