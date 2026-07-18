---
name: phase-implement
description: This skill should be used when the user asks to implement a single phase of a PlanN.md plan end-to-end.
---

# Phase Implement

> For running multiple phases unattended, prefer `/plan-implement`. This skill handles single phases only.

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

### 0. Assert clean working tree

Before doing anything else, run:

```bash
git status --porcelain
```

**The working tree must be completely clean.** If there is any output — staged changes,
unstaged modifications to tracked files, or untracked files anywhere in `Sources/` or
`Tests/` — **stop immediately and report**. Do not proceed until the tree is clean.

Acceptable resolution paths:
- Stray tracked-file modifications → commit them under the phase that owns them, or
  discard if they are not intentional.
- Untracked files → commit them under the phase that owns them, or delete if they are
  not intentional.
- Ask the user which applies if ownership is unclear.

The invariant: **a phase starts on a clean tree and ends on a clean tree.**
Any file created or modified during a phase must be committed as part of that phase's
commit — nothing may be left over.

### 0a. Consult open bugs

```bash
git bug ls
```

Include the open bug list in the pre-flight summary so any relevant deferred issues are visible before implementation begins. Do not fix out-of-scope bugs — note them only.

### 1. Check the ledger

Invoke the `phase-ledger` skill. Any phase recorded there is already in git — skip it.
Resume at the first phase not in the ledger.

### 2. Dispatch the Phase Scout

Dispatch a Phase Scout agent before reading any documents yourself. The scout reads the full orientation corpus and returns a compact phase brief. The orchestrating agent uses the brief exclusively — do not accumulate the raw reference documents in your own context.

Phase Scout agent prompt:

> You are a Phase Scout. Read the project's orientation documents and return a compact phase brief. Do not edit any files.
>
> Plan: [PLAN]  Phase: [PHASE]  Plan file: Plan[PLAN].md
>
> Read in order:
> 1. `CLAUDE.md` — extract: (a) every file listed in its overview table, (b) the build command, (c) the format/lint command
> 2. Every file listed in CLAUDE.md's overview table — read each fully
> 3. `Plan[PLAN].md` — extract Phase [PHASE]: title, goal, steps section verbatim, and checklist verbatim. Also extract Phase [PHASE−1]'s checklist to verify prerequisites. (If Phase [PHASE] is Phase 1 with no prior phase, mark PREREQUISITES_MET: yes.)
> 4. `CHANGELOG.md` — last 60 lines — note which phases are already recorded as complete
>
> Return this structured brief and nothing else:
>
> ```
> PLAN: [M]  PHASE: [N]
> PHASE_TITLE: <title>
> PHASE_GOAL: <one sentence>
>
> PREREQUISITES:
> <list each item from Phase N-1's checklist with its [ ] or [x] status>
> PREREQUISITES_MET: yes | no
> <if no: list each unchecked item>
>
> BUILD_COMMAND: <from CLAUDE.md>
> FORMAT_LINT_COMMAND: <from CLAUDE.md>
>
> RELEVANT_CONSTRAINTS:
> <bullet list — constraints from Evolution.md or any reference doc that apply to types, patterns, or constructs appearing in Phase N's steps. Write "none" if no constraints apply.>
>
> STEPS:
> <verbatim copy of Phase N's Steps section>
>
> CHECKLIST:
> <verbatim copy of Phase N's checklist, all items as [ ]>
> ```

After the scout returns, use only the brief for all subsequent steps. Do not read CLAUDE.md, Plan[PLAN].md, or any reference document yourself. (This implements the Scout pattern — see the `scout` skill for the canonical template and brief field design rules.)

### 3. Verify prerequisites

Read the scout's `PREREQUISITES_MET` field.

- `yes` → proceed to Step 4.
- `no` → **stop and report** the unchecked items listed in the brief. Do not proceed until they are resolved.

If the brief indicates the codebase state conflicts with a checked item (e.g. a file is missing but marked `[x]`):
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

If unexpected state is discovered mid-phase, stop and surface it rather than guessing.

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

### 5b. Code review

Invoke the `code-review` skill at **low effort** against every file changed by this phase.
Fix all violations before proceeding. When code-review returns "No violations found,"
continue immediately to Step 5c — do not wait for user acknowledgement.

### 5b.1 File deferred findings

Any out-of-scope findings from the code-review report must be filed as bugs before continuing. For each:

```bash
git bug add -t "SHORT TITLE" -m "Noticed during Plan M Phase N.\n\nFile: <file:line>\nIssue: <description>"
git bug label add <ID_PREFIX> out-of-scope
```

Also, if any deliberate scope decisions were made during implementation — consciously choosing not to fix something to stay in scope — file each as a `deferred` bug now. Do not carry these forward silently.

### 5c. Format and lint

Run the project's format and lint tools using the `FORMAT_LINT_COMMAND` field from the scout brief.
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

After committing, verify the working tree is clean:

```bash
git status --porcelain
```

If there is any output, **stop and report**. The phase commit must leave nothing behind.
Any file that was created or modified during the phase but not in the explicit file list
is out-of-scope work — commit it under its correct phase or delete it. Do not proceed
to the ledger step until the tree is clean.

Then invoke the `phase-ledger` skill to append a completion record.

### 8a. Land the branch and tag if this is the final phase

Do **not** create a local tag here. Tagging happens after the PR merges on `master`,
so the tag lands on the master merge commit — not on the worktree branch.

After recording the phase-ledger entry, run this sequence without pausing:

1. Invoke `/git-push` to push the branch to origin.
2. Invoke `/gh-pr-create` to open a pull request against `master`.
3. Invoke `/gh-pr-review` to verify CI is green and there are no Must-fix violations.
4. Fix any Must-fix violations (re-push, then re-run `/gh-pr-review`).
5. Invoke `/gh-pr-merge` to land the branch.
   If this is the final phase, `gh-pr-merge` detects it from the PR title, creates
   the annotated tag on the master merge commit, and pushes it to origin.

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
