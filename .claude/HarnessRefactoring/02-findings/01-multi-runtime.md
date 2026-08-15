# F1 — This is a multi-runtime system

*Plan §3.1.* Up: [Findings index](README.md) · [Map](../README.md)

`.grok/` holds a complete Rhai mirror of the workflow set: 13 `.rhai` against 13 `.js`, matched by
`meta.name`. It has a written contract, a runtime detector, a dual-dispatch template adopted by 10
skills, a documented host-capability gap map, a bats source-contract suite, and an enforcing parity
gate that currently passes clean.

Three artifact classes, not one:

- **skills and scripts** — runtime-neutral
- **workflows** — dialect-paired (`.js` / `.rhai`)
- **rules** — runtime-specific (`CLAUDE.md` vs `.grok/rules/*.md`, 5 files)

**Constraint:** Claude Code plugins install skills, agents, commands, hooks and MCP servers. They
have no concept of `.grok/`, and Grok Build discovers workflows from `.grok/workflows/` at repo
root. A plugin-only architecture silently drops the Rhai half and breaks parity.

---

**Leads to:** [Rec A — workflows orchestrate](../03-recommendations/A-workflows-orchestrate.md) ·
[Rec B — pack repos](../03-recommendations/B-pack-repos.md) (rules ownership, Grok delivery) ·
[Rec G — repo topology](../03-recommendations/G-repo-and-marketplace-topology.md)
**Audit:** [verified — 5 `.grok/rules/*.md`](../audit/01-verified-claims.md)
