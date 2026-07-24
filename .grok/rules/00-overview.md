# Grok overlay — InductiveKeyPath

These files are **Grok-specific deltas**. Shared project law lives elsewhere; do not restate it here.

## Sources of truth (always prefer these)

| File | Role |
|---|---|
| `AGENTS.md` | Vendor-neutral agent guide: project law, full skill/command map, subagent dispatch patterns |
| `CLAUDE.md` | Session bootstrap, hard constraints, plan workflow |
| `Evolution.md` | Migration hard errors (do not use listed constructs) |
| `.claude/skills/*/SKILL.md` | Full procedures for phases, review, git, plans |

Read vision/design docs only when the task needs them: `Vision.md`, `VisionSupplement.md`, `GeneralizedAlgebraicDataTypes.md`, and the active `PlanN.md`.

## What this overlay covers

1. **Tooling** without Xcode MCP (`01-tooling.md`)
2. **Skills / commands** under Grok (`02-skills.md`)
3. **Worktrees, safety, git** (`03-worktrees-and-safety.md`)
4. **Wiki / Obsidian** notes under `wiki/` (`04-wiki.md`)

If a rule here conflicts with `CLAUDE.md` or a skill on product/code constraints, **product constraints win**. If it conflicts only on *how* to invoke a tool in this harness, **this overlay wins**.
