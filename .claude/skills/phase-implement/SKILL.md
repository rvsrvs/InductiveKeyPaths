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

### 0. Verify the worktree branch

Before anything else, run the branch-discipline pre-flight gate. `--rebase` also rebases the
worktree branch onto the latest `origin/master` so work never starts from a stale base:

```bash
bash "$(git rev-parse --show-toplevel)/.claude/scripts/enforce-worktree-branch.sh" --preflight --rebase
```

If it exits non-zero, **HALT immediately and await instructions** — do not read, edit, build,
or commit. A non-zero exit means the tree is detached/on the wrong branch, or the rebase onto
master failed (dirty tree, fetch failure, or conflicts — the rebase is aborted and the tree
restored). Do not attempt to resolve it yourself. This guarantees the session is on the branch
that owns the requested plan's commits, current with master, before any work begins. (In the
primary clone the gate reports N/A and passes.)

### 0a. Date-slug hard-gate (`SOURCE=gitbug`)

After `PLAN` is known from parse-args, for **date-slug** labels only:

```bash
REPO=$(git rev-parse --show-toplevel)
/opt/homebrew/bin/bash "$REPO/.claude/scripts/plan-assert-gitbug.sh" "$PLAN"
```

| Exit | Action |
|---|---|
| **0** | Continue |
| **1** | **HALT** — malformed label / resolve failure |
| **2** | **HALT** — `SOURCE=file` or empty `PLAN_BUG_ID`; run plan-import / re-create gate; do not continue on `SOURCE=file` for a new date-slug |
| other | **HALT** |

**Dewey / intentional legacy:** skip the hard gate. Do **not** pass `--allow-file`.
Plan `2026-08-02-hard-gate-new-plans-into-git-bug-store` D3 — new date-slugs have no
file-checklist fallback for implement.

### 0b. Assert clean working tree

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

### 1. Consult open bugs

Use the kind-scoped, ref-based bug enumeration (a bug view, never a plan view — the
delineation contract, D6; `git bug ls`'s bleve index is stale/incomplete on git-bug
0.10.1 and is never used for a listing):

```bash
bash "$(git rev-parse --show-toplevel)/.claude/scripts/plan-bug-enumerate.sh" --kind bug
```

Include the open bug list in the pre-flight summary so any relevant deferred issues are visible before implementation begins. Do not fix out-of-scope bugs — note them only.

### 2. Verify plan file is on this branch

```bash
ls plans/Plan${PLAN}.md 2>/dev/null || echo "MISSING"
```

If the plan file is absent, stop immediately. The plan file missing means this session is on the wrong branch for the requested plan. Report the mismatch and tell the user to invoke `/phase-implement` from the session whose branch owns `plans/Plan${PLAN}.md`. Do not proceed, create the file, or copy it from another branch.

### 3. Check the ledger

Invoke the `phase-ledger` skill. The ledger is the **git-bug graph** (Plan
`2026-07-28-plans-as-a-git-bug-backed-crdt-dag`, Phase 5): any phase whose
`phase/<slug>:<state>` label is already `complete` is in git — skip it. Resume at the
first not-complete phase in dependency order (the `phase-ledger` skill shows the
`plan-project.sh ready` read). The `.claude/progress/*` file ledger is retired.

### 4. Dispatch the Phase Scout

Dispatch a Phase Scout agent before reading any documents yourself. The scout reads the full orientation corpus and returns a compact phase brief. The orchestrating agent uses the brief exclusively — do not accumulate the raw reference documents in your own context.

Phase Scout agent prompt:

> You are a Phase Scout. Read the project's orientation documents and return a compact phase brief. Do not edit any files.
>
> Plan: [PLAN]  Phase: [PHASE]  Plan file: Plan[PLAN].md
>
> Read in order:
>
> 1. `CLAUDE.md` — extract: (a) every file listed in its overview table, (b) the build command, (c) the format/lint command
> 2. Every file listed in CLAUDE.md's overview table — read each fully
> 3. `Plan[PLAN].md` — extract Phase [PHASE]: title, goal, steps section verbatim, and checklist verbatim. Also extract Phase [PHASE−1]'s checklist to verify prerequisites. (If Phase [PHASE] is Phase 1 with no prior phase, mark PREREQUISITES_MET: yes.)
> 4. `CHANGELOG.md` — last 60 lines — note which phases are already recorded as complete
> 5. `.claude/learnings.md` — note any captured lesson relevant to the types, macros, or constructs appearing in Phase [PHASE]'s steps
>
> Return this structured brief and nothing else:
>
> ```text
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
> RELEVANT_LESSONS:
> <bullet list — captured lessons from .claude/learnings.md that apply to Phase N's types, macros, or constructs. Treat these as constraints on the implementation, not just background. Write "none" if none apply.>
>
> STEPS:
> <verbatim copy of Phase N's Steps section>
>
> CHECKLIST:
> <verbatim copy of Phase N's checklist, all items as [ ]>
> ```

After the scout returns, use only the brief for all subsequent steps. Do not read CLAUDE.md, Plan[PLAN].md, or any reference document yourself. (This implements the Scout pattern — see the `scout` skill for the canonical template and brief field design rules.)

### 5. Verify prerequisites

Read the scout's `PREREQUISITES_MET` field.

- `yes` → proceed to Step 6.
- `no` → **stop and report** the unchecked items listed in the brief. Do not proceed until they are resolved.

If the brief indicates the codebase state conflicts with a checked item (e.g. a file is missing but marked `[x]`):
**stop and report the discrepancy**. Ask the user how to proceed before making any changes.

### 6. Surface ambiguities

Before writing any code, if Phase N has anything **not specified**, **contradictory**, or a
**genuine open design choice**, pause with **User-question UX** (`coding-standards` →
`references/context/03-UserQuestionUX.md`): **one question at a time**, labelled options,
mark **(Recommended)**, always **Other**, and **Cancel** (skip remaining ambiguities and use
conservative defaults). Never batch free-form multi-question prompts.

One targeted structured question beats proceeding on a wrong assumption.

**Unattended runs (invoked by `plan-implement`):** Skip this step entirely. Proceed with the most conservative reasonable interpretation of anything unspecified or ambiguous. Note each assumption in the commit message body.

---

## Handoff — implementation

State these points explicitly before writing any code:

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
Steps 7 → 8 → 9 → 10 → 11 → 12 → 13 are a single uninterrupted sequence.
Only stop if a check fails — fix the failure, then continue where you left off.

### 7. Build check

Run the project's build command (e.g. `BuildProject` in Xcode projects).

**Zero warnings is mandatory.** The project's build configuration treats warnings as errors.
Do not mark a phase complete until the build reports a clean result with an empty error list.
Fix all warnings before proceeding — do not suppress them with attributes unless the plan
explicitly calls for it and documents why.

**On any failure — reflect before fixing.** The build is the most expensive step in this
loop; mine each run for maximum signal instead of patching one line at a time:

1. **Collect** the complete diagnostic set from this run — every error AND warning, plus any
   Expected-vs-Actual evidence from a failed `law-verify` or `vision-consistency-review` run —
   not just the first failure.
2. **Diagnose** the root-cause class in one pass (API hallucination / coding-standards
   violation / warning-as-error / law-or-property failure / logic bug); group symptoms that
   share a cause.
3. **Fix all instances** of each diagnosed cause together, then re-run the build once.

Fixing the first error and immediately rebuilding spends a full rollout per error.

### 8. Code review

Invoke the `code-review` skill at **low effort** against every file changed by this phase.
Fix all violations before proceeding — apply the reflect-before-fix rule from Step 7:
diagnose the shared cause across the findings, then fix them together. When code-review
returns "No violations found," continue immediately to Step 10 — do not wait for user
acknowledgement.

### 9. File deferred findings

Any out-of-scope findings from the code-review report must be filed as bugs before continuing. For each:

```bash
git bug add -t "SHORT TITLE" -m "Noticed during Plan M Phase N.\n\nFile: <file:line>\nIssue: <description>"
git bug label add <ID_PREFIX> out-of-scope
```

Also, if any deliberate scope decisions were made during implementation — consciously choosing not to fix something to stay in scope — file each as a `deferred` bug now. Do not carry these forward silently.

If a correction recurred during this phase — a mistake you also hit in an earlier phase, or a repeat of user feedback — capture the underlying rule with `/learning-capture "<lesson>" [tag]` so the next phase starts sharper. Capture the rule, not one-off facts or historical state.

### 10. Format and lint

Run the project's format and lint tools using the `FORMAT_LINT_COMMAND` field from the scout brief.
Both must report zero violations. Stage any auto-reformatted files as part of this phase's
commit — do not let formatting changes bleed into the next phase.

### 11. Mark the checklist

Post-cutover the phase checklist is a **projection** of the phase's status label, not
hand-edited state (Plan `2026-07-28-plans-as-a-git-bug-backed-crdt-dag`, D6). The
`phase-ledger` skill (Step 13) flips the `phase/<slug>:complete` label and regenerates
`plans/<slug>.md`, so the `[x]` marker appears there automatically — do **not** hand-edit
the projected file.

**File-fallback only** (a not-yet-imported plan, `SOURCE=file`): change every `[ ]` in
Phase N's **Checklist** section to `[x]` in `plans/<file>`, altering no other phase's
checklist.

### 12. Update CHANGELOG.md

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

### 13. Commit

Invoke the `git-commit` skill with:

- the files changed by this phase (plus `PlanM.md` and `CHANGELOG.md` from Steps 11–12)
- title: `Plan M · Phase N — <Phase Title>`
- body: 2–4 sentence summary matching the CHANGELOG entry

**This step must follow Steps 11 and 12 without pausing.** Do not ask the user whether to
commit — committing is mandatory at every phase gate.

After committing, verify the working tree is clean:

```bash
git status --porcelain
```

If there is any output, **stop and report**. The phase commit must leave nothing behind.
Any file that was created or modified during the phase but not in the explicit file list
is out-of-scope work — commit it under its correct phase or delete it. Do not proceed
to the ledger step until the tree is clean.

Then invoke the `phase-ledger` skill to record completion. It flips the phase's
`phase/<slug>:complete` status label in git-bug and regenerates the projected
`plans/<slug>.md` (Plan `2026-07-28-plans-as-a-git-bug-backed-crdt-dag`, D4/D6) — the
durable, cross-session resume trace. If that regeneration changed the projected file,
include it in this phase's commit (amend or fold it in) so the tree stays clean.

### 14. Land the branch to a merge-ready PR

Do **not** create a local tag here, do **not** merge, and do **not** push `master`. Claude's
landing path ends at a merge-ready PR; the maintainer merges, and only then does the bot push
the annotated tag ref on the master merge commit (`plan-tag-on-merge.sh`, `gh-pr-merge` Step 4).

After recording the phase-ledger entry, invoke `/land-branch`:

```text
/land-branch [flags]
```

Pass flags derived from the arguments supplied to this phase-implement invocation:

- `--pause-before-pr` — if the user requested a pause before PR creation
- `--pr-title TEXT` — if a custom PR title was requested
- `--pr-body TEXT` — if a custom PR body was requested

(`--pause-before-merge` has been retired: `/land-branch` no longer merges, so it always STOPs at
a merge-ready PR — the natural stop that flag once requested. If it is supplied, `/land-branch`
reports the removal notice and continues.)

`/land-branch` handles the pipeline: git-push → gh-pr-create → gh-pr-review → **STOP at a
merge-ready PR**. It does not merge and does not push `master`.

### 15. Stop

Do **not** proceed to Phase N+1. Report completion and wait for the next instruction.

---

## Portability notes

This skill depends only on:

- `phase-ledger` skill — progress bookkeeping
- `code-review` skill — post-implementation review
- `land-branch` skill — final-phase branch landing pipeline
- `git-commit` skill — pre-flight checks and commit
- A `PlanM.md` that follows the `plan-create` template (Prerequisites, Goal, Steps, Checklist sections)
- `CHANGELOG.md` at the repo root
- CLAUDE.md for project-specific build/lint commands and key reference documents

It does **not** hardcode any project-specific files, tools, or source paths.
Those are read from CLAUDE.md during Step 2 of every invocation.
