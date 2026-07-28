# Plan 2.12 — Meta-skills: Graph-Driven Skill Orchestration

> **Landed:** 0.2.12
> **Version target:** `0.2.12`
> **Depends on:** `0.2.9` (last tagged release; Plans 2.10–2.11 are skill-only and carry no version bump)

---

## Overview

This plan delivers four orchestration meta-skills (`x-reader`, `verify`, `plan-lifecycle`,
`land-branch`) plus a first-class principle distinguishing repeatable processes from AI-handled
ambiguity. Together they apply the graph-engineering patterns from the reference article (see
below) to the skill toolkit: a diamond for parallel verification, a scripted router for plan
state detection, and a pipeline for the branch-landing sequence.

No Swift source files are modified. All deliverables are `.claude/` skills, scripts, and
`CLAUDE.md` updates.

### Key reference

The ideas in this plan derive from the graph-engineering article published at:

```text
https://x.com/0xCodez/status/2079165300625330317
```

Fetch and read this article using the `/x-reader` skill created in Phase 1:

```text
/x-reader https://x.com/0xCodez/status/2079165300625330317
```

A distilled summary of its 14 principles lives permanently at:

```text
.claude/skills/x-reader/references/graph-engineering-with-claude.md
```

Implementers should read that file at the start of each phase for orientation.

### Delivered vs. deferred

> This plan delivers only `.claude/` skills — no Swift source changes. Domain-layer types (Lenses, Prisms, Traversals) are unchanged.

| Skill | Plan 2.12 end state |
|---|---|
| `x-reader` | New — wraps `mcp__xapi__` for posts and articles; ships article principle summary |
| `verify` | New — diamond: fans out `code-review`, `vision-consistency-review`, and optionally `phase-review`; tiered verdict |
| `plan-lifecycle` | New — scripted state detection + router |
| `land-branch` | New — push/PR/merge pipeline; `phase-implement` delegates its final path here |
| `gh-pr-review` | Updated — replaces direct `code-review` call with `/verify --effort low` |
| `phase-implement` | Updated — delegates final-phase branch landing to `land-branch` |
| General research skill | Deferred (future evolution of `x-reader`) |
| `law-verify` in `verify` | Deferred |

### Unchanged behaviors

- All existing skills continue to work unchanged through Phase 4.
- `code-review`, `vision-consistency-review`, and `phase-review` remain callable standalone.
- `plan-implement`, `git-commit`, `git-push`, `gh-pr-create`, `gh-pr-merge` are unchanged.
- Swift source, `Package.swift`, and all macro targets are untouched.

---

## Non-Goals

- No Swift source changes — this plan is skills only.
- No `Package.swift` dependency changes.
- No `law-verify` integration into `verify` (deferred).
- No general-purpose research skill — `x-reader` is scoped to X (Twitter) only.
- No migration of callers other than `phase-implement` and `gh-pr-review` unless Phase 5
  evaluation finds clear benefit.

---

## Risks & Mitigations

| Risk | Likelihood | Mitigation |
|---|---|---|
| `land-branch` interface misses `phase-implement` edge cases (e.g., `--pause-before-pr`) | Med | Keep `phase-implement`'s inline path as a fallback; remove only after Phase 5 confirms parity |
| `verify` called without enough context to determine what it's verifying | Med | Hard stop with clear error message; never degrade to partial verification silently |
| Diamond review dimension overlap (code-review and phase-review flag the same issue) | Low | Dedup at verdict synthesis; same issue in two dimensions is **one** finding |
| Article summary in x-reader misses key principles | Low | Summary must name all 14 ideas; implementers confirm by reading article directly via `/x-reader` |

---

## Global Constraints

- No Swift changes — every phase checklist omits Swift build steps (XcodeRefreshCodeIssuesInFile, BuildProject) but retains format, lint, and code-review gates.
- Script files must pass `shellcheck --severity=style` with zero errors or warnings.
- Skill `description:` fields: third-person, WHEN-only, ≤ 500 characters, no nuance clauses.
- Step numbering in all skill bodies: sequential integers only (0, 1, 2, …).
- Repeatable-process principle (D1) applies to every script and skill written in this plan.

---

## Phases at a Glance

| # | Title | Delivers |
|---|---|---|
| 1 | x-reader skill | `/x-reader`, article principle summary |
| 2 | verify skill | `/verify` diamond orchestrator, tiered verdict |
| 3 | plan-lifecycle skill | `/plan-lifecycle` scripted state router |
| 4 | land-branch skill | `/land-branch` push/PR/merge pipeline |
| 5 | Update callers | `phase-implement` delegates to `land-branch`; `gh-pr-review` uses `verify` |
| 6 | Principle embedding | Repeatable-process rule in `CLAUDE.md` and `skill-creator` standards |
| 7 | Exports, Docs, CHANGELOG | `skill-creator` for all new skills; CHANGELOG; skill graph; INDEX.md |
| 8 | Commit & Tag | `0.2.12` annotated tag |

> **Phase 0 — Housekeeping:** omitted — Plans 2.10 and 2.11 were skills-only with no trailing uncommitted changes; the `0.2.9` tag is correctly placed.

---

## Decision Log

| ID | Decision | Context | Options considered | Outcome |
|---|---|---|---|---|
| D1 | Repeatable processes are always scripted | AI is unreliable at identical repetition; scripts are exact | Prose steps vs. extracted scripts | Always script anything that must execute identically every invocation |
| D2 | `verify` accepts `--effort low\|full`; centralizes all review depth | Callers should not hardcode effort | Per-caller effort vs. centralized | Effort flag lives in `verify`; callers pass it through |
| D3 | `verify` hard-stops on missing context | Silent skips hide failures; partial verification is worse than none | Skip gracefully vs. hard stop | Hard stop with clear error message |
| D4 | `land-branch` covers all `phase-implement` edge cases before delegation | `phase-implement` inline path is kept until Phase 5 confirms parity | Immediate switch vs. parallel path | Parallel path during Phase 4; inline path removed in Phase 5 |
| D5 | Tiered verdict: Must-fix blocks; Should-fix fixes immediately; Informational files git-bug | Nothing silently dropped | Flat verdict vs. tiered | Three tiers; Informational always files a `git-bug` |
| D6 | Article embedded as principle summary, not verbatim text | Verbatim text is too large; principles are what matter | Full text vs. summary | 14-idea summary in `references/graph-engineering-with-claude.md` |

> **Note:** This plan delivers no Swift source changes. Decision Log subsections omit code example blocks; all decisions concern skill structure and process, not Swift API design.

### D1 — Repeatable processes are always scripted

Any step that must execute identically on every invocation belongs in a script or a
CLI tool, not in skill prose. AI models handle judgment and ambiguity well; they handle
repetition poorly. When a process is mechanical enough to specify completely in prose,
it is mechanical enough to specify as code.

Decision order when extracting a repeatable step:

1. Check whether a brew-installable CLI already does the job (`gh`, `jq`, `git-bug`, etc.) — call it directly.
2. If no suitable tool exists, write a script in `scripts/` and invoke it.
3. Never leave repeatable mechanics as prose steps.

### D2 — `verify` centralizes review depth via `--effort`

Callers invoke `verify` with `--effort low` (fast, appropriate for routine gate checks) or
`--effort full` (deep, for final-phase or PR-merge gates). The `--effort` flag is the single
point of control; no individual dimension skill re-exposes it.

### D3 — `verify` hard-stops when context is insufficient

If `verify` cannot determine what it is verifying (no `--phase`, no staged files, no
diff context), it exits with a descriptive error. It never runs a partial verification
and presents the result as complete. The caller must supply enough context.

### D4 — `land-branch` parallel path strategy

`phase-implement` keeps its inline push/PR/merge path until Phase 5 confirms that
`land-branch` handles all flags (`--pause-before-pr`, `--pause-before-merge`, dry-run mode).
Only then is the inline path removed.

### D5 — Tiered verdict with zero silent drops

- **Must-fix** — `verify` returns NO-GO; the caller is blocked.
- **Should-fix** — `verify` fixes the issue immediately (inline, before returning the verdict).
- **Informational** — `verify` surfaces the finding and files a `git-bug` entry; verdict is unaffected.

No finding from any dimension may be silently discarded.

### D6 — Article reference as 14-idea summary

The graph-engineering article (`https://x.com/0xCodez/status/2079165300625330317`) is
long-form. The reference file captures the essence of each of the 14 ideas in one sentence.
Implementers who need the full argument use `/x-reader` to fetch the live article; the
summary provides orientation without a network round-trip. The original URL is embedded
in the summary file so the source is always traceable.

---

## Phase 1 — x-reader skill

### Goal

Create the `x-reader` skill that wraps `mcp__xapi__` for fetching X posts and articles, and
ship a 14-idea summary of the graph-engineering article as a permanent skill reference.

### Interfaces

- **Consumes:** `mcp__xapi__get_posts_by_id` with `post.fields: article` (existing MCP tool)
- **Produces:** `.claude/skills/x-reader/skill.md`, `references/graph-engineering-with-claude.md`

### Prerequisites

Plan 2.9 Phase N (Commit & Tag) complete `[x]`.

### Steps

0. Run `/scout` with goal "read categories.md and the existing MCP tool list for xapi; summarise what post fields are available for article fetching." Use the scout summary for all subsequent steps — do not accumulate raw documents.

1. Create `.claude/skills/x-reader/` with `skill.md`.

   The skill must:
   - Accept a URL argument (X post URL or article URL)
   - Extract the post ID from the URL: the numeric segment after the last `/` in the path
   - Fetch via `mcp__xapi__get_posts_by_id` with `post.fields: article`
   - If the response contains an `article` field, return `article.plain_text`
   - If no article field, return the post text (`data.text`)
   - Hard stop with an error message if the post ID cannot be extracted or the API returns an error

2. Write the article principle summary to `.claude/skills/x-reader/references/graph-engineering-with-claude.md`.

   The file must:
   - Name the article title, author handle, and original URL: `https://x.com/0xCodez/status/2079165300625330317`
   - List all 14 ideas, each with a one-sentence essence (no more)
   - Highlight which ideas directly motivated this plan: ideas 7 (diamond), 8 (router), 14 (skill graph)

3. Register `x-reader` in `.claude/skills/skill-graph/references/categories.md` under the `util` category.

4. Run `/skill-review x-reader`. Fix all Must-fix findings before proceeding.

5. Run `/script-review` on any `.sh` files added. Fix all Must-fix findings.

### Checklist

- [x] `.claude/skills/x-reader/skill.md` exists with valid YAML frontmatter
- [x] `name: x-reader` matches directory name
- [x] URL → post ID extraction handled; error on invalid URL
- [x] Article fetch uses `post.fields: article`; falls back to post text when no article field
- [x] `references/graph-engineering-with-claude.md` exists and names all 14 ideas
- [x] Article title, author handle, and original URL (`https://x.com/0xCodez/status/2079165300625330317`) present in the summary file
- [x] Ideas 7, 8, and 14 are explicitly called out as motivating this plan
- [x] `x-reader` added to `categories.md` under `util`
- [x] `/skill-review x-reader` — zero Must-fix findings
- [x] `/script-review` on all `.sh` files — zero Must-fix findings (no .sh files added)
- [x] `swiftformat .` run; reformatted files staged (no Swift files changed)
- [x] `swiftlint` reports zero violations (no Swift files changed)
- [x] `code-review` skill (low effort) run on all new files; violations fixed

---

## Phase 2 — verify skill

### Goal

Create the `verify` skill implementing the diamond pattern: fan out `code-review`,
`vision-consistency-review`, and optionally `phase-review` in parallel; synthesize a
tiered verdict; file git-bugs for Informational findings; hard-stop on missing context.

### Interfaces

- **Consumes:** `code-review` skill, `vision-consistency-review` skill, `phase-review` skill (all existing)
- **Produces:** `.claude/skills/verify/skill.md`

### Prerequisites

Phase 1 checklist all `[x]`.

### Steps

0. Run `/scout` with goal "read the x-reader article summary at `.claude/skills/x-reader/references/graph-engineering-with-claude.md` and the skill files for code-review, vision-consistency-review, and phase-review; summarise their invocation interfaces and what they return." Use the scout summary exclusively.

1. Create `.claude/skills/verify/` with `skill.md`.

   The skill must accept:
   - `--effort low|full` (default: `low`)
   - `--phase PLAN-PHASE` (optional; e.g., `--phase 2.12/2`)
   - One or more file paths or a git diff context (how to obtain context is determined at invocation time)

   Hard-stop conditions (report error, do not proceed):
   - No staged files, no explicit file list, and no `--phase` — context is insufficient
   - `--phase` supplied but the referenced phase file does not exist

2. Implement the diamond fan-out.

   Fan out three dimensions in parallel (use `parallel-agents` or equivalent):
   - Dimension A: `/code-review --effort <effort>` on the relevant files
   - Dimension B: `/vision-consistency-review` on the relevant files
   - Dimension C: `/phase-review --phase <phase>` — **only when `--phase` is provided**; when absent, skip and note explicitly (not silently)

3. Implement tiered verdict synthesis.

   Collect findings from all dimensions. For each finding:
   - **Must-fix** — add to the blocking list; `verify` returns NO-GO after synthesis
   - **Should-fix** — fix inline immediately; re-invoke the affected standalone skill (e.g., `/code-review` or `/vision-consistency-review`) on the changed files to confirm the fix resolves the finding; then continue
   - **Informational** — surface in the report AND file a `git-bug` via `/log-bug`

   After all Should-fix items are resolved: return the final verdict (GO / NO-GO).
   Dedup findings that appear in multiple dimensions (same file + same issue = one finding).

4. Run `/skill-review verify`. Fix all Must-fix findings before proceeding.

### Checklist

- [x] `.claude/skills/verify/skill.md` exists with valid YAML frontmatter
- [x] `name: verify` matches directory name
- [x] Hard-stop on missing context (no files, no phase, no diff) — message is descriptive
- [x] Hard-stop when `--phase` file does not exist
- [x] Fan-out covers code-review, vision-consistency-review, and (conditional) phase-review
- [x] Absent `--phase` is surfaced explicitly in report (not silently skipped)
- [x] Must-fix → NO-GO; Should-fix → fixed inline before verdict; Informational → git-bug filed
- [x] Dedup across dimensions
- [x] `/skill-review verify` — zero Must-fix findings
- [x] `swiftformat .` run; reformatted files staged (no Swift files changed)
- [x] `swiftlint` reports zero violations (no Swift files changed)
- [x] `code-review` skill (low effort) run on all new files; violations fixed

---

## Phase 3 — plan-lifecycle skill

### Goal

Create the `plan-lifecycle` skill: a scripted plan-state detector that classifies a plan
as `missing | unreviewed | in-progress | complete` and routes to the appropriate sub-skill.

### Interfaces

- **Consumes:** `plan-review`, `plan-implement` skills; `plans/PlanN.md` files
- **Produces:** `.claude/skills/plan-lifecycle/skill.md`, `scripts/detect-plan-state.sh`

### Prerequisites

Phase 2 checklist all `[x]`.

### Steps

0. Run `/scout` with goal "list the existing plan-* skills and their invocation interfaces; note which plan states they handle." Use the scout summary exclusively.

1. Write `scripts/detect-plan-state.sh`.

   ```bash
   # Usage: detect-plan-state.sh <PLAN_NUMBER>
   # Outputs: MISSING | UNREVIEWED | IN_PROGRESS | COMPLETE
   ```

   State detection rules:
   - `MISSING` — `plans/Plan<N>.md` does not exist
   - `UNREVIEWED` — plan file exists; no phase has `[x]` in any checklist
   - `IN_PROGRESS` — at least one phase has `[x]` but at least one has `[ ]` or `[~]`
   - `COMPLETE` — every checklist item in every phase is `[x]`

2. Create `.claude/skills/plan-lifecycle/` with `skill.md`.

   The skill accepts `<PLAN_NUMBER>` and:
   - Runs `detect-plan-state.sh <PLAN_NUMBER>` to classify the plan
   - Routes based on the result:
     - `MISSING` → report error "Plan <N> does not exist"
     - `UNREVIEWED` → invoke `/plan-review <N>`
     - `IN_PROGRESS` → invoke `/plan-implement <N>` (resumes from the first incomplete phase)
     - `COMPLETE` → report "Plan <N> is complete" with the tag (if any)
   - Never performs routing logic in prose — all state detection is in the script

3. Run `/script-review` on `detect-plan-state.sh`. Fix all Must-fix findings.

4. Run `/skill-review plan-lifecycle`. Fix all Must-fix findings.

### Checklist

- [x] `scripts/detect-plan-state.sh` exists and is `shellcheck` clean
- [x] Script covers all four states: MISSING, UNREVIEWED, IN_PROGRESS, COMPLETE
- [x] State detection uses grep/awk on checklist markers — no AI involvement
- [x] `.claude/skills/plan-lifecycle/skill.md` exists with valid YAML frontmatter
- [x] `name: plan-lifecycle` matches directory name
- [x] Routing to sub-skills is explicit (not ambiguous prose)
- [x] `/script-review detect-plan-state.sh` — zero Must-fix findings
- [x] `/skill-review plan-lifecycle` — zero Must-fix findings
- [x] `swiftformat .` run; reformatted files staged (no Swift files changed)
- [x] `swiftlint` reports zero violations (no Swift files changed)
- [x] `code-review` skill (low effort) run on all new files; violations fixed

---

## Phase 4 — land-branch skill

### Goal

Create the `land-branch` skill encapsulating the full branch-landing pipeline:
`git-push → gh-pr-create → gh-pr-review → gh-pr-merge`. `phase-implement` will delegate
its final-phase path here once Phase 5 confirms parity.

### Interfaces

- **Consumes:** `git-push`, `gh-pr-create`, `gh-pr-review`, `gh-pr-merge` skills (all existing)
- **Produces:** `.claude/skills/land-branch/skill.md`

### Prerequisites

Phase 3 checklist all `[x]`.

### Steps

0. Run `/scout` with goal "read the invocation interfaces of git-push, gh-pr-create, gh-pr-review, and gh-pr-merge; list every flag that phase-implement currently passes to each." Use the scout summary exclusively.

1. Create `.claude/skills/land-branch/` with `skill.md`.

   The skill must accept all flags that `phase-implement` currently passes to the constituent skills:
   - `--pause-before-pr` — pause after push, before creating PR
   - `--resume-after-push` — resume a previously paused run starting from the PR-create step
   - `--pause-before-merge` — pause after PR review, before merge
   - `--resume-after-review` — resume a previously paused run starting from the merge step
   - `--dry-run` — log each step without executing (Phase 4 Step 0 scout must confirm whether `phase-implement` currently uses this flag; implement if present, explicitly omit if absent)
   - `--pr-title TEXT` and `--pr-body TEXT` — forwarded to `gh-pr-create`

   Sequence:
   1. `/git-push` (with branch divergence check)
   2. If `--pause-before-pr`: stop and report; caller must re-invoke with `--resume-after-push`
   3. `/gh-pr-create` (with title and body)
   4. `/gh-pr-review` (which invokes `/verify --effort low`)
   5. If `--pause-before-merge`: stop and report; caller must re-invoke with `--resume-after-review`
   6. `/gh-pr-merge`

2. Register `land-branch` in `.claude/skills/skill-graph/references/categories.md` under
   the `gitpr` category. Registration is required here — Phase 5 invokes `/land-branch`
   as a slash command, which requires the skill to be registered and resolvable before
   Phase 5 begins.

3. Run `/skill-review land-branch`. Fix all Must-fix findings.

### Checklist

- [x] `.claude/skills/land-branch/skill.md` exists with valid YAML frontmatter
- [x] `name: land-branch` matches directory name
- [x] All flags from `phase-implement`'s inline path are covered
- [x] `--pause-before-pr` and `--pause-before-merge` implemented as explicit stops
- [x] Sequence is: push → create → review (via verify) → merge
- [x] `land-branch` added to `categories.md` under `gitpr` (required before Phase 5 invokes it)
- [x] `/skill-review land-branch` — zero Must-fix findings
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `code-review` skill (low effort) run on all new files; violations fixed

---

## Phase 5 — Update callers

### Goal

Update `phase-implement` to delegate its final-phase branch-landing to `land-branch`, and
update `gh-pr-review` to replace its direct `code-review` call with `/verify --effort low`.
Evaluate other callers; migrate if clearly beneficial.

### Interfaces

- **Consumes:** `land-branch` (Phase 4), `verify` (Phase 2)
- **Produces:** Updated `phase-implement/skill.md`, `gh-pr-review/skill.md`

### Prerequisites

Phase 4 checklist all `[x]`.

### Steps

0. Run `/scout` with goal "read phase-implement/skill.md and gh-pr-review/skill.md; list every invocation of git-push, gh-pr-create, gh-pr-review, gh-pr-merge, and code-review with their arguments." Use the scout summary exclusively.

1. Update `phase-implement/skill.md`.

   In the final-phase section, replace the inline push/PR/merge sequence with:

   ```text
   /land-branch [flags derived from phase-implement arguments]
   ```

   Sequence within this step:
   a. Comment out (do not delete) the inline path.
   b. For each flag combination `phase-implement` could pass, verify parity:
      - If `--dry-run` was confirmed present by the Phase 4 scout: run
        `/land-branch --dry-run [flags]` and confirm the logged step sequence
        matches the inline path's steps in the same order.
      - If `--dry-run` was confirmed absent: read `land-branch/skill.md` directly
        and compare the sequence of sub-skill calls against the inline path for each
        flag combination.
      Parity means: same steps, same order, all pause/resume flag behaviors reproduced.
   c. Once all flag combinations confirm parity, delete the commented-out inline path.

2. Update `gh-pr-review/skill.md`.

   Replace the direct `/code-review` invocation with:

   ```text
   /verify --effort low
   ```

   Forward any effort override the caller supplied.

3. Evaluate other callers.

   Read the callers identified by `/scout`. For each direct `code-review` invocation
   outside `phase-implement` and `gh-pr-review`, determine whether replacing with
   `/verify` is clearly beneficial. Migrate only when the answer is unambiguously yes.
   Document the decision in a comment in the affected skill.

4. Run `/skill-review` on each modified skill. Fix all Must-fix findings.

### Checklist

- [x] `phase-implement` delegates final-phase path to `land-branch`
- [x] Parity confirmed for all flag combinations — `land-branch` reproduces inline path behavior for each
- [x] `phase-implement`'s inline path deleted after parity confirmed
- [x] `gh-pr-review` uses `/verify --effort low`
- [x] Other caller evaluation documented
- [x] `/skill-review` run on all modified skills — zero Must-fix findings
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `code-review` skill (low effort) run on all changed files; violations fixed

---

## Phase 6 — Principle embedding

### Goal

Embed the repeatable-process principle (D1) in `CLAUDE.md` and in `skill-creator`'s
standards so every future skill starts from the correct mental model.

### Interfaces

- **Consumes:** `CLAUDE.md`, `skill-creator/skill.md` and its references
- **Produces:** Updated `CLAUDE.md`, updated `skill-creator` references

### Prerequisites

Phase 5 checklist all `[x]`.

### Steps

0. Run `/scout` with goal "read CLAUDE.md and skill-creator/skill.md; identify where working guidelines and skill-body standards are stated." Use the scout summary exclusively.

1. Add to `CLAUDE.md` under **Working guidelines**:

   > **Repeatable-process principle:** Any step that must execute identically on every
   > invocation belongs in a script or a CLI tool — never in skill prose. AI handles
   > judgment and ambiguity; scripts handle repetition. Decision order: (1) use an
   > existing brew-installable CLI if available; (2) otherwise write a script in `scripts/`.

2. Add the same principle to `skill-creator`'s body-content check (the "Repeatable-process"
   row in the evaluation criteria), referencing `CLAUDE.md` for the canonical statement.
   Do not duplicate the full text — cross-reference only.

3. Run `/skill-review skill-creator`. Fix all Must-fix findings.

4. Run `/context-review`. Resolve all Must-fix items before proceeding.

### Checklist

- [x] Repeatable-process principle added to `CLAUDE.md` under Working guidelines
- [x] `skill-creator` references `CLAUDE.md` for the principle (no duplication)
- [x] `/skill-review skill-creator` — zero Must-fix findings
- [x] `/context-review` — zero Must-fix items
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `code-review` skill (low effort) run on all changed files; violations fixed

---

## Phase 7 — Exports, Docs, CHANGELOG

### Goal

Finalise skill registrations via `skill-creator`, update CLAUDE.md and CHANGELOG,
regenerate the skill invocation graph, and register Plan 2.12 in `plans/INDEX.md`.

### Interfaces

- **Consumes:** All skill directories; `skill-graph` skill; `plan-archive/scripts/plan-index.sh` (existing); `skill-creator` skill
- **Produces:** Skill files audited and updated via `/skill-creator`; updated `figures/skill-graph.*`; updated `categories.md`; updated `plans/INDEX.md`; CHANGELOG entries for Phases 1–6; updated CLAUDE.md

### Prerequisites

Phase 6 checklist all `[x]`.

### Steps

0. Run `/skill-creator` for each new and modified skill in SDO-compliance audit mode
   (skill files were written in Phases 1–4 and modified in Phase 5; this step confirms
   they meet all `skill-creator` standards and fixes any Must-fix findings before final
   export):

   ```text
   /skill-creator x-reader
   /skill-creator verify
   /skill-creator plan-lifecycle
   /skill-creator land-branch
   /skill-creator gh-pr-review
   /skill-creator phase-implement
   ```

1. Audit CLAUDE.md skill listings: verify all four new skills (and the two updated skills)
   appear with correct `description:` fields (third-person, WHEN-only, ≤ 500 chars, no
   nuance clauses). Add any missing entries.

2. Verify CLAUDE.md reference table — confirm no stale type or namespace names
   introduced by this plan remain in the Key reference documents table.

3. Remove any stale skill references from CLAUDE.md.

4. Run `/context-review`; resolve all Must-fix items before proceeding.

5. Add CHANGELOG entries for each of Phases 1–6. Verify all entries are accurate
   and none are missing.

6. Update `.claude/skills/skill-graph/references/categories.md`.

   - Add `verify` to `review`
   - Add `plan-lifecycle` to `plan`

   (`x-reader` registered under `util` in Phase 1 Step 3; `land-branch` registered
   under `gitpr` in Phase 4 Step 2.)

7. Run `/skill-graph` (full graph, no `--focus`). This regenerates `figures/skill-graph.*`.

8. Register Plan 2.12 in `plans/INDEX.md`:

   ```bash
   repo=$(git rev-parse --show-toplevel)
   bash "$repo/.claude/skills/plan-archive/scripts/plan-index.sh" \
       add 2.12 "Meta-skills: Graph-Driven Skill Orchestration" 0.2.12
   ```

9. Verify the rendered graph visually: all four new skills appear; new invocation edges are correct.

### Checklist

- [x] `/skill-creator` run for all four new skills (x-reader, verify, plan-lifecycle, land-branch)
- [x] `/skill-creator` run for both modified skills (gh-pr-review, phase-implement)
- [x] All new and modified skills have complete YAML frontmatter with third-person, WHEN-only `description:` field ≤ 500 chars
- [x] CLAUDE.md updated to list all four new skills; no stale entries
- [x] Stale skill references removed from CLAUDE.md
- [x] `/context-review` — zero Must-fix items
- [x] CHANGELOG entries added for all phases (1–6)
- [x] Any overall-progress tables in CHANGELOG.md updated
- [x] `categories.md` updated with `verify` and `plan-lifecycle` (`x-reader` registered in Phase 1; `land-branch` registered in Phase 4)
- [x] `/skill-graph` completes without error; `figures/skill-graph.png` renders cleanly
- [x] All four new skills visible in the rendered graph
- [x] `verify` shown invoking `code-review`, `vision-consistency-review`, and `phase-review`
- [x] `land-branch` shown invoking `git-push`, `gh-pr-create`, `gh-pr-review`, `gh-pr-merge`
- [x] `plan-lifecycle` shown invoking `plan-review` and `plan-implement`
- [x] Plan 2.12 registered in `plans/INDEX.md`
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `code-review` skill (low effort) run on all changed files; violations fixed

---

## Phase 8 — Commit & Tag

### Goal

Create the `0.2.12` release commit and annotated tag.

### Interfaces

- **Consumes:** Phase 7 Produces (updated skill files, CHANGELOG, CLAUDE.md, figures, INDEX.md)
- **Produces:** `0.2.12` annotated git tag

### Prerequisites

Phase 7 checklist all `[x]`.

### Steps

0. `git status` — confirm working tree is clean.
1. Stage any files not yet committed.
2. Commit with message:

   ```text
   Plan 2.12 · Phase 8 — Commit & Tag

   Delivers four meta-skills (x-reader, verify, plan-lifecycle, land-branch)
   that apply graph-engineering patterns to the skill toolkit. Adds the
   repeatable-process principle to CLAUDE.md and skill-creator standards.
   Updates phase-implement and gh-pr-review to use the new orchestration skills.

   Co-Authored-By: Claude Sonnet 4.6 <noreply@anthropic.com>
   ```

3. Tag:

   ```bash
   git tag -a 0.2.12 -m "Plan 2.12 complete — meta-skills: verify, plan-lifecycle, land-branch, x-reader"
   git log --oneline -1
   ```

### Checklist

- [x] Working tree clean
- [x] Commit created with correct message format
- [x] Tag `0.2.12` on HEAD
- [x] `git describe --tags HEAD` == `0.2.12`
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `code-review` skill (low effort) run on all changed files; violations fixed
