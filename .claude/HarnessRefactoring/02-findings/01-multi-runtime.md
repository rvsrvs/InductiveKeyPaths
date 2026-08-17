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

**Constraint — and it is asymmetric.** A plugin in either host carries `skills/`, `commands/`,
`agents/`, `hooks/hooks.json` and `.mcp.json`. **A Claude Code plugin additionally carries
`workflows/`** — documented: "place the script in a `workflows/` directory at the plugin root", and it
runs namespaced as `/<plugin>:<meta.name>` ([§8](../08-native-mechanisms.md)). Claude Code also
discovers workflows from `<repo>/.claude/workflows/` (project) and `~/.claude/workflows/` (user).
**A Grok Build plugin does not carry workflows**; Grok discovers them only from
`<repo>/.grok/workflows/` and `~/.grok/workflows/`. So the packaging layer covers every artifact
class on the Claude side, and on the Grok side every class except the dialect-paired one — which is
the single component that needs a delivery mechanism of its own
([§9.5](../09-target-state.md#95-workflows--the-one-component-that-still-needs-sync)).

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
