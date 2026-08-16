---
name: phase-implement
description: This skill should be used when the user asks to implement a single phase of a plan file end-to-end; accepts both date-slug labels (primary) and legacy Dewey-decimal labels.
metadata:
  tier: pack
  pack: plan-lifecycle
  invocation: discovered
---

# Phase Implement

> For running multiple phases unattended, prefer `/plan-lifecycle:plan-implement`. This skill handles single phases only.

Invoke as `/plan-lifecycle:phase-implement PLAN-PHASE` where PLAN is a date-slug label or a legacy Dewey-decimal
label, and PHASE is a Dewey-decimal ordinal. Both single-arg and two-arg forms are accepted.

Examples (date-slug — primary form):

- `/plan-lifecycle:phase-implement 2026-08-08-session-stats-1` → Phase 1 of plan `2026-08-08-session-stats`
- `/plan-lifecycle:phase-implement 2026-08-08-session-stats 1` → same, two-arg form
- `/plan-lifecycle:phase-implement 2026-08-08-session-stats 1.2` → Phase 1.2 of plan `2026-08-08-session-stats`

Examples (Dewey — legacy form, still resolves):

- `/plan-lifecycle:phase-implement 2-1` → Phase 1 of Plan 2
- `/plan-lifecycle:phase-implement 2.1-1.2` → Phase 1.2 of Plan 2.1

Parse the arguments by running:

```bash
bash "${CLAUDE_SKILL_DIR}/scripts/parse-args.sh" <args>
# e.g. bash "${CLAUDE_SKILL_DIR}/scripts/parse-args.sh" 2026-08-08-session-stats-1
# outputs: PLAN=2026-08-08-session-stats  PHASE=1
```

Use the printed PLAN and PHASE values for all subsequent steps.
If PLAN and PHASE are not provided, infer them from the user's most recent message or ask.

---

## Pre-flight

### 0. Verify the worktree branch

Before anything else, run the branch-discipline pre-flight gate. `--rebase` also rebases the
worktree branch onto the latest `origin/master` so work never starts from a stale base:

```bash
harness exec enforce-worktree-branch.sh --preflight --rebase
```

If it exits non-zero, **HALT immediately and await instructions** — do not read, edit, build,
or commit. A non-zero exit means the tree is detached/on the wrong branch, or the rebase onto
master failed (dirty tree, fetch failure, or conflicts — the rebase is aborted and the tree
restored). Do not attempt to resolve it yourself. This guarantees the session is on the branch
that owns the requested plan's commits, current with master, before any work begins. (In the
primary clone the gate reports N/A and passes.)

**Assert clean working tree.** Before doing anything else, also run:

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

**Unattended runs (invoked by `plan-lifecycle:plan-implement`):** Skip this step entirely — `plan-lifecycle:plan-implement`
already ran the bug enumeration at pre-launch; re-scanning the full store once per phase adds
O(phases) latency for no new signal (bug `1110ef3` class).

Use the kind-scoped, ref-based bug enumeration (a bug view, never a plan view — the
delineation contract, D6; `git bug ls`'s bleve index is stale/incomplete on git-bug
0.10.1 and is never used for a listing):

```bash
harness exec plan-bug-enumerate.sh --kind bug
```

Include the open bug list in the pre-flight summary so any relevant deferred issues are visible before implementation begins. Do not fix out-of-scope bugs — note them only.

### 2. Verify plan file is on this branch

```bash
bash "${CLAUDE_SKILL_DIR}/scripts/check-plan-file.sh" "${PLAN}"
```

If it exits non-zero, stop immediately. The missing plan file means this session is on the wrong branch. Report the mismatch and tell the user to invoke `/plan-lifecycle:phase-implement` from the session whose branch owns the plan file for `${PLAN}`. Do not proceed, create the file, or copy it from another branch.

### 3. Check the ledger

Invoke the `plan-lifecycle:phase-ledger` skill. The ledger is the **git-bug graph** (Plan
`2026-07-28-plans-as-a-git-bug-backed-crdt-dag`, Phase 5): any phase whose
`phase/<slug>:<state>` label is already `complete` is in git — skip it. Resume at the
first not-complete phase in dependency order (the `plan-lifecycle:phase-ledger` skill shows the
`plan-project.sh ready` read). The `.claude/progress/*` file ledger is retired.

### 4. Dispatch the Phase Scout

**Unattended runs (invoked by `plan-lifecycle:plan-implement`):** The workflow pre-dispatches the scout and
injects the brief directly into your prompt between `--- BEGIN BRIEF ---` and `--- END BRIEF ---`
markers. Skip this step entirely — the brief is already in your context. **The brief is YOUR
INPUT, not your output. Do not return it. Continue immediately to Step 5.**

**Interactive runs only (invoked directly via `/plan-lifecycle:phase-implement`):**

Dispatch a Phase Scout agent before reading any documents yourself. The scout reads the full orientation corpus and returns a compact phase brief. The orchestrating agent uses the brief exclusively — do not accumulate the raw reference documents in your own context.

The Phase Scout prompt is in `references/scout-brief-spec.md`. Read it and substitute `[PLAN]` and `[PHASE]` with the values parsed from the arguments.

After the scout returns, use only the brief for all subsequent steps. Do not read CLAUDE.md, Plan[PLAN].md, or any reference document yourself. (This implements the Scout pattern — see the `core:scout` skill for the canonical template and brief field design rules.)

**In both modes:** the scout brief is input to your implementation — not your output. Returning
the scout brief as your final text is always wrong. The workflow verifies a commit, not a brief.

### 5. Verify prerequisites

Read the scout's `PREREQUISITES_MET` field.

- `yes` → proceed to Step 6.
- `no` → **stop and report** the unchecked items listed in the brief. Do not proceed until they are resolved.

If the brief indicates the codebase state conflicts with a checked item (e.g. a file is missing but marked `[x]`):
**stop and report the discrepancy**. Ask the user how to proceed before making any changes.

### 6. Surface ambiguities

Before writing any code, ask the user about anything in Phase N that is:

- Not specified
- Contradictory
- A genuine design choice the plan leaves open

One targeted question beats proceeding on a wrong assumption.

**Unattended runs (invoked by `plan-lifecycle:plan-implement`):** Skip this step entirely. Proceed with the most conservative reasonable interpretation of anything unspecified or ambiguous. Note each assumption in the commit message body.

### 6.5. Write failing judge tests *(judged phases only; skip when JUDGE_PRESENT is exempt)*

1. Write `@Test` functions (or law-verify entries) with the exact names listed in the scout's
   `JUDGE:` field. Do not write any implementation code in this step.
2. Run `RunAllTests`. Every judge test must fail. If any judge test passes before implementation:
   - The test does not assert the right property — revise it, or
   - The feature already exists — stop and report to the user.
   Resolve before continuing.
3. Commit as:

   ```text
   Plan <PLAN> · Phase <PHASE> · Judge — RED
   ```

   This commit contains only the judge test files. No implementation code is included.

**Two-commit shape for judged phases:**

```text
Plan 2026-08-09-foo · Phase 2 · Judge — RED    ← judge tests only; all failing
Plan 2026-08-09-foo · Phase 2 — Implement Foo  ← implementation; judge tests now GREEN
```

The phase-ledger records completion on the GREEN commit. The RED commit is git-verifiable proof
the judge was valid before implementation began: a reader can check out the RED SHA and confirm
every `@Test` function named in the `### Judge` section fails before any implementation exists.

---

## Handoff — implementation

State these points explicitly before writing any code:

> Pre-flight complete. Implementing Phase N of Plan M: [phase title].
> Prerequisites verified. Proceeding with the Steps section of the phase.

Then follow the **Steps** section of Phase N exactly. Where the plan provides
code examples, treat them as the canonical implementation.

Do not add features, abstractions, or error handling beyond what the phase explicitly requires.

After writing each Swift file:

1. Run `XcodeRefreshCodeIssuesInFile` and fix any type errors before moving on.
2. Run the project-rules linter on the file — cheap after the first build, catches coding-standard
   violations (no-Any, no-@escaping, untyped throws, zero-param-func, top-level func, etc.)
   before the expensive code-review agent dispatch:

   ```bash
   harness exec run-project-rules.sh <path/to/the/file.swift>
   ```

   Fix all violations immediately. A file with linter output must not proceed to code-review.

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

**GREEN gate (judged phases only; skip when JUDGE_PRESENT is exempt):** After `BuildProject`
reports clean, run `RunAllTests`. Every test named in the scout's `JUDGE:` field must pass.
A failing judge test at this point is a phase-completion blocker — not a deferred bug and
not an out-of-scope finding. Fix the implementation until every judge test passes before
proceeding to Step 8.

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

Invoke the `swift:code-review` skill at **low effort** against every file changed by this phase.
Fix all violations before proceeding — apply the reflect-before-fix rule from Step 7:
diagnose the shared cause across the findings, then fix them together. When code-review
returns "No violations found," continue immediately to Step 10 — do not wait for user
acknowledgement.

### 9. File deferred findings

Any out-of-scope findings from the code-review report must be filed as bugs before continuing. For each:

```bash
harness exec issue-create.sh \
  --kind bug \
  --title "<SHORT TITLE>" \
  --body "Noticed during Plan $PLAN Phase $PHASE.\n\nFile: <file:line>\nIssue: <description>" \
  --label out-of-scope \
  --owner "<PLAN_SLUG>" \
  --resolution-path "Scope-out of $PLAN Phase $PHASE; address in a follow-on phase or plan" \
  --defer-horizon next-plan \
  --force-create
```

Suggested defaults:

- `--owner`: the current plan slug (e.g. `2026-08-10-actionable-bug-filing`)
- `--resolution-path`: `"Scope-out of [plan] Phase [N]; address in follow-on phase or plan"`
- `--defer-horizon`: `next-plan` (for out-of-scope) or `next-session` (for quick fixes)

Also, if any deliberate scope decisions were made during implementation — consciously choosing not to fix something to stay in scope — file each as a `deferred` bug now using the same template, substituting `--label deferred` and `--defer-horizon next-session`. Do not carry these forward silently.

If a correction recurred during this phase — a mistake you also hit in an earlier phase, or a repeat of user feedback — capture the underlying rule with `/meta:learning-capture "<lesson>" [tag]` so the next phase starts sharper. Capture the rule, not one-off facts or historical state.

### 10. Format and lint

Run the project's format and lint tools using the `FORMAT_LINT_COMMAND` field from the scout brief.
Both must report zero violations. Stage any auto-reformatted files as part of this phase's
commit — do not let formatting changes bleed into the next phase.

### 11. Mark the checklist

Post-cutover the phase checklist is a **projection** of the phase's status label, not
hand-edited state (Plan `2026-07-28-plans-as-a-git-bug-backed-crdt-dag`, D6). The
`plan-lifecycle:phase-ledger` skill (Step 13) flips the `phase/<slug>:complete` label and regenerates
`plans/<slug>.md`, so the `[x]` marker appears there automatically — do **not** hand-edit
the projected file.

**File-fallback only** (a not-yet-imported plan, `SOURCE=file`): change every `[ ]` in
Phase N's **Checklist** section to `[x]` in `plans/<file>`, altering no other phase's
checklist.

### 12. Update CHANGELOG.md

Prepend a new entry below `## [Unreleased]`. The entry format is in `references/changelog-template.md` — read it and populate for Phase N. Omit sections with no entries. Also update any overall-progress table at the bottom
of CHANGELOG.md to reflect the newly completed phase.

### 13. Commit

**Git-only phases (no working-tree file changes):** If this phase performed only git plumbing
operations (`git remote add`, `git fetch`, `git worktree add`, etc.) and produced no
working-tree file changes from the implementation steps, you MUST still produce a commit.
`CHANGELOG.md` (Step 12) and the plan file with `[x]` checklist marks (Step 11) are always
required phase artifacts — stage and commit them. A phase with zero staged files is never
a valid completion state; it always means a step was skipped.

Invoke the `vcs:git-commit` skill with:

- the files changed by this phase (plus `plans/<PLAN_FILE>` and `CHANGELOG.md` from Steps 11–12)
- title: `Plan <PLAN> · Phase <PHASE> — <Phase Title>`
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

Then invoke the `plan-lifecycle:phase-ledger` skill to record completion. It flips the phase's
`phase/<slug>:complete` status label in git-bug and regenerates the projected
`plans/<slug>.md` (Plan `2026-07-28-plans-as-a-git-bug-backed-crdt-dag`, D4/D6) — the
durable, cross-session resume trace. If that regeneration changed the projected file,
include it in this phase's commit (amend or fold it in) so the tree stays clean.

### 14. Land the branch to a merge-ready PR

Do **not** create a local tag here, do **not** merge, and do **not** push `master`. Claude's
landing path ends at a merge-ready PR; the maintainer merges, and only then does the bot push
the annotated tag ref on the master merge commit (`plan-tag-on-merge.sh`, `vcs:gh-pr-merge` Step 4).

After recording the phase-ledger entry, invoke `/vcs:land-branch`:

```text
/vcs:land-branch [flags]
```

Pass flags derived from the arguments supplied to this phase-implement invocation:

- `--pause-before-pr` — if the user requested a pause before PR creation
- `--pr-title TEXT` — if a custom PR title was requested
- `--pr-body TEXT` — if a custom PR body was requested

(`--pause-before-merge` has been retired: `/vcs:land-branch` no longer merges, so it always STOPs at
a merge-ready PR — the natural stop that flag once requested. If it is supplied, `/vcs:land-branch`
reports the removal notice and continues.)

`/vcs:land-branch` handles the pipeline: git-push → gh-pr-create → gh-pr-review → **STOP at a
merge-ready PR**. It does not merge and does not push `master`.

### 15. Stop

Do **not** proceed to Phase N+1. Report completion and wait for the next instruction.

---

## Portability notes

This skill depends only on:

- `plan-lifecycle:phase-ledger` skill — progress bookkeeping
- `swift:code-review` skill — post-implementation review
- `vcs:land-branch` skill — final-phase branch landing pipeline
- `vcs:git-commit` skill — pre-flight checks and commit
- A plan file that follows the `plan-lifecycle:plan-create` template (Prerequisites, Goal, Steps, Checklist sections)
- `CHANGELOG.md` at the repo root
- CLAUDE.md for project-specific build/lint commands and key reference documents

It does **not** hardcode any project-specific files, tools, or source paths.
Those are read from CLAUDE.md during Step 4 (Phase Scout) of every invocation.
