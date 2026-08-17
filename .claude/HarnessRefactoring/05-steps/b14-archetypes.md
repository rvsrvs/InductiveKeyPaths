# B14 · Retarget `portable-pack`; write the archetypes

*Track B, step 14. Was sequence step 14.* Up: [Steps](README.md) · [Map](../README.md)

**Precondition** — [B13](b13-collapse-families.md).

**Action**

1. `cc-harness sync` — `portable-pack`'s deploy machinery retargeted — has existed since
   [B6](b6-doctor-and-split.md) and has four jobs (Grok workflows, rules, `INDEX.md`, `.githooks/`).
   What is left here is to **retire the `portable-pack` skill itself**: its `deploy.sh` is now
   `cc-harness sync`, so the skill becomes a thin `meta` command that explains `sync` and points at it,
   and its 2 bats suites are already `sync`'s.
2. Rename its "manifest" to **portable set** — the term already means three other things
   ([§7](../07-terminology-and-runtimes.md)).
3. Write the archetypes (`archetypes/swiftui-app.yaml` and friends): which packs a new project of
   that shape enables, and what `cc-harness new` scaffolds.

**Done when**

```bash
cc-harness new swiftui-app /tmp/archetype-smoke
cd /tmp/archetype-smoke && claude plugin list      # the expected pack set is enabled
swift build                                        # and it builds something real
cc-harness doctor                                     # green in a fresh project
cc-harness sync --dry-run                             # nothing to do — new already ran it
```

`cc-harness new` is also where the once-per-machine bootstrap lives for a machine that has never seen
the harness: `claude plugin marketplace add git@github.com:ComputeCycles/cc-harness.git`, the
`~/.local/bin/cc-harness` symlink, and `claude plugin install` for each pack the archetype names —
because `enabledPlugins` alone does not install anything ([B4](b4-repos-and-marketplace.md)).

Building something real is the acceptance test for the entire refactor. If `cc-harness new` produces a
project that needs manual repair, a pack boundary is wrong.

**Back out by** — additive; nothing else depends on the archetypes.

**Size** — 3–5 days.

---

**Reads:** [Rec B — delivery](../03-recommendations/B-pack-repos.md#delivery-plugins-for-claude-sync-for-grok) ·
[Rec G — rules ownership](../03-recommendations/G-repo-and-marketplace-topology.md) ·
[§7 terminology](../07-terminology-and-runtimes.md)
