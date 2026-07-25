---
name: phase-implement
description: This skill should be used when the user asks to implement a single phase of a PlanN.md plan end-to-end.
---

# Phase Implement

Invoke as `/phase-implement PLAN-PHASE` where PLAN and PHASE are both Dewey-decimal numbers separated by a hyphen.
Examples:
- `/phase-implement 2-1` → Phase 1 of Plan 2
- `/phase-implement 2.1-1` → Phase 1 of Plan 2.1
- `/phase-implement 2.1-1.2` → Phase 1.2 of Plan 2.1

Parse the arguments by running:

```bash
bash .claude/skills/phase-implement/scripts/parse-args.sh <args>
# e.g. bash .claude/skills/phase-implement/scripts/parse-args.sh 2.1-1
# outputs: PLAN=2.1  PHASE=1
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

### 2b. Surface prior-phase lessons

Earlier phases recorded hard-won gotchas — recalled memories (project `feedback`/`project`
notes) and `CHANGELOG.md` caveats capture things like macro `some` return-type limits or
prism composition typing. Before writing code, actively pull the lessons relevant to the
types, macros, and skills *this* phase will touch and treat them as constraints on the
implementation, not just background. A known wall re-hit is an expensive rollout wasted.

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
Collect the file's full issue list before fixing — reflect once on the shared cause, then
fix together (the reflect-before-fix rule from Post-flight Step 5 applies to every gate).

If you discover unexpected state mid-phase, stop and surface it rather than guessing.

---

## Post-flight

Work through these steps in order. **Do not pause between steps for user confirmation.**
Steps 5 → 5b → 5c → 6 → 7 → 8 are a single uninterrupted sequence.
Only stop if a check fails — fix the failure, then continue where you left off.

### 5. Build check

Run the project's build command (e.g. `BuildProject` in Xcode projects).

**Zero warnings is mandatory.** The project's build configuration treats warnings as errors.
Do not mark a phase complete until the build reports a clean result with an empty error list.
Fix all warnings before proceeding — do not suppress them with attributes unless the plan
explicitly calls for it and documents why.

**On any failure — reflect before fixing.** The build is the most expensive step in this
loop; mine each run for maximum signal instead of patching one line at a time:

1. **Collect** the *complete* diagnostic set from this run — every error AND warning, not
   just the first — as the feedback to reflect on.
2. **Diagnose** the root-cause *class* in one pass: label each cluster (API hallucination /
   coding-standards violation / warning-as-error / law-or-property failure / logic bug) and
   group symptoms that share a cause.
3. **Fix all instances** of each diagnosed cause together, then re-run the build **once**.

Do not fix the first error and immediately rebuild — that spends a full rollout per error.
One reflection pass over the whole diagnostic set, then one rebuild.

### 5b. Code review

Invoke the `code-review` skill at **low effort** against every file changed by this phase.
Fix all violations before proceeding — apply the reflect-before-fix rule from Step 5:
diagnose the shared cause across the findings, then fix them together. When code-review
returns "No violations found," continue immediately to Step 5c — do not wait for user
acknowledgement.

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

Invoke the `git-commit` skill with:
- the files changed by this phase (plus `PlanM.md` and `CHANGELOG.md` from Steps 6–7)
- title: `Plan M · Phase N — <Phase Title>`
- body: 2–4 sentence summary matching the CHANGELOG entry

**This step must follow Steps 6 and 7 without pausing.** Do not ask the user whether to
commit — committing is mandatory at every phase gate.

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
- `git-commit` skill — pre-flight checks and commit
- A `PlanM.md` that follows the `plan-create` template (Prerequisites, Goal, Steps, Checklist sections)
- `CHANGELOG.md` at the repo root
- CLAUDE.md for project-specific build/lint commands and key reference documents

It does **not** hardcode any project-specific files, tools, or source paths.
Those are read from CLAUDE.md during Step 2 of every invocation.
