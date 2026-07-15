---
type: knowledge
domain: tech
created: 2026-07-16
updated: 2026-07-16
confidence: medium
source: ingest
url: https://x.com/i/article/2070935503793184768
---

# Claude Code Tooling: Referenced Repos & Papers

Catalogue of every repo and paper cited by [[Tooling/Claude-Code-Harness-Loop]]. **Confidence is low
on the numbers:** star counts are transcribed verbatim from the article and several look implausibly
high; the arXiv id `2606.10209` is future-dated relative to normal numbering. Treat stars/ids as
*claimed by the source*, not verified. Names/paths are the useful part — verify before relying.

## Harness-file references

| Repo | Article claim | Harness file |
|---|---|---|
| `centminmod/my-claude-code-setup` | three working CLAUDE.md shapes side by side | [[Tooling/Claude-Code-Harness-Files]] §1 CLAUDE.md |
| `wshobson/agents` | "37K stars", 194 ready-made subagent shapes | §4 subagents |
| `moonrunnerkc/swarm-orchestrator` | adversarial verifier, 11 named shortcut-checks | §4 subagents / failure modes |
| `anthropics/skills` | "155K stars", canonical skill pattern | §5 skills |
| `affaan-m/ECC` | "222K stars", maximal pre-built kit | §5 skills |
| `modelcontextprotocol/servers` | "87K stars", Anthropic-maintained MCP servers | §6 MCP |
| `github/github-mcp-server` | "31K stars", code-host integration | §6 MCP |
| `upstash/context7` | "58K stars", live library docs | §6 MCP |
| `punkpeye/awesome-mcp-servers` | "89K stars", MCP discovery index | §6 MCP |
| `thedotmack/claude-mem` | "84K stars", session compression 200K→4K tokens | §7 state/memory |

## Loop references

| Repo | Article claim | Loop piece |
|---|---|---|
| `ghuntley/how-to-ralph-wiggum` | "1.7K stars", PROMPT.md + IMPLEMENTATION_PLAN.md | [[Tooling/Agent-Loop-Pattern]] §1 goal spec |
| `cobusgreyling/loop-engineering` | "3K stars", patterns + CLI starters | §2 plan-act-verify |
| `vercel-labs/ralph-loop-agent` | "805 stars", TS reference w/ `verifyCompletion` | §2 plan-act-verify |
| `Chachamaru127/claude-code-harness` | "2.9K stars", Plan-Work-Review-Release cycle | §2 plan-act-verify |
| `anthropics/claude-agent-sdk-python` | "7.4K stars", official SDK | §3 fan-out |
| `ruvnet/ruflo` | "61K stars", 60+ agent types, 314 MCP tools | §3 fan-out |
| `Kanevry/session-orchestrator` | ad-hoc → scheduled runs | §4 scheduler |

## Papers / posts

- **Less Context, Better Agents** — arXiv **2606.10209** (as cited). Claim: task completion 91.6%
  (prune-and-summarize) vs 71% (full history); oversized standing context drops 91.6% → 71%.
  **Update 2026-07-16:** primary source now ingested at [[Tooling/Less-Context-Better-Agents]] — the
  cited numbers check out (C4 prune+summarize 91.6% vs C2 full-context 71.0% on a 50-task D365 F&O
  expense benchmark, GPT-5). This paper's id is no longer to be treated as unverified.
- **Anthropic engineering — context engineering** — names the "context rot" failure mode.
- **Anthropic engineering — multi-agent research** — cited at +90.2% on an internal eval vs a
  single-agent baseline.

See also [[Reference/swift-case-paths]], [[Reference/bow-optics]] for the optics-side reference set.
