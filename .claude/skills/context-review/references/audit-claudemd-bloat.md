# Audit criteria: CLAUDE.md bloat + AGENTS.md sync

## CLAUDE.md bloat

**Must fix** if any section of CLAUDE.md:

- Restates a procedure already defined in a skill body verbatim (should be a one-line pointer: "Use `/skill-name`").
- Contains a full tool-by-tool reference table (should be a one-line principle).
- Contains prohibited/allowed construct tables that belong in `coding-standards`.
- Contains step-by-step workflows for phase implementation (belongs in `phase-implement`).

## AGENTS.md ⇆ CLAUDE.md synchronization

AGENTS.md is the vendor-neutral mirror that other agentic tools read; it intentionally restates CLAUDE.md's project law in tool-agnostic terms, so the two must not drift.

**Must fix** if:

- A hard constraint stated in one file is absent from or contradicts the other. Shared law: zero-warnings mandate, `Package.swift`-dependency-approval rule, session-branch discipline + the worktree→branch table, worktree path discipline, plan/phase numbering + checklist markers, and the repeatable-process principle.
- AGENTS.md duplicates code-review knowledge (the dimension index, scope tags, or violation-report format) instead of pointing to the `code-review` skill — that knowledge lives only in `.claude/skills/code-review/`.
- AGENTS.md's skill map omits a skill present in `.claude/skills/` or a command present in `.claude/commands/`, or lists one that no longer exists.

**Should fix** if:

- CLAUDE.md line count exceeds 100 (target ≤ 80 for frequently-loaded config files).
- Any CLAUDE.md code block spans more than 10 lines (likely a reference that belongs in a skill).
- A worktree→branch row or reference-document row differs between the two files.

**Informational** if:

- CLAUDE.md does not include a worktree path discipline note (risk: context confusion between main repo and worktree `.claude/` paths).

## `.claude/learnings.md` hygiene

`.claude/learnings.md` feeds the compounding loop (read at session start), so it counts as standing context.

**Must fix** if it contains historical phase state, PR URLs, activity logs, or fix recipes (those belong in git), or a lesson duplicated verbatim by an existing CLAUDE.md rule (should have been pruned after escalation).

**Should fix** if it exceeds 40 lines / ~30 lessons — it is a staging area, not an archive; escalate recurring lessons to CLAUDE.md hard rules and prune.

**Informational** if two entries are semantically the same lesson (a recurrence that was never escalated to a CLAUDE.md hard rule).
