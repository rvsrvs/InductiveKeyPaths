---
name: context-review
description: This skill should be used when CLAUDE.md has grown, a skill description has changed, a hook may be stale, or the allow-list may be missing entries.
metadata:
  type: skill
allowed-tools: [Agent]
---

# Context Review

Audit the Claude setup against context-efficiency principles. Produces a prioritized findings table.

## Background: why context efficiency matters

Every token in CLAUDE.md, every skill description, and every memory entry loads on
**every turn**. Research (arXiv 2606.10209) measured a 91.6% → 71% task-completion
drop from oversized standing context. The three biggest offenders are:

1. **CLAUDE.md bloat**: procedures duplicated from skills — Claude reads both and may
   skip the skill because it thinks it already knows the procedure.
2. **SDO failures**: skill descriptions that describe HOW the skill works rather than
   WHEN to invoke it — Claude skips reading the skill body because the description
   already told it what to do.
3. **Stale memory**: phase-completion memories that load on every turn but contain
   only historical state that is now in git.

---

## Step 1 — Establish the project root

Run:
```bash
git rev-parse --show-toplevel
```

Use this result as `<root>` for all subsequent file paths. Never derive `.claude/`
paths from the main repo path when running in a worktree — each worktree has an
independent copy tracked separately by the Write tool.

---

## Dispatch

After Step 1 returns `<root>`, substitute that path into the agent prompts below and dispatch all five agents in parallel — this implements the `parallel-agents` pattern applied to multi-dimensional configuration review. Each agent prompt embeds the criteria for its assigned steps directly — agents do not need to read this SKILL.md. Do not run any step inline.

### Agent A — CLAUDE.md bloat (Step 2)

> You are an independent Claude configuration auditor. Do not edit any files.
>
> Read `<root>/CLAUDE.md`. Count its lines. Apply the following criteria:
>
> **Must fix** if any section:
> - Restates a procedure already defined in a skill body verbatim (should be a one-line pointer: "Use `/skill-name`").
> - Contains a full tool-by-tool reference table (should be a one-line principle).
> - Contains prohibited/allowed construct tables that belong in `coding-standards`.
> - Contains step-by-step workflows for phase implementation (belongs in `phase-implement`).
>
> **Should fix** if:
> - Line count exceeds 100 (target ≤ 80 for frequently-loaded config files).
> - Any code block spans more than 10 lines (likely a reference that belongs in a skill).
>
> **Informational** if:
> - CLAUDE.md does not include a worktree path discipline note (risk: context confusion between main repo and worktree `.claude/` paths).
>
> Return findings as: `Priority | Check | Item | Location`

### Agent B — SDO audit (Step 3)

> You are an independent Claude configuration auditor. Do not edit any files.
>
> Use Bash(find) to list all files at `<root>/.claude/skills/*/SKILL.md` and `<root>/.claude/commands/*.md`. Read each one and extract its `description:` frontmatter field. Apply the following criteria to every description found:
>
> **The SDO test**: Does this description tell me *when* to trigger the skill, or *what* it does? If it tells you what it does, agents skip the skill body and run a degraded version.
>
> **Must fix** if the description:
> - Does not begin with "This skill should be used when" (must be third-person trigger form)
> - Contains workflow steps, output format claims, tool names used internally
> - Contains capability lists: "supports X, Y, Z"; "reads, creates, searches, manages"
> - Uses HOW/WHAT verbs as the primary claim: "Produces", "Returns", "Runs", "Executes", "Verifies", "Checks", "Generates" — unless the phrase is "when X produces unexpected results" (observable predicate, not a capability claim)
> - Exceeds 500 characters
>
> **Should fix** if:
> - Nuance clauses dilute the trigger: "unless X", "except when Y", "or for Z"
> - Description is vague enough that any task could match it (too broad to be selective)
> - First-person or imperative form: "Use when…", "Invoke to…"
>
> **Informational** if:
> - Description is valid but could be tightened to an observable predicate (a state the user can see, not an action they intend to take)
>
> Return findings as: `Priority | Check | Item | Location`

### Agent C — Dispatch quality + Scout pattern (Steps 4 and 4b)

> You are an independent Claude configuration auditor. Do not edit any files.
>
> Use Bash(grep -rl "## Dispatch" `<root>/.claude/skills/`) to find skills with dispatch sections. Read each matching SKILL.md fully. Apply the following criteria to each skill found:
>
> **Step 4 — Verifier independence audit** (for skills whose name contains `verifier`, `checker`, `review`, or `audit`):
>
> **Must fix** if:
> - Frontmatter does not include `allowed-tools: [Agent]`
> - No `## Dispatch` section instructs the main agent to spawn a fresh Agent context
> - The skill body runs verification inline (e.g., calls `RunCodeSnippet` directly without a dispatch instruction)
>
> **Step 4b — Dispatch context audit (Scout pattern)** (for any skill with a `## Dispatch` section):
>
> **Must fix** if:
> - The orchestrating agent reads ≥ 3 large reference documents inline before dispatch, and those documents drive what to implement or check. Apply the Scout pattern: a scout subagent reads them and returns a compact brief; the orchestrator uses the brief, not the raw documents.
> - A dispatched subagent's prompt says "read [SKILL].md for the full checklist/criteria" with no embedded criteria at all — the subagent loads an entire skill body when targeted excerpts would suffice. (Telling an agent to read one specific *step* from a skill is acceptable.)
>
> **Should fix** if:
> - A `for-each` or parallel dispatch loop reads a shared classification file inside each per-item iteration rather than once before the loop.
> - A dispatched subagent is given ≥ 5 reference files covering distinct topics when the check only requires one or two.
>
> **Informational** if:
> - A skill dispatches a single subagent that reads one moderately large file — the overhead is acceptable.
>
> **Scout pattern applies when ALL of the following are true:** (1) orchestrator reads ≥ 3 large reference docs before dispatch, (2) content drives implementation or check behavior, (3) a compact brief gives the orchestrator everything it needs.
>
> Return findings as: `Priority | Check | Item | Location`

### Agent D — Hooks and allow list (Steps 5 and 6)

> You are an independent Claude configuration auditor. Do not edit any files.
>
> Read `<root>/.claude/settings.local.json`. Apply the following criteria:
>
> **Step 5 — Hooks configuration audit:**
>
> **Must fix** if:
> - No `PostToolUse` hook block exists at all.
> - A `swiftlint` command appears in `PostToolUse` — swiftlint is project-wide, flags semantic violations requiring code changes, and creates noise after every edit. It belongs as an explicit manual phase-gate step, not a hook.
>
> **Should fix** if:
> - The swiftformat hook does not use `|| true` (will fail the hook on parse errors in mid-edit files).
> - The hook does not filter to `.swift` files (runs on markdown, JSON, etc.).
> - The hook does not use `--quiet` (emits per-file output on every save).
>
> **Step 6 — Allow list coverage audit** (check `permissions.allow`):
>
> **Should fix** if any of these are absent: `mcp__xcode-tools__XcodeRead(*)`, `mcp__xcode-tools__XcodeGrep(*)`, `mcp__xcode-tools__XcodeGlob(*)`, `mcp__xcode-tools__XcodeLS(*)`, `mcp__xcode-tools__XcodeRefreshCodeIssuesInFile(*)`, `mcp__xcode-tools__RunCodeSnippet(*)`, `mcp__xcode-tools__DocumentationSearch(*)`, `Bash(git status*)`, `Bash(git log*)`, `Bash(git diff*)`, `Bash(swiftformat*)`.
>
> **Must fix** if any shell script referenced from a skill checklist (look for `bash .claude/skills/*/scripts/*.sh` patterns in skill bodies found via Bash(grep)) is absent from the allow list.
>
> Return findings as: `Priority | Check | Item | Location`

### Agent E — Memory hygiene + worktree discipline (Steps 7 and 8)

> You are an independent Claude configuration auditor. Do not edit any files.
>
> Find the project memory directory from your system prompt's auto-memory section. Read `MEMORY.md` in that directory and every memory file it indexes. Also read `<root>/CLAUDE.md` and `<root>/.claude/settings.local.json`. Apply the following criteria:
>
> **Step 7 — Memory hygiene audit:**
>
> **Must fix** if any memory file:
> - Describes phase-by-phase completion for a plan already tagged and merged (ephemeral — once in git, they add context cost with zero benefit).
> - Contains: in-progress work lists, current implementation state, PR URLs, activity summaries, or fix recipes. These belong in git history and commit messages.
>
> **Should fix** if:
> - Two or more memory files describe the same feedback rule (consolidate).
> - A memory's one-line entry in MEMORY.md doesn't match its actual content.
>
> **Informational** if:
> - Total memory file count exceeds 10 (every file loads on every turn; prefer consolidation).
>
> **Legitimate memory types** (keep): current plan pointer, project theory/direction, feedback rules (what to avoid/repeat with why), external reference pointers.
>
> **Step 8 — Worktree path discipline audit:**
>
> **Must fix** if `<root>/CLAUDE.md` does not contain a note instructing the agent to run `git rev-parse --show-toplevel` before reading or writing `.claude/` files.
>
> **Should fix** if the main repo's `settings.local.json` has a materially different allow list than the active worktree's settings.
>
> Return findings as: `Priority | Check | Item | Location`

### Verdict synthesis

After all five agents return, deduplicate findings flagged by more than one agent (keep the highest-priority instance). Produce the Step 9 verdict and findings table.

---

## Step 2 — Check CLAUDE.md size and content

Read `<root>/CLAUDE.md`. Count lines.

Flag as **Must fix** if any section:
- Restates a procedure already defined in a skill body verbatim (should be a
  one-line pointer: "Use `/skill-name`").
- Contains a full tool-by-tool reference table (should be a one-line principle).
- Contains prohibited/allowed construct tables that belong in `coding-standards`.
- Contains step-by-step workflows for phase implementation (belongs in `phase-implement`).

Flag as **Should fix** if:
- Line count exceeds 100 (target ≤ 80 for frequently-loaded config files).
- Any code block spans more than 10 lines (likely a reference that belongs in a skill).

Flag as **Informational** if:
- CLAUDE.md does not include a worktree path discipline note (risk: next context
  confusion between main repo and worktree `.claude/` paths; see Check 7).

---

## Step 3 — Skill Discovery Optimization (SDO) audit

For every `description:` field in every `<root>/.claude/skills/*/SKILL.md` and every
`<root>/.claude/commands/*.md`:

**The SDO test**: Ask — does this description tell me *when* to trigger the skill,
or *what* it does? If it tells you what it does, agents will skip reading the skill
body and run a degraded, context-free version of the skill.

**Must fix** if the description:
- Does not begin with "This skill should be used when" (must be third-person trigger form)
- Contains workflow steps, output format claims, tool names used internally
- Contains capability lists: "supports X, Y, Z"; "reads, creates, searches, manages"
- Uses HOW/WHAT verbs as the primary claim: "Produces", "Returns", "Runs",
  "Executes", "Verifies", "Checks", "Generates" — unless the phrase is "when X
  produces unexpected results" (observable predicate, not a capability claim)
- Exceeds 500 characters

**Should fix** if:
- Nuance clauses dilute the trigger: "unless X", "except when Y", "or for Z"
- Description is vague enough that any task could match it (too broad to be selective)
- First-person or imperative form: "Use when…", "Invoke to…"

**Informational** if:
- Description is valid but could be tightened to an observable predicate (a state
  the user can see, not an action they intend to take)

---

## Step 4 — Verifier independence audit

For every skill whose name contains `verifier`, `checker`, `review`, or `audit`:

**Must fix** if:
- Frontmatter does not include `allowed-tools: [Agent]`
- No `## Dispatch` section instructs the main agent to spawn a fresh Agent context
- The skill body runs verification inline (e.g., calls `RunCodeSnippet` directly
  without a dispatch instruction)

**Rationale**: A verifier running in the same context as the implementation always
agrees with itself — the maker and reviewer share identical priors. Fresh-context
dispatch is the only way to get genuine independence. The dispatched agent starts
with no knowledge of what was implemented and must derive its verdict from first
principles.

**Reference dispatch pattern**:
```markdown
## Dispatch

Use the Agent tool with this prompt:

> You are an independent verifier. Assume nothing is correct until verified.
> Read `<skill-file>` for definitions and checks.
> [specific verification steps]
> Return a verdict table. Flag failures. Do not propose fixes.

Report the agent's verdict to the user.

---

# [Skill Name] (reference — for the dispatched agent)
[full skill body]
```

---

## Step 4b — Dispatch context audit (Scout pattern)

For every skill with a `## Dispatch` section (or equivalent — any section that instructs spawning Agent tool calls):

**Must fix** if:
- The orchestrating agent reads ≥ 3 large reference documents inline before dispatch, and those documents drive what to implement or check (not merely which file paths to pass to agents). Apply the Scout pattern: a scout subagent reads them and returns a compact brief; the orchestrator uses the brief, not the raw documents.
- A dispatched subagent's prompt says "read [SKILL].md for the full checklist/criteria" with no embedded criteria at all — the subagent loads an entire skill body when targeted excerpts would suffice. (Telling an agent to read one specific *step* from a skill is acceptable.)

**Should fix** if:
- A `for-each` or parallel dispatch loop reads a shared classification file (e.g., `Package.swift`) inside each per-item iteration rather than once before the loop.
- A dispatched subagent is given ≥ 5 reference files covering distinct topics when the check only requires one or two.

**Informational** if:
- A skill dispatches a single subagent that reads one moderately large file (one plan file, one skill file) — the overhead is acceptable; adding a scout would introduce complexity without proportional gain.

**Scout pattern applies when ALL of the following are true:**
1. The orchestrator reads ≥ 3 large reference documents before dispatch
2. The content of those documents drives implementation or check behavior (not merely file path selection)
3. A compact structured brief (goal, steps, constraints, commands) gives the orchestrator everything it needs

**Reference:** See the `scout` skill for the canonical prompt template, brief field design rules, and existing implementations.

---

## Step 5 — Hooks configuration audit

Read `<root>/.claude/settings.local.json`.

**Must fix** if:
- No `PostToolUse` hook block exists at all.
- A `swiftlint` command appears in `PostToolUse` — swiftlint is project-wide, flags
  semantic violations requiring code changes, and creates noise after every edit.
  It belongs as an explicit manual phase-gate step, not a hook.

**Should fix** if:
- The swiftformat hook does not use `|| true` (will fail the hook on parse errors
  in mid-edit files, interrupting the workflow).
- The hook does not filter to `.swift` files (runs on markdown, JSON, etc.).
- The hook does not use `--quiet` (emits per-file output on every save).

**Reference swiftformat hook**:
```json
{
  "matcher": "Edit|Write",
  "hooks": [{
    "type": "command",
    "command": "if [[ \"$CLAUDE_FILE_PATH\" == *.swift ]]; then swiftformat \"$CLAUDE_FILE_PATH\" --quiet 2>/dev/null || true; fi"
  }]
}
```

---

## Step 6 — Allow list coverage audit

Check `permissions.allow` in `<root>/.claude/settings.local.json`.

Flag as **Should fix** if any of these are absent:
- `mcp__xcode-tools__XcodeRead(*)`
- `mcp__xcode-tools__XcodeGrep(*)`
- `mcp__xcode-tools__XcodeGlob(*)`
- `mcp__xcode-tools__XcodeLS(*)`
- `mcp__xcode-tools__XcodeRefreshCodeIssuesInFile(*)`
- `mcp__xcode-tools__RunCodeSnippet(*)`
- `mcp__xcode-tools__DocumentationSearch(*)`
- `Bash(git status*)`, `Bash(git log*)`, `Bash(git diff*)`
- `Bash(swiftformat*)`

Flag as **Must fix** if any shell script referenced from a skill checklist (look for
`bash .claude/skills/*/scripts/*.sh` patterns in skill bodies) is absent from the
allow list — these will prompt on every phase run.

---

## Step 7 — Memory hygiene audit

Find and read the memory index (`MEMORY.md` in the project's memory directory).

**Must fix** if any memory file:
- Describes phase-by-phase completion for a plan already tagged and merged (these
  are ephemeral — once in git, they add context cost with zero benefit).
- Contains: in-progress work lists, current implementation state, PR URLs, activity
  summaries, or fix recipes. These belong in git history and commit messages.

**Should fix** if:
- Two or more memory files describe the same feedback rule (consolidate).
- A memory's one-line entry in MEMORY.md doesn't match its actual content.

**Informational** if:
- Total memory file count exceeds 10 (every file loads on every turn; prefer
  consolidation over granularity).

**Legitimate memory types** (keep):
- Current plan pointer (which plan is active, what version it targets)
- Project theory/direction (long-horizon goals not derivable from code)
- Feedback rules (what to avoid/repeat, with why — so edge cases can be judged)
- External reference pointers (which Linear project, which Grafana board, etc.)

---

## Step 8 — Worktree path discipline audit

**Must fix** if `<root>/CLAUDE.md` does not contain a note instructing the agent to
run `git rev-parse --show-toplevel` before reading or writing `.claude/` files.

**Should fix** if the main repo's `settings.local.json` has a materially different
allow list than the active worktree's settings. New worktrees won't inherit changes
to the worktree copy, and old sessions won't see changes to the main repo copy.

---

## Step 9 — Produce report

Performed by the orchestrating agent after all parallel agents return. Merge their findings, deduplicate items flagged by multiple agents (keep the highest-priority instance), and produce the consolidated verdict below.

### Verdict

One of:
- **No drift detected** — all checks pass
- **Minor drift** — Should-fix items only
- **Significant drift** — one or more Must-fix items

### Findings table

| Priority | Check | Item | Location |
|---|---|---|---|
| **Must fix** | SDO | description begins "Use when" (imperative) | `.claude/skills/foo/SKILL.md` |
| **Should fix** | Allow list | `XcodeRead(*)` missing | `settings.local.json` |
| **Informational** | Memory | 12 memory files loaded each turn | memory index |

Omit rows where there are no findings at that priority level. If the table is
entirely empty, write: "Setup is clean — no context drift detected."

For each Must-fix item, append a one-line **Suggested fix** immediately after
the table row — no multi-paragraph proposals, just the specific edit needed.
