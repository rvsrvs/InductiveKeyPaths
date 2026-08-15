# Decomposition

Decomposition cues: section/branch/resource counts, and numbered lists that are
an execution protocol or static design (not mechanical CLI). Mechanical CLI lists
and `SCRIPTABILITY_RUN` belong to the **scriptability** family.

**Numbered-list smell.** `NUMBERED_LIST_MAXRUN` counts the longest run of
ordered-list items (`1. … 2. … 3. …`) found in any single section of the skill
body, outside code fences. A numbered list of three or more items is a
first-class smell — ordering implies a protocol the agent re-derives identically
every invocation. Inspect to determine the exit path:

- **"Steps to complete in order" / execution protocol** — a sequential task list
  where each item is a distinct LLM or tool action — is a **for-loop shape**
  (`for step in steps { execute(step) }`). **Should fix**: recommend `/for-each`
  when items are homogeneous; `/workflow-promote` when items are heterogeneous,
  involve sub-skill invocations, branching, or user-consent gates. This is the
  primary exit path for skill checklists and process steps; do not route these
  to `references/`.
- **Items describe static design or reference content** (what the skill IS or
  how it was designed, not what it DOES each invocation) → **Should fix**:
  extract to a `references/` document and replace with a one-sentence pointer.

A run of 1–2 items is **Informational**. Never a **Must fix** — confirm the
intent of the list against the skill body before routing. When `body-content`
also fires a map-not-a-manual finding for the same protocol or static list,
report under **decomposition** and omit the body-content duplicate.

**`PROSE_BRANCH_COUNT` gate.** When `PROSE_BRANCH_COUNT ≥ 8`, inspect the branch
language in the body — two cases:

- **Conditional gate-selection** (e.g. `if file is .sh → shellcheck; if .md →
  markdownlint`) — a routing table the agent re-derives identically every
  invocation. Severity: **Should fix** — "N branch points form a routing table;
  extract to a script (`/script-extract`)."
- **Contextual reasoning** (e.g. `if the user intends X / depending on what the
  agent observes`) — judgment the agent must supply. Severity:
  **Informational** — report count as a decomposition cue alongside the other
  signals.

Threshold rationale: `git-commit/SKILL.md` (`PROSE_BRANCH_COUNT=14`) is the
prototypical false-negative that motivated this rule. A threshold of 8 catches
clear routing-table cases without firing on well-reasoned skills with 4–6
conditional clauses. Never a **Must fix**.
