# Graph Engineering with Claude: 14-Step Roadmap from 0 to Graph Architect

**Article:** "Graph Engineering with Claude: 14-Step roadmap from 0 to graph architect (Full Course)"
**Author handle:** @0xCodez
**Original URL:** https://x.com/0xCodez/status/2079165300625330317
**Published:** 2026-07-20

---

## Summary of 14 Ideas

Each idea is stated in one sentence — the essence without elaboration.
Ideas 7, 8, and 14 directly motivated Plan 2.12; they are called out explicitly below.

| # | Idea | Essence |
|---|---|---|
| 1 | Prompt as the unit of work | Every agent invocation is a prompt; the graph is the structure that connects prompts into a coherent workflow. |
| 2 | Context is state | Agent state lives in context windows, not memory variables; graph design must manage what each node receives and what it passes forward. |
| 3 | Harness before agents | Build the orchestration harness (routing, error handling, retry) before writing individual agent logic. |
| 4 | Loop engineering | Iterative refinement loops (agent output → judge → retry) are the primitive for quality improvement; master loops before graphs. |
| 5 | Nodes are roles | Each node in the graph is an agent with a single, well-defined role; role clarity prevents context contamination between nodes. |
| 6 | Edges are contracts | An edge between two nodes is an interface contract: the producing node must emit exactly what the consuming node expects. |
| 7 | Diamond pattern for parallel verification | **[Motivated Plan 2.12]** Fan one input to multiple independent reviewer nodes, then collect and synthesise their outputs at a merge node; the shape is a diamond. |
| 8 | Router nodes for conditional branching | **[Motivated Plan 2.12]** A router node inspects state and selects the next branch; all branching logic belongs in the router, not in individual agent nodes. |
| 9 | Scripted edges, not prose edges | Transition logic between nodes belongs in deterministic scripts, not in LLM judgement; reserve AI for nodes that require genuine reasoning. |
| 10 | Hard stops over silent fallbacks | When a node receives insufficient context, it must hard-stop with a descriptive error; silent partial execution is harder to debug than an explicit failure. |
| 11 | Tiered findings at merge nodes | A merge node that collects reviewer outputs should classify findings by severity (blocking / fix-now / informational) and route each tier appropriately. |
| 12 | Dedup across parallel branches | When parallel branches may flag the same issue, the merge node must deduplicate before reporting so each finding appears exactly once. |
| 13 | Pipeline for sequential steps | A linear sequence of steps with no branching is a pipeline; pipelines are simpler than graphs and should be preferred when branching is not needed. |
| 14 | Skill graph as the meta-graph | **[Motivated Plan 2.12]** The invocation graph of skills is itself a graph; making it explicit and rendered enables architects to reason about skill dependencies, find redundancy, and plan evolution. |

---

## Application to Plan 2.12

| Idea | Plan 2.12 manifestation |
|---|---|
| 7 — Diamond | `verify` skill: fans code-review + vision-consistency-review + (optional) phase-review to parallel agents; merge node synthesises tiered verdict |
| 8 — Router | `plan-lifecycle` skill: `detect-plan-state.sh` classifies plan state; skill routes to `plan-review`, `plan-implement`, or completion report |
| 9 — Scripted edges | All state-detection and routing logic lives in `.sh` scripts, not in skill prose |
| 10 — Hard stops | `verify` hard-stops when context is insufficient; `plan-lifecycle` hard-stops on MISSING plan |
| 11 — Tiered findings | `verify` verdict: Must-fix (NO-GO) / Should-fix (fix inline) / Informational (file git-bug) |
| 12 — Dedup | `verify` deduplicates findings that appear in multiple review dimensions |
| 13 — Pipeline | `land-branch` skill: linear push → create → review → merge pipeline |
| 14 — Skill graph | `skill-graph` skill regenerated at Phase 7 to include all four new skills and their invocation edges |
