---
type: hub
namespace: "Tooling"
updated: "2026-07-16"
---

# Tooling

Agent-engineering and developer-tooling notes. Distinct from the optics/type-theory core of this
wiki — this namespace collects knowledge about the machinery used to *build with* Claude Code and
similar agent loops, not the InductiveKeyPath library itself.

### Index

Routing lines, one per child page. `query` Phase 0 reads only this list to route to the right pages — the wiki's page table. Keep descriptions terse and distinctive.

- [[Tooling/Claude-Code-Harness-Loop]] -- Overview: the .claude/ harness (7 files) vs the Plan-Act-Verify loop (5 steps); harness-first order #claude-code #agents #harness #loop
- [[Tooling/Claude-Code-Harness-Files]] -- The 7 harness files in .claude/: CLAUDE.md, settings.json, hooks, subagents, skills, MCP, state/memory #claude-code #harness #config
- [[Tooling/Agent-Loop-Pattern]] -- The 5 loop steps (goal-spec, plan-act-verify, fan-out, scheduler, failure-modes) + 3 killer failure modes #agents #loop #ralph #context-rot
- [[Tooling/Less-Context-Better-Agents]] -- arXiv 2606.10209: prune-to-last-5 + summarize evicted tool pairs beats full history 91.6% vs 71% on D365 F&O expense agents #context-engineering #agents #tool-use #context-rot

### Archive

Cold pages demoted by `/wiki prune` land here — out of routing, file still on disk and greppable (L3).
