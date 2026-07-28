# Plan 2.5 — plan-implement workflow and phase-review skill

> **Landed:** 0.2.5
> **Version target:** `0.2.5`
> **Depends on:** `0.2.4`

---

## Overview

Plan 2.5 delivers two new project skills: `plan-implement` (a Claude Code Workflow that runs all phases of a plan unattended) and `phase-review` (a standalone skill that verifies each phase delivered exactly what was planned). Together they eliminate the repetitive `/phase-implement 2.N-1 … /phase-implement 2.N-2 …` ceremony. The workflow runs a serial loop over phases — calling a phase-implement subagent and then a phase-review subagent for each — and stops immediately if phase-review raises a blocking finding (scope drift, incomplete delivery, failing or vacuous tests). When the workflow terminates, the orchestrating skill scouts current state and offers `AskUserQuestion` recovery options.

Plan 2.5 touches no optics library source. All deliverables are skill files (`.claude/skills/`), a workflow script (`.claude/workflows/`), and a shell script.

### Delivered vs. deferred

| | Plan 2.4 state | Plan 2.5 end state |
|---|---|---|
| Multi-phase automation | Manual `/phase-implement` per phase | `plan-implement` workflow loop with phase-review gate |
| Phase drift detection | None | `phase-review` skill: scope, completeness, test validity |
| Resume across sessions | `phase-ledger` only | `phase-ledger` (cross-session) + `resumeFromRunId` (in-session opt-in) |
| Auto-retry failed phases | N/A | Deferred — failure always stops and surfaces to user |
| Parallel phase execution | N/A | Deferred — phases are strictly serial by design |

### Unchanged behaviors

- `/phase-implement PLAN-PHASE` single-phase flow: SKILL.md and behavior unchanged
- `phase-ledger` read/write format (`.claude/progress/PlanN.md`): unchanged
- All existing skill invocation patterns: unchanged
- No changes to any Swift source file or `Package.swift`

---

## Non-Goals

- Auto-retry failed phases within the workflow (failure always surfaces to the user)
- Parallel phase execution (each phase commits; the next depends on the prior commit)
- Plugin approach (no new tools or slash command registrations required)
- Modifying `phase-implement` SKILL.md behavior (it remains the single-phase authority)
- Linting or reformatting skill markdown files not touched by this plan

---

## Risks & Mitigations

| Risk | Likelihood | Mitigation |
|---|---|---|
| Workflow JS API misuse (TypeScript annotations, `Date.now()`, unsupported calls) | Med | Read Workflow tool docs before writing; Phase 6 dry-run validates before tagging |
| Phase-implement subagent prompt underspecified — subagent fails to follow SKILL.md | Med | Phase 1 prompt template must be complete and self-contained; Phase 6 dry-run catches this |
| Phase-review scope check too aggressive — valid phases stopped by false-positive drift | Low | Scope violations start as warnings; blocking only on definitively out-of-bounds files |

---

## Global Constraints

- No changes to any Swift source file
- No changes to `Package.swift`
- Workflow script must be valid JavaScript — no TypeScript annotations, no `Date.now()`, no `Math.random()`, no argless `new Date()`
- Workflow phases must use a serial `for` loop (not `pipeline()`) because each phase commits and the next depends on the prior commit
- Skill `description:` frontmatter must be WHEN-only, third person, ≤ 500 chars
- `code-review` skill (low effort) run on every changed file before marking any phase complete

---

## Phases at a Glance

| # | Title | Delivers |
|---|---|---|
| 1 | Foundation | `parse-args.sh`; `plan-implement` SKILL.md skeleton with invocation contract and arg shape |
| 2 | Workflow script | `plan-implement.js` — phase discovery, serial loop, implement/review agents, structured return values |
| 3 | Phase-review skill | `phase-review` SKILL.md — scope, completeness, RunAllTests, test content scan, REVIEW_SCHEMA |
| 4 | Failure intervention | `plan-implement` SKILL.md post-workflow path: scout + AskUserQuestion recovery options |
| 5 | Final-phase push/PR/merge | `plan-implement` SKILL.md final-phase logic with `--pause-before-pr` / `--pause-before-merge` flags |
| 6 | Exports, Docs, CHANGELOG | Dry-run smoke test; update CLAUDE.md, PROJECT.md, `phase-implement` SKILL.md; CHANGELOG entries |
| 7 | Commit & Tag | `0.2.5` annotated tag |

---

## Decision Log

| ID | Decision | Context | Options considered | Outcome |
|---|---|---|---|---|
| D1 | Workflow tool (not `for-each` skill) for the phase loop | Phases span large contexts; need structured output and native resume | `for-each` sequential dispatch; Workflow tool; inline main-context loop | Workflow — native journal resume, structured JSON output, isolated subagent contexts |
| D2 | Serial `for` loop inside the workflow (not `pipeline()`) | Each phase commits; the next phase's subagent depends on the prior commit being present | `pipeline()` (overlapping stages); serial `for` loop | Serial `for` loop — `pipeline()` would start Phase N+1 before Phase N review completes |
| D3 | Push/PR/merge in the skill, not the workflow | `AskUserQuestion` unavailable inside workflow; pause flags require interactive checkpoints | Workflow handles everything; skill handles post-workflow steps | Skill handles final-phase steps — enables flag-controlled pause points |
| D4 | `phase-ledger` as cross-session baseline; `resumeFromRunId` as in-session optimization | `resumeFromRunId` is same-session only (per Workflow docs) | Rely only on journal; rely only on ledger; use both | Ledger read unconditionally at workflow start; `--resume wf_ID` is an opt-in in-session fast-path |

### D1 — Workflow tool for the phase loop

The `for-each` skill's sequential dispatch pattern was the first candidate. It works but accumulates all agent output in the orchestrating main context — after 5–7 phases of build logs, diffs, and review findings, the context approaches its effective limit. The Workflow tool solves this directly: each phase's subagents run in isolated contexts, the workflow journal provides granular in-session resume, and structured JSON schemas (`REVIEW_SCHEMA`) eliminate parsing fragility. The user also expressed a preference for building with workflows as the default automation pattern going forward.

### D2 — Serial `for` loop inside the workflow

The Workflow `pipeline()` function runs items with no barrier between stages — "Item A can be in stage 3 while item B is still in stage 1." For plan phases this is wrong: Phase N+1's subagent calls `BuildProject`, which depends on Phase N's Swift files being present and committed. A serial `for` loop with `await agent(...)` enforces strict ordering. Each `await` is also a natural resume checkpoint — the workflow journal caches each completed `agent()` call, so `resumeFromRunId` skips completed phases and restarts at the interrupted one.

### D3 — Push/PR/merge in the skill, not the workflow

The `AskUserQuestion` tool is unavailable inside workflow scripts. The `--pause-before-pr` and `--pause-before-merge` flags require interactive checkpoints. If the workflow handled push/PR/merge internally, it could never pause for user confirmation — it would always push and merge. Keeping the final-phase steps in the skill's post-workflow path means: the workflow terminates cleanly with `{status: 'COMPLETE', isFinalPhase: true}`, the skill receives that result in the main context, checks flags, and drives push/PR/merge with full `AskUserQuestion` capability.

### D4 — Dual-layer resume strategy

The Workflow `resumeFromRunId` mechanism replays cached `agent()` calls from the journal within the same session — granular (can resume mid-phase if an agent was in-flight) but strictly same-session. The `phase-ledger` records committed phases in `.claude/progress/PlanN.md` — coarser (phase-level) but cross-session and git-safe. The workflow reads the ledger at startup unconditionally, filters already-committed phases from `remaining`, and starts from the first incomplete phase. If the session is still alive and the user has the run ID, `--resume wf_abc123` replays completed `agent()` calls from the journal, avoiding re-running expensive phase subagents.

---

## Phase 1 — Foundation

### Goal

Create `parse-args.sh` and the `plan-implement` SKILL.md skeleton that establish the invocation contract and arg shape before any implementation logic is added.

### Interfaces

- **Consumes:** `.claude/skills/phase-implement/scripts/parse-args.sh` (pattern reference for script structure)
- **Produces:** `.claude/skills/plan-implement/scripts/parse-args.sh`; `.claude/skills/plan-implement/SKILL.md` (skeleton)

### Prerequisites

Plan 2.4 Phase 7 (Commit & Tag) checklist all `[x]`.

### Steps

1. Create `.claude/skills/plan-implement/scripts/parse-args.sh`. The script is self-contained — it derives `PLAN_FILE` and `VERSION` from `PLAN` without calling other scripts. It outputs one shell variable per line so the caller can `eval` the output:

   ```bash
   #!/usr/bin/env bash
   # Usage: bash parse-args.sh <PLAN> [--end-phase N] [--pause-before-pr]
   #                           [--pause-before-merge] [--resume wf_ID]
   # Outputs PLAN, PLAN_FILE, VERSION, END_PHASE, PAUSE_BEFORE_PR,
   #         PAUSE_BEFORE_MERGE, RESUME_RUN_ID — one per line, shell-quoted.

   PLAN="" END_PHASE="" PAUSE_BEFORE_PR=false PAUSE_BEFORE_MERGE=false RESUME_RUN_ID=""

   if [[ -z "$1" || "$1" == --* ]]; then
     echo "Error: PLAN argument required" >&2; exit 1
   fi
   PLAN="$1"; shift
   PLAN_FILE="Plan${PLAN}.md"

   case "$PLAN" in
     *[a-z]) letter="${PLAN: -1}"; num="${PLAN%[a-z]}"
             ord=$(( $(printf '%d' "'$letter") - 96 ))
             VERSION="0.${num}.${ord}" ;;
     *.*)    major="${PLAN%%.*}"; minor="${PLAN#*.}"; VERSION="0.${major}.${minor}" ;;
     *)      VERSION="0.${PLAN}.0" ;;
   esac

   while [[ $# -gt 0 ]]; do
     case "$1" in
       --end-phase)          END_PHASE="$2";        shift 2 ;;
       --pause-before-pr)    PAUSE_BEFORE_PR=true;  shift   ;;
       --pause-before-merge) PAUSE_BEFORE_MERGE=true; shift ;;
       --resume)             RESUME_RUN_ID="$2";    shift 2 ;;
       *) echo "Unknown arg: $1" >&2; exit 1 ;;
     esac
   done

   printf 'PLAN=%q\nPLAN_FILE=%q\nVERSION=%q\nEND_PHASE=%q\n' \
     "$PLAN" "$PLAN_FILE" "$VERSION" "$END_PHASE"
   printf 'PAUSE_BEFORE_PR=%s\nPAUSE_BEFORE_MERGE=%s\nRESUME_RUN_ID=%q\n' \
     "$PAUSE_BEFORE_PR" "$PAUSE_BEFORE_MERGE" "$RESUME_RUN_ID"
   ```

2. Create `.claude/skills/plan-implement/SKILL.md` skeleton:

   - Frontmatter: `name: plan-implement`, WHEN-only `description:` ≤ 500 chars
   - **Invocation** section: syntax and four usage examples:

     ```bash
     /plan-implement 2.5                           # all remaining phases
     /plan-implement 2.5 --end-phase 3             # stop after Phase 3 committed
     /plan-implement 2.5 --pause-before-pr         # stop before push/PR
     /plan-implement 2.5 --resume wf_abc123        # resume from workflow journal
     ```

   - **Parse args** step: `bash .claude/skills/plan-implement/scripts/parse-args.sh <args>`
   - Placeholder sections:
     - `## Invoke the Workflow` — `<!-- Phase 2 fills this in -->`
     - `## On Workflow Completion` — `<!-- Phase 4 fills this in -->`
     - `## Final-phase push/PR/merge` — `<!-- Phase 5 fills this in -->`
   - **Resume** stub: one-line note pointing to the cross-session and in-session paths (Phase 4 fills in detail)

3. Make `parse-args.sh` executable:

   ```bash
   chmod +x .claude/skills/plan-implement/scripts/parse-args.sh
   ```

### Checklist

- [x] `parse-args.sh` outputs all seven variables for: `2.5`, `2.5 --end-phase 3`, `4a --pause-before-pr`, `2.5 --resume wf_abc123`
- [x] SKILL.md frontmatter present with WHEN-only description ≤ 500 chars
- [x] SKILL.md invocation section present with four usage examples
- [x] SKILL.md has three placeholder sections (Workflow, Completion, Final-phase)
- [x] `parse-args.sh` is executable (`chmod +x`)
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `code-review` skill (low effort) run; violations fixed

---

## Phase 2 — Workflow script

### Goal

Write `plan-implement.js` — the complete workflow loop that discovers remaining phases from the ledger and plan file, runs a serial implement/review loop for each phase, and returns structured results.

### Interfaces

- **Consumes:** `.claude/skills/plan-implement/SKILL.md` skeleton (Phase 1); `.claude/skills/phase-implement/SKILL.md` (referenced in subagent prompts); `.claude/skills/phase-review/SKILL.md` (stub — full content arrives Phase 3)
- **Produces:** `.claude/workflows/plan-implement.js`; updated `## Invoke the Workflow` section in `plan-implement` SKILL.md

### Prerequisites

Phase 1 checklist all `[x]`.

### Steps

1. Create `.claude/workflows/plan-implement.js`. The file must begin with a pure-literal `meta` object:

   ```javascript
   export const meta = {
     name: 'plan-implement',
     description: 'Run all remaining phases of a plan unattended with per-phase review gate',
     phases: [
       { title: 'Discover', detail: 'read ledger and plan file to find remaining phases' },
       { title: 'Implement', detail: 'phase-implement subagent for each phase' },
       { title: 'Review', detail: 'phase-review subagent verifies each commit' },
     ],
   }
   ```

2. Define JSON schemas after `meta` (plain JS objects, no type annotations):

   ```javascript
   const LEDGER_SCHEMA = {
     type: 'object',
     properties: {
       completedPhases: { type: 'array', items: { type: 'string' } },
     },
     required: ['completedPhases'],
   }

   const PHASES_SCHEMA = {
     type: 'object',
     properties: {
       phases: {
         type: 'array',
         items: {
           type: 'object',
           properties: {
             id: { type: 'string' },
             title: { type: 'string' },
             isFinal: { type: 'boolean' },
           },
           required: ['id', 'title', 'isFinal'],
         },
       },
     },
     required: ['phases'],
   }

   const REVIEW_SCHEMA = {
     type: 'object',
     properties: {
       verdict: { type: 'string', enum: ['PASS', 'FAIL'] },
       findings: {
         type: 'array',
         items: {
           type: 'object',
           properties: {
             category: {
               type: 'string',
               enum: ['scope', 'completeness', 'test-validity', 'test-failure'],
             },
             severity: { type: 'string', enum: ['blocking', 'warning'] },
             description: { type: 'string' },
             file: { type: 'string' },
             evidence: { type: 'string' },
           },
           required: ['category', 'severity', 'description'],
         },
       },
     },
     required: ['verdict', 'findings'],
   }
   ```

3. Write the script body:

   ```javascript
   // Discover: read ledger and plan file in parallel (barrier justified —
   // both results needed before the loop can start).
   phase('Discover')
   const [ledger, planData] = await parallel([
     () => agent(
       `Run: cat "$(git rev-parse --show-toplevel)/.claude/progress/Plan${args.plan}.md" 2>/dev/null || echo "[]"\n` +
       `Parse the output as a list of completed phase IDs (lines beginning with "Phase ").\n` +
       `If the file is absent or empty, return completedPhases: [].`,
       { schema: LEDGER_SCHEMA, label: 'ledger', phase: 'Discover' }
     ),
     () => agent(
       `Read Plan${args.plan}.md at the repo root.\n` +
       `Return the ordered list of ALL phases (including Exports and Commit & Tag).\n` +
       `For each phase, provide its id (Dewey-decimal string), title, and isFinal: true only for the last phase (Commit & Tag).`,
       { schema: PHASES_SCHEMA, label: 'parse-plan', phase: 'Discover' }
     ),
   ])

   if (!ledger || !planData) {
     return { status: 'DISCOVER_ERROR', plan: args.plan }
   }

   let remaining = planData.phases
     .filter(p => !ledger.completedPhases.includes(p.id))

   if (args.endPhase) {
     remaining = remaining.filter(p => p.id <= args.endPhase)
   }

   if (remaining.length === 0) {
     log('All phases already complete per ledger.')
     return { status: 'COMPLETE', completedPhases: [], isFinalPhase: false }
   }

   log(`Running ${remaining.length} phase(s): ${remaining.map(p => p.id).join(', ')}`)

   // Serial loop — each phase must commit before the next begins.
   for (const p of remaining) {
     phase('Implement')
     const impl = await agent(
       `Read and follow .claude/skills/phase-implement/SKILL.md, with one exception: skip Step 8a entirely.\n` +
       `Do not push, create a PR, or merge — the orchestrating skill handles that.\n` +
       `Plan: ${args.plan}  Phase: ${p.id}`,
       { label: `impl:${p.id}` }
     )
     if (!impl) {
       return { status: 'AGENT_ERROR', phase: p.id, stage: 'implement' }
     }

     phase('Review')
     const review = await agent(
       `Read and follow .claude/skills/phase-review/SKILL.md exactly.\n` +
       `Plan: ${args.plan}  Phase: ${p.id}`,
       { schema: REVIEW_SCHEMA, label: `review:${p.id}` }
     )
     if (!review || review.verdict !== 'PASS') {
       return {
         status: 'STOPPED',
         phase: p.id,
         findings: review?.findings ?? [],
       }
     }

     log(`Phase ${p.id} PASS — ${p.title}`)
   }

   const lastPhase = remaining[remaining.length - 1]
   return {
     status: 'COMPLETE',
     completedPhases: remaining.map(p => p.id),
     isFinalPhase: lastPhase.isFinal,
   }
   ```

4. Update `## Invoke the Workflow` in `plan-implement` SKILL.md:

   ```text
   Parse args:
     eval "$(bash .claude/skills/plan-implement/scripts/parse-args.sh <args>)"

   Invoke:
     If RESUME_RUN_ID is non-empty:
       Workflow({name: 'plan-implement', args: {plan: PLAN, endPhase: END_PHASE,
                pauseBeforePR: PAUSE_BEFORE_PR, pauseBeforeMerge: PAUSE_BEFORE_MERGE},
                resumeFromRunId: RESUME_RUN_ID})
     Otherwise:
       Workflow({name: 'plan-implement', args: {plan: PLAN, endPhase: END_PHASE,
                pauseBeforePR: PAUSE_BEFORE_PR, pauseBeforeMerge: PAUSE_BEFORE_MERGE}})

   Print the workflow run ID prominently after launch so the user can use --resume
   if the session remains active after an interruption.
   ```

### Checklist

- [x] `meta` is a pure literal (no variables, computed values, or template strings)
- [x] Schemas defined as plain JS objects (no TypeScript annotations)
- [x] Discovery uses `parallel()` (barrier correct — both results needed before loop)
- [x] Phase loop is a serial `for` loop (not `pipeline()`)
- [x] Implement subagent prompt tells the subagent NOT to push/PR/merge
- [x] `STOPPED` return includes `phase` ID and `findings` array
- [x] `AGENT_ERROR` return includes `phase` ID and `stage`
- [x] `COMPLETE` return includes `isFinalPhase` boolean
- [x] No TypeScript annotations, no `Date.now()`, no `Math.random()`, no argless `new Date()`
- [x] `## Invoke the Workflow` section filled in `plan-implement` SKILL.md
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `code-review` skill (low effort) run; violations fixed

---

## Phase 3 — Phase-review skill

### Goal

Write the standalone `phase-review` SKILL.md so any agent can read it and verify that a single committed phase delivered exactly what was planned.

### Interfaces

- **Consumes:** Committed phase via `git diff HEAD~1 HEAD`; `PlanN.md` (Phase Steps + Checklist); `RunAllTests` MCP tool
- **Produces:** `.claude/skills/phase-review/SKILL.md`

### Prerequisites

Phase 2 checklist all `[x]`.

### Steps

1. Create `.claude/skills/phase-review/SKILL.md`. The skill documents:

   **Invocation:**

   ```bash
   /phase-review PLAN-PHASE
   # e.g. /phase-review 2.5-3
   # Parse with: bash .claude/skills/phase-implement/scripts/parse-args.sh <args>
   ```

   **Inputs the agent reads before any check:**
   - `git diff HEAD~1 HEAD --name-only` — files changed by this commit
   - `git diff HEAD~1 HEAD --stat` — change summary
   - Phase N's **Steps** and **Checklist** sections from `PlanN.md`

   **Check 1 — Scope:**

   For each file in `--name-only` output, determine whether it can be traced to the phase's Steps text. Files that are always exempt: `PlanN.md`, `CHANGELOG.md`, `.claude/progress/PlanN.md` (post-flight artifacts automatically updated by `phase-implement`).

   - **blocking**: changed file has no traceable justification anywhere in Steps
   - **warning**: file is tangentially related but not explicitly named in Steps

   **Check 2 — Completeness:**

   Read the phase's Checklist from `PlanN.md`. Every item must be `[x]`.
   - **blocking**: any item still `[ ]`

   Spot-check three checklist items: for each, open the file(s) that would satisfy the item and verify the artifact exists.
   - **blocking**: artifact claimed by a `[x]` item is absent from the code

   **Check 3 — Test validity:**

   Run `RunAllTests` (all targets). Any test failure is immediately **blocking** with `category: "test-failure"`.

   For each test file in the diff, read it and classify:
   - **blocking**: entire file has zero assertions, or all test methods disabled (`#if false`, `.skip()`)
   - **warning**: individual test method has zero assertions, or assertion of the form `XCTAssertTrue(true)` / `XCTAssertEqual(x, x)` (vacuous)

   **Verdict rule:**
   `verdict: "FAIL"` if any finding has `severity: "blocking"`. Otherwise `verdict: "PASS"`.
   Warnings are included in `findings` but do not affect the verdict.

   **Output (REVIEW_SCHEMA):**

   ```json
   {
     "verdict": "PASS",
     "findings": [
       {
         "category": "scope",
         "severity": "blocking",
         "description": "Sources/Foo/Bar.swift changed but not mentioned in Phase Steps",
         "file": "Sources/Foo/Bar.swift",
         "evidence": "git diff --name-only: Sources/Foo/Bar.swift"
       }
     ]
   }
   ```

   **Extensibility note:** The check list is a living catalogue. New failure modes discovered in practice should be added as new numbered checks. Existing check numbers must not be renumbered.

2. Make `description:` frontmatter WHEN-only, third person, ≤ 500 chars.

### Checklist

- [x] SKILL.md frontmatter complete (name, description WHEN-only ≤ 500 chars)
- [x] Invocation section with parse-args command
- [x] All three checks documented with blocking/warning criteria
- [x] Scope exemptions listed explicitly (PlanN.md, CHANGELOG.md, progress ledger)
- [x] Verdict derivation rule stated explicitly
- [x] REVIEW_SCHEMA shown verbatim
- [x] Extensibility note present
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `code-review` skill (low effort) run; violations fixed

---

## Phase 4 — Failure intervention path

### Goal

Complete `plan-implement` SKILL.md with the post-workflow failure handling: when the workflow returns `STOPPED` or `AGENT_ERROR`, scout current state and present recovery options via `AskUserQuestion`.

### Interfaces

- **Consumes:** `.claude/skills/plan-implement/SKILL.md` (Phases 1–2 skeleton); `scout` skill (pattern reference)
- **Produces:** Updated `## On Workflow Completion` and `## Resume` sections in `plan-implement` SKILL.md

### Prerequisites

Phase 3 checklist all `[x]`.

### Steps

1. Fill in `## On Workflow Completion` in `plan-implement` SKILL.md with three cases:

   **`status: 'DISCOVER_ERROR'`:**
   Report that the ledger or plan file could not be read. Ask user to verify `PlanN.md` exists and the plan identifier is correct.

   **`status: 'AGENT_ERROR'`:**
   Report which phase's subagent returned null. Offer:
   - **Retry** — re-run `/plan-implement PLAN`; the ledger will skip committed phases
   - **Abort** — stop; investigate manually

   **`status: 'STOPPED'`:**
   1. Print `phase` ID and all `findings` from the return value, grouped by severity.
   2. Dispatch a Scout subagent (via `Agent` tool):

      > "Read:
      > 1. `git log --oneline -5`
      > 2. `git diff HEAD --stat` (any uncommitted changes)
      > 3. `PlanN.md` — Phase [N]'s Steps and Checklist
      >
      > Return:
      > (a) whether Phase [N]'s Checklist is fully marked `[x]`
      > (b) files changed (from git log) vs. the Steps scope — any unexpected files?
      > (c) one-sentence summary of what most likely went wrong
      >
      > Do NOT edit any files."

   3. Present the scout summary alongside the review findings.
   4. Call `AskUserQuestion` with options:
      - **Fix and continue** — "Fix the issue, then re-run `/plan-implement PLAN` to resume from this phase (ledger will skip prior phases)."
      - **Override (warning-only findings)** — "The finding is a false positive. Mark Phase [N] complete in the ledger manually, then re-run." *(Only offer this option when ALL blocking findings have been cleared — i.e. all remaining are warnings only.)*
      - **Abort** — "Stop here. Investigate and restart manually."

   **`status: 'COMPLETE'`:** proceed to `## Final-phase push/PR/merge` (Phase 5 fills that in).

2. Fill in the `## Resume` section with:
   - Cross-session: re-run `/plan-implement PLAN` — ledger auto-skips committed phases
   - Same-session: re-run `/plan-implement PLAN --resume wf_ID` (run ID printed at launch) — journal replays completed agent calls instantly

### Checklist

- [x] `## On Workflow Completion` covers all four status codes (`DISCOVER_ERROR`, `AGENT_ERROR`, `STOPPED`, `COMPLETE`)
- [x] `STOPPED` path dispatches a Scout subagent with the specified prompt
- [x] `AskUserQuestion` Override option gated on warning-only (no blocking) findings
- [x] `## Resume` documents both cross-session (ledger) and same-session (run ID) paths
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `code-review` skill (low effort) run; violations fixed

---

## Phase 5 — Final-phase push/PR/merge

### Goal

Complete `plan-implement` SKILL.md with the final-phase sequence (push → PR → review → merge) and the `--pause-before-pr` / `--pause-before-merge` flags.

### Interfaces

- **Consumes:** `.claude/skills/plan-implement/SKILL.md` (Phase 4); `git-push`, `gh-pr-create`, `gh-pr-review`, `gh-pr-merge` skills
- **Produces:** Updated `## Final-phase push/PR/merge` section in `plan-implement` SKILL.md

### Prerequisites

Phase 4 checklist all `[x]`.

### Steps

1. Fill in `## Final-phase push/PR/merge` in `plan-implement` SKILL.md. This section runs only when `status: 'COMPLETE'`.

   ```text
   If isFinalPhase is false (--end-phase was set or Commit & Tag not yet reached):
     Report the completed phase IDs. Stop — do not push or create a PR.
     Tell the user to re-run /plan-implement to continue.

   If isFinalPhase is true:

     if PAUSE_BEFORE_PR is true:
       Report: "All phases committed. Run /git-push and /gh-pr-create when ready."
       Stop.

     Invoke /git-push.
     Invoke /gh-pr-create.

     if PAUSE_BEFORE_MERGE is true:
       Report: "PR created: <URL>. Run /gh-pr-review and /gh-pr-merge when ready."
       Stop.

     Invoke /gh-pr-review.
     Fix any Must-fix violations, re-push, re-run /gh-pr-review until clean.
     Invoke /gh-pr-merge.
     (gh-pr-merge creates the annotated version tag on the master merge commit.)
   ```

### Checklist

- [x] `isFinalPhase: false` case handled — report and stop, no push
- [x] `--pause-before-pr` stop documented with exact message and next-step instructions
- [x] `--pause-before-merge` stop documented with exact message and PR URL and next-step instructions
- [x] Full-auto path includes the `/gh-pr-review` Must-fix loop before merge
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `code-review` skill (low effort) run; violations fixed

---

## Phase 6 — Exports, Docs, CHANGELOG

### Goal

Verify the skills work via a dry-run smoke test, update all reference documents, and record CHANGELOG entries for all phases.

### Prerequisites

Phase 5 checklist all `[x]`.

### Steps

1. **Dry-run smoke test.**

   a. Create `PlanSmoke.md` at the repo root — a two-phase plan:
      - Phase 1: create a file `.claude/test-plans/smoke-output.txt` with content "hello"
      - Phase 2: edit `smoke-output.txt` AND also touch a file not mentioned in its Steps (planted scope violation)

   b. Invoke `/plan-implement Smoke --end-phase 2`.

   c. Verify:
      - Phase 1 completes, passes review, smoke-output.txt exists in the commit.
      - Phase 2's review detects the planted scope violation as a blocking finding and returns `status: 'STOPPED'`.
      - The skill presents the Scout summary and `AskUserQuestion` recovery options.

   d. Delete `PlanSmoke.md` after the test passes. Ensure it is not committed.

2. Update `CLAUDE.md`:
   - Add `/plan-implement` as the primary invocation for multi-phase runs, alongside `/phase-implement`.

3. Update `.claude/PROJECT.md` Skill Configuration table — add two rows:
   - `plan-implement` — "Drives all phases of a plan end-to-end via Workflow; per-phase review gate"
   - `phase-review` — "Verifies a committed phase delivered exactly what was planned (scope, completeness, test validity)"

4. Add note to `.claude/skills/phase-implement/SKILL.md` near the top:
   > For running multiple phases unattended, prefer `/plan-implement`. This skill handles single phases only.

5. Run `/context-review`; resolve all Must-fix items before proceeding.
   - CLAUDE.md must remain a map (≤ 100 lines, no duplicated skill procedures).
   - All skill `description:` fields must be WHEN-only, third person, ≤ 500 chars.

6. Remove any stale skill references from CLAUDE.md.

7. Add CHANGELOG entries for Phases 1–6.

### Checklist

- [x] Dry-run smoke test passes: Phase 1 PASS, Phase 2 STOPPED on planted scope violation, AskUserQuestion shown
- [x] `PlanSmoke.md` deleted from repo root after test (not committed)
- [x] CLAUDE.md updated with `/plan-implement` mention
- [x] `.claude/PROJECT.md` skill table updated with `plan-implement` and `phase-review` rows
- [x] `.claude/skills/phase-implement/SKILL.md` has single-phase-only note
- [x] `/context-review` run; all Must-fix items resolved
- [x] Stale skill references removed from CLAUDE.md
- [x] CHANGELOG entries added for Phases 1–6
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `code-review` skill (low effort) run; violations fixed

---

## Phase 7 — Commit & Tag

### Goal

Create the final `0.2.5` commit. The annotated tag `0.2.5` is created by `gh-pr-merge` on the master merge commit — not here on the worktree branch.

### Prerequisites

Phase 6 checklist all `[x]`.

### Steps

1. `git status` — confirm working tree is clean. If any files remain uncommitted, stage and commit them now.
2. If a commit is needed, use this message:

   ```text
   Plan 2.5 · Phase 7 — Commit & Tag

   Delivers plan-implement (Workflow loop over all plan phases with per-phase
   review gate) and phase-review (standalone scope/completeness/test-validity
   verifier). Eliminates manual /phase-implement repetition for multi-phase plans.

   Co-Authored-By: Claude Sonnet 4.6 <noreply@anthropic.com>
   ```

3. Do **not** create a local tag. The `0.2.5` annotated tag is created by `gh-pr-merge`
   on the master merge commit after the PR lands.

### Checklist

- [x] Working tree clean (or final commit made with correct message format)
- [x] No local tag created on this branch
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `code-review` skill (low effort) run; violations fixed

---

## Open Questions

None — all interview groups A–G resolved before writing this plan.
