# F — Git mechanics

*Plan §4.6.* Up: [Recommendations index](README.md) · [Map](../README.md)

Packs span **multiple non-adjacent directories** (`knowledge` pulls from `skills/wiki-*`,
`skills/obsidian-*`, `scripts/wiki-*.sh`, `workflows/wiki-audit.js`).

- `git subtree split -P <prefix>` handles exactly one prefix → **wrong tool** here.
- **`git filter-repo`** (`brew install git-filter-repo`) takes repeated `--path` args → **correct**;
  this is what `cc-harness pack split` should shell out to.
- Work on a **clone per pack**, never the live repo.
- Do **not** re-vendor extracted packs as submodules — the marketplace is the consumption path.

---

**Leads to:** [Rec E — `cc-harness pack split`](E-harness-cli.md) ·
[Rec G — repo topology](G-repo-and-marketplace-topology.md) ·
[Steps B6–B10](../05-steps/README.md)
**Tension:** `cc-harness sync` writes pack-owned Grok workflows into a consuming repo when a pack is
installed at *project* scope — the re-vendoring this section forbids. Largely dissolved: user-scope
packs sync to `~/.grok/workflows/` instead; the residue is bounded by the two rules in
[Rec B](B-pack-repos.md#delivery-plugins-for-claude-sync-for-grok) (provenance stamp + `--sync-drift`)
and recorded as [H3](../audit/02-design-holes.md#h3--grok-delivery-re-vendors-pack-content-per-project).
**Audit:** [verified — `git-filter-repo` installed](../audit/01-verified-claims.md)
