# B14 · Retarget `portable-pack`; write the archetypes

*Track B, step 14. Was sequence step 14.* Up: [Steps](README.md) · [Map](../README.md)

**Precondition** — [B13](b13-collapse-families.md).

**Action**

1. `portable-pack`'s deploy machinery — manifest walk, write-scope fence, provenance stamp, 2 bats
   suites — is **retargeted, not retired**. It becomes `harness sync`, which by now has three jobs:
   materialise `.grok/workflows/` from the pack set, concatenate `core/rules/*` with the project's own
   rules in that order, and emit `.claude/scripts/INDEX.md` ([B8](b8-migrate-hooks.md)).
2. Rename its "manifest" to **portable set** — the term already means three other things
   ([§7](../07-terminology-and-runtimes.md)).
3. Write the archetypes (`archetypes/swiftui-app.yaml` and friends): which packs a new project of
   that shape enables, and what `harness new` scaffolds.

**Done when**

```bash
harness new swiftui-app /tmp/archetype-smoke
cd /tmp/archetype-smoke && claude plugin list      # the expected pack set is enabled
swift build                                        # and it builds something real
harness doctor                                     # green in a fresh project
```

Building something real is the acceptance test for the entire refactor. If `harness new` produces a
project that needs manual repair, a pack boundary is wrong.

**Back out by** — additive; nothing else depends on the archetypes.

**Size** — 3–5 days.

---

**Reads:** [Rec B — delivery](../03-recommendations/B-pack-repos.md#delivery-plugins-for-claude-sync-for-grok) ·
[Rec G — rules ownership](../03-recommendations/G-repo-and-marketplace-topology.md) ·
[§7 terminology](../07-terminology-and-runtimes.md)
