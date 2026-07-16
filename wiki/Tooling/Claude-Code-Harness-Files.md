---
type: knowledge
domain: tech
created: 2026-07-16
updated: 2026-07-16
confidence: medium
source: ingest
article-date: 2026-06-28
url: https://x.com/i/article/2070935503793184768
---

# The Claude Code Harness: 7 Files

The harness is the `.claude/` folder — a fixed floor that does not change between runs. Parent page:
[[Tooling/Claude-Code-Harness-Loop]]. The seven pieces below define what every loop iteration is
allowed to do.

## 1. CLAUDE.md

First file read on every launch; its contents become standing context for the whole session. Put the
**project shape** there: directory layout, language/framework, commands that actually work,
conventions to respect, and an explicit **must-not-do** list. Lives at repo root.

- **Trap:** bloat. The article cites *Less Context, Better Agents* measuring task completion dropping
  91.6% → 71% purely from oversized standing context. **Keep it under 300 lines; prune weekly.** Every
  paragraph is a tax on every future turn.
- Canonical reference: `centminmod/my-claude-code-setup` (three working CLAUDE.md shapes side by side).

## 2. settings.json

Holds the tool allowlist, environment variables, and hook registrations.

- Two locations: `.claude/settings.json` (repo-scoped) and `~/.claude/settings.json` (personal).
- Scope resolution: **managed > project > local > user** (project always overrides personal).
- First high-value move: an `allow` array for read-only Bash/MCP calls (`ls`, `git status`, `cat`) so
  the agent stops blocking on permission prompts; destructive ops still gate.
- Keep secrets in `.claude/settings.local.json` and gitignore it.

## 3. hooks

Deterministic scripts that fire on tool events: **PreToolUse** (before), **PostToolUse** (after),
**Stop** (turn end). Registered inside `settings.json` with a matcher + shell command.

- Canonical first hook: `PostToolUse` matching `Edit|Write` that pipes the file through prettier — every
  edit exits in a known state. This is your **policy floor**.
- Rule: keep hooks **silent on success, loud only on failure**. Without hooks, every run is a vibe.

## 4. subagents

Live under `.claude/agents/` as markdown files with YAML frontmatter; the main agent invokes them via
the **Task tool**, and they run in a **fresh context window**.

- Why it matters: "the reviewer that lives inside the maker's context always agrees with itself."
  Pulling review into a fresh context closes the loudest failure mode. See [[Tooling/Agent-Loop-Pattern]].
- References: `wshobson/agents` (ready-made shapes); `moonrunnerkc/swarm-orchestrator` for an
  adversarial verifier with 11 named shortcut-checks.

## 5. skills

Live under `.claude/skills/` as folders containing `SKILL.md` with YAML frontmatter. **Progressive
loading:** at session start only name + description enter context; the full body loads only when the
agent decides the trigger matches — so a 50-skill library doesn't cost 50 skills' worth of tokens per
prompt.

- Advice: build a skill the **third** time you hit the same task, not speculatively from a tutorial.
- References: `anthropics/skills` (canonical pattern); `affaan-m/ECC` (maximal pre-built kit).

## 6. MCP (.mcp.json)

Servers declared in `.mcp.json` at repo root. Model Context Protocol lets the loop call live external
tools. Three rules: only servers your current work uses, prefer **official** ones for credentialed
tools, never install five "just in case". First mistake: enabling a write-scope server **before** you
have a hook logging every call.

- References: `modelcontextprotocol/servers`, `github/github-mcp-server`, `upstash/context7` (live
  library docs, kills stale-API problems), `punkpeye/awesome-mcp-servers` (discovery index).

## 7. state and memory

The piece most people skip until the third project goes sideways. Shape: a `MEMORY.md` index at a
known path plus a **vault** directory for project canon.

- **Memory holds what changes across sessions; vault holds what does not.**
- First mistake: treating memory as append-only — **prune it every session** or it becomes the rot
  ("context rot"). Reference: `thedotmack/claude-mem` for session compression (200K-token transcript →
  4K-token recap).

---

Full repo/paper catalogue with the article's (unverified) star counts:
[[Reference/Claude-Code-Tooling-Repos]].
