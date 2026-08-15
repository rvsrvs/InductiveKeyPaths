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

**Constraint:** a plugin — in *either* host — carries `skills/`, `commands/`, `agents/`,
`hooks/hooks.json` and `.mcp.json`. It does **not** carry workflows. Grok Build discovers those from
`<repo>/.grok/workflows/` and `~/.grok/workflows/`; Claude Code reads `.claude/workflows/`. So the
packaging layer covers every artifact class except the one that is dialect-paired, and workflows need
a delivery mechanism of their own.

Both hosts read the same pack. Grok Build has its own plugin and marketplace system that accepts
Claude's manifests — `grok plugin validate` takes a `.claude-plugin/plugin.json`, and
`grok plugin marketplace add` takes a repo indexed by `.claude-plugin/marketplace.json`; its docs
state it "also accepts … the `.claude-plugin/` equivalents", and settings may live at
`~/.grok/settings.json` **or `~/.claude/settings.json`**. One pack, both hosts.
→ [§9.1](../09-target-state.md#91-one-pack-both-hosts)

---

**Leads to:** [Rec A — workflows orchestrate](../03-recommendations/A-workflows-orchestrate.md) ·
[Rec B — pack repos](../03-recommendations/B-pack-repos.md) (rules ownership, Grok delivery) ·
[Rec G — repo topology](../03-recommendations/G-repo-and-marketplace-topology.md)
**Audit:** [verified — 5 `.grok/rules/*.md`](../audit/01-verified-claims.md)
