# B7 · Extract `core` into its own repo

*Track B, step 7. Was sequence step 7.* Up: [Steps](README.md) · [Map](../README.md)

`core` first, because it exercises the harder source form (`git-subdir`, another repo, pinned) while
the pack is small — 8 skills, no workflows.

**Precondition** — [B6](b6-doctor-and-split.md): `pack split` exists and `doctor` is green.

**Action**

1. Work on a **clone**, never the live repo ([Rec F](../03-recommendations/F-git-mechanics.md)).
2. `harness pack split` the 8 skills plus `scripts/`, `scripts/lib/`, `rules/{claude,grok,quill}.md`
   and `bin/harness` into `rvs-harness-core`.
3. Tag it. `claude plugin tag .` creates `core--v0.1.0` **and validates that `plugin.json` and the
   enclosing marketplace entry agree** — which is exactly the mistake this step invites.
4. Add the entry to the marketplace, pinning **both** `ref` and `sha`:

```jsonc
{ "name": "core", "description": "Shared mechanism layer", "category": "development",
  "source": { "source": "git-subdir", "url": "https://github.com/<you>/rvs-harness-core.git",
              "path": ".", "ref": "v0.1.0", "sha": "<git rev-parse HEAD>" } }
```

A tag can be moved; the `sha` is what makes the pin reproducible. Note the `ref`/`sha` convention is
`git-subdir`-specific — the `url` form carries only `sha`
([§7.1](../06-reference-schemas.md#71-marketplacejson--at-repoclaude-pluginmarketplacejson)).

1. Install and enable it at the scope you chose in [B4](b4-repos-and-marketplace.md).

**Done when**

```bash
claude plugin install core@rvs-harness --scope project
claude plugin list | grep core
harness exec --which check-portability.sh    # arm 3 now — resolving from the plugin cache
harness doctor                               # still green with core out of the tree
```

The third command is the real test: it proves the tree survived `core` leaving. If it still reports
arm 2, the old copies are still in `.claude/` and you have not actually extracted anything.

**Back out by**

```bash
claude plugin uninstall core@rvs-harness
git revert <the commit that deleted core's files from .claude/>
```

Keep those two as **separate commits** — deletion from `.claude/` last — so the revert is one commit.

**Size** — 1–2 days.

---

**Reads:** [Rec F](../03-recommendations/F-git-mechanics.md) ·
[Rec G](../03-recommendations/G-repo-and-marketplace-topology.md) ·
[§7.1](../06-reference-schemas.md#71-marketplacejson--at-repoclaude-pluginmarketplacejson)
