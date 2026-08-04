# Audit criteria: Memory hygiene + worktree discipline

## Memory hygiene

**Legitimate memory types** (keep): current plan pointer, project theory/direction, feedback rules (what to avoid/repeat with why), external reference pointers.

**Must fix** if any memory file:

- Describes phase-by-phase completion for a plan already tagged and merged (ephemeral — once in git, they add context cost with zero benefit).
- Contains: in-progress work lists, current implementation state, PR URLs, activity summaries, or fix recipes. These belong in git history and commit messages.

**Should fix** if:

- Two or more memory files describe the same feedback rule (consolidate).
- A memory's one-line entry in MEMORY.md doesn't match its actual content.

**Informational** if:

- Total memory file count exceeds 10 (every file loads on every turn; prefer consolidation).

## Worktree path discipline

**Must fix** if `CLAUDE.md` does not contain a note instructing the agent to run `git rev-parse --show-toplevel` before reading or writing `.claude/` files.

**Should fix** if the main repo's `settings.local.json` has a materially different allow list than the active worktree's settings.
