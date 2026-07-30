---
name: context-review
description: This skill should be used when CLAUDE.md, a skill description, a hook, or the allow-list has been changed and the Claude setup needs a context-efficiency drift audit.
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

The `.claude/learnings.md` staging file is audited too: it feeds the compounding
loop (captured by `learning-capture`, read at session start), so it must stay
small. Recurring lessons belong escalated into CLAUDE.md as hard rules, then pruned.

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

After Step 1 returns `<root>`, substitute that path into the agent prompts below and dispatch all six agents in parallel — this implements the `parallel-agents` pattern applied to multi-dimensional configuration review. Each agent prompt embeds the criteria for its assigned steps directly — agents do not need to read this SKILL.md. Do not run any step inline. Agent F runs in the same fan-out as Agents A–E — it adds no barrier and reads nothing inline before dispatch (Scout pattern preserved).

### Agent A — CLAUDE.md bloat + AGENTS.md sync (Step 2)

> You are an independent Claude configuration auditor. Do not edit any files.
>
> Read `<root>/CLAUDE.md` and `<root>/AGENTS.md`. Count CLAUDE.md's lines. Apply these criteria:
>
> **Must fix** if any section of CLAUDE.md:
>
> - Restates a procedure already defined in a skill body verbatim (should be a one-line pointer: "Use `/skill-name`").
> - Contains a full tool-by-tool reference table (should be a one-line principle).
> - Contains prohibited/allowed construct tables that belong in `coding-standards`.
> - Contains step-by-step workflows for phase implementation (belongs in `phase-implement`).
>
> **AGENTS.md ⇆ CLAUDE.md synchronization** (AGENTS.md is the vendor-neutral mirror that other
> agentic tools read; it intentionally restates CLAUDE.md's project law in tool-agnostic terms, so
> the two must not drift):
>
> **Must fix** if:
>
> - A hard constraint stated in one file is absent from or contradicts the other. Shared law:
>   zero-warnings mandate, `Package.swift`-dependency-approval rule, session-branch discipline +
>   the worktree→branch table, worktree path discipline, plan/phase numbering + checklist markers,
>   and the repeatable-process principle.
> - AGENTS.md duplicates code-review knowledge (the dimension index, scope tags, or violation-report
>   format) instead of pointing to the `code-review` skill — that knowledge lives only in
>   `.claude/skills/code-review/`.
> - AGENTS.md's skill map omits a skill present in `<root>/.claude/skills/` or a command present in
>   `<root>/.claude/commands/`, or lists one that no longer exists.
>
> **Should fix** if:
>
> - CLAUDE.md line count exceeds 100 (target ≤ 80 for frequently-loaded config files).
> - Any CLAUDE.md code block spans more than 10 lines (likely a reference that belongs in a skill).
> - A worktree→branch row or reference-document row differs between the two files.
>
> **Informational** if:
>
> - CLAUDE.md does not include a worktree path discipline note (risk: context confusion between main repo and worktree `.claude/` paths).
>
> Then read `<root>/.claude/learnings.md` if it exists (it feeds the compounding
> loop and is read at session start, so it counts as standing context). Apply:
>
> **Must fix** if it contains historical phase state, PR URLs, activity logs, or
> fix recipes (those belong in git), or a lesson duplicated verbatim by an
> existing CLAUDE.md rule (it should have been pruned after escalation).
>
> **Should fix** if it exceeds 40 lines / ~30 lessons — it is a staging area, not
> an archive; escalate recurring lessons to CLAUDE.md hard rules and prune.
>
> **Informational** if two entries are semantically the same lesson (a recurrence
> that was never escalated to a CLAUDE.md hard rule).
>
> Return findings as: `Priority | Check | Item | Location`

### Agent B — SDO audit (Step 3)

> You are an independent Claude configuration auditor. Do not edit any files.
>
> Use Bash(find) to list all files at `<root>/.claude/skills/*/SKILL.md` and `<root>/.claude/commands/*.md`. Read each one and extract its `description:` frontmatter field. Apply these criteria to every description found:
>
> **The SDO test**: Does this description tell me *when* to trigger the skill, or *what* it does? If it tells you what it does, agents skip the skill body and run a degraded version.
>
> **Must fix** if the description:
>
> - Does not begin with "This skill should be used when" (must be third-person trigger form)
> - Contains workflow steps, output format claims, tool names used internally
> - Contains capability lists: "supports X, Y, Z"; "reads, creates, searches, manages"
> - Uses HOW/WHAT verbs as the primary claim: "Produces", "Returns", "Runs", "Executes", "Verifies", "Checks", "Generates" — unless the phrase is "when X produces unexpected results" (observable predicate, not a capability claim)
> - Exceeds 500 characters
>
> **Should fix** if:
>
> - Nuance clauses dilute the trigger: "unless X", "except when Y", "or for Z"
> - Description is vague enough that any task could match it (too broad to be selective)
> - First-person or imperative form: "Use when…", "Invoke to…"
>
> **Informational** if:
>
> - Description is valid but could be tightened to an observable predicate (a state the user can see, not an action they intend to take)
>
> Return findings as: `Priority | Check | Item | Location`

### Agent C — Dispatch quality + Scout pattern (Steps 4 and 4b)

> You are an independent Claude configuration auditor. Do not edit any files.
>
> Use Bash(grep -rl "## Dispatch" `<root>/.claude/skills/`) to find skills with dispatch sections. Read each matching SKILL.md fully. Apply these criteria to each skill found:
>
> **Step 4 — Verifier independence audit** (for skills whose name contains `verifier`, `checker`, `review`, or `audit`):
>
> **Must fix** if:
>
> - Frontmatter does not include `allowed-tools: [Agent]`
> - No `## Dispatch` section instructs the main agent to spawn a fresh Agent context
> - The skill body runs verification inline (e.g., calls `RunCodeSnippet` directly without a dispatch instruction)
>
> **Step 4b — Dispatch context audit (Scout pattern)** (for any skill with a `## Dispatch` section):
>
> **Must fix** if:
>
> - The orchestrating agent reads ≥ 3 large reference documents inline before dispatch, and those documents drive what to implement or check. Apply the Scout pattern: a scout subagent reads them and returns a compact brief; the orchestrator uses the brief, not the raw documents.
> - A dispatched subagent's prompt says "read [SKILL].md for the full checklist/criteria" with no embedded criteria at all — the subagent loads an entire skill body when targeted excerpts would suffice. (Telling an agent to read one specific *step* from a skill is acceptable.)
>
> **Should fix** if:
>
> - A `for-each` or parallel dispatch loop reads a shared classification file inside each per-item iteration rather than once before the loop.
> - A dispatched subagent is given ≥ 5 reference files covering distinct topics when the check only requires one or two.
>
> **Informational** if:
>
> - A skill dispatches a single subagent that reads one moderately large file — the overhead is acceptable.
>
> **Scout pattern applies when ALL of these hold:** (1) orchestrator reads ≥ 3 large reference docs before dispatch, (2) content drives implementation or check behavior, (3) a compact brief gives the orchestrator everything it needs.
>
> Return findings as: `Priority | Check | Item | Location`

### Agent D — Hooks and allow list (Steps 5 and 6)

> You are an independent Claude configuration auditor. Do not edit any files.
>
> Read `<root>/.claude/settings.local.json`. Apply these criteria:
>
> **Step 5 — Hooks configuration audit:**
>
> **Must fix** if:
>
> - No `PostToolUse` hook block exists at all.
> - A `swiftlint` command appears in `PostToolUse` — swiftlint is project-wide, flags semantic violations requiring code changes, and creates noise after every edit. It belongs as an explicit manual phase-gate step, not a hook.
>
> **Should fix** if:
>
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
> Find the project memory directory from your system prompt's auto-memory section. Read `MEMORY.md` in that directory and every memory file it indexes. Also read `<root>/CLAUDE.md` and `<root>/.claude/settings.local.json`. Apply these criteria:
>
> **Step 7 — Memory hygiene audit:**
>
> **Must fix** if any memory file:
>
> - Describes phase-by-phase completion for a plan already tagged and merged (ephemeral — once in git, they add context cost with zero benefit).
> - Contains: in-progress work lists, current implementation state, PR URLs, activity summaries, or fix recipes. These belong in git history and commit messages.
>
> **Should fix** if:
>
> - Two or more memory files describe the same feedback rule (consolidate).
> - A memory's one-line entry in MEMORY.md doesn't match its actual content.
>
> **Informational** if:
>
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

### Agent F — Rule classification (rightsizing)

> You are an independent Claude configuration auditor. Do not edit any files. Your job is to
> classify standing rules, not to apply any change — your output is advisory.
>
> Read `<root>/CLAUDE.md`, the `<root>/.claude/skills/coding-standards/` references (including the
> `Evolution.md` migration prohibitions those references govern), and the skill bodies at
> `<root>/.claude/skills/*/SKILL.md`. For every **standing rule** you find — a prescriptive
> instruction that constrains how work is done — classify it as exactly one of the 3-way taxonomy
> (`coding-standards` → `references/context/01-ContextEngineering.md`):
>
> - **load-bearing** — removal or softening would break correctness, safety, or reproducibility;
>   keep verbatim.
> - **soften-to-principle** — a prescriptive rule that is over-specified; a newer model would
>   follow it more reliably stated as a principle than as an exhaustive enumeration.
> - **delete-as-obvious** — the model would follow it without being told (restates default good
>   behavior); pure standing-context overhead.
>
> **Protected-invariants allowlist — these may ONLY be classified `load-bearing`:**
>
> ```text
> Protected invariants (never "soften"/"delete"): zero-warnings mandate;
> Package.swift-dependency-approval; session/worktree branch discipline + worktree→branch table;
> worktree path discipline; Evolution.md migration hard-errors; bash-only scripting mandate.
> ```
>
> **Must fix** if you classify any allowlisted rule as `soften-to-principle` or `delete-as-obvious`
> — that is a guardrail breach, not a valid recommendation; report it as a Must-fix against this
> audit and re-classify the rule `load-bearing`.
>
> **Should fix** if a non-allowlisted rule is `soften-to-principle` — report the underlying
> principle it should become.
>
> **Informational** if a non-allowlisted rule is `delete-as-obvious` — report it as a removable
> candidate.
>
> Do not propose or apply any edit. Return findings as: `Priority | Check | Item | Location`,
> adding a final `Classification` column carrying `load-bearing` / `soften-to-principle` /
> `delete-as-obvious` for each rule.

### Verdict synthesis

After all six agents return, deduplicate findings flagged by more than one agent (keep the highest-priority instance). Produce the Step 9 verdict and findings table. Fold Agent F's rows in like any other agent's, and additionally emit the advisory rule-classification candidate list described in Step 9.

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

Omit rows with no findings at that priority level. If the table is
entirely empty, write: "Setup is clean — no context drift detected."

For each Must-fix item, append a one-line **Suggested fix** immediately after
the table row — no multi-paragraph proposals, just the specific edit needed.

### Rule-classification candidate list (from Agent F)

After the findings table, append an **advisory** rule-classification section folding in Agent F's
rows. It is a proposal a human executes in a later change — `context-review` edits nothing:

- List each rule Agent F classified `soften-to-principle`, paired with the principle it should
  become.
- List each rule classified `delete-as-obvious` as a removable candidate.
- Rules classified `load-bearing` need no entry.

If Agent F flagged any protected-invariants allowlist breach (a `soften`/`delete` classification of
an allowlisted rule), that is a **Must fix** row in the table above and must be resolved — the rule
is re-classified `load-bearing`. If Agent F found no `soften`/`delete` candidates, write:
"No rule-classification candidates — all standing rules are load-bearing."

### Rightsizing mode (optional 80%-cut stress test)

An optional rightsizing pass ranks the removable candidates by their standing-context cost — the
`/doctor` analog for context (`coding-standards` → `references/context/01-ContextEngineering.md` §18.4). It
is **additive** to this step and **advisory only**: it proposes a ranked cut list a human executes
in a later change; `context-review` still edits nothing.

When run, for each `soften-to-principle` / `delete-as-obvious` candidate (from Agent F) and each
CLAUDE.md-bloat / stale-memory item (from Agents A and E), quote the estimated saving from the size
estimator, then rank the candidates largest-saving first:

```bash
bash .claude/skills/context-review/scripts/context-size.sh <file> [START END]
# -> "<file> [START,END]: N lines, ~M tokens (est.)"
```

The counts are wc-based **estimates** (line count + chars ÷ 4), labelled as such — never precise,
never a gate. End the mode with the stress-test prompt — *"if forced to cut 80% of standing context,
what goes first?"* — answered by the ranked candidate list, never an auto-applied cut. Protected
invariants (§18.7) never appear on this list.
