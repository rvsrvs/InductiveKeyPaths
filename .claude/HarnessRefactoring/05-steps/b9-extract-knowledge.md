# B9 · Extract `knowledge`

*Track B, step 9. Was sequence step 9. **This is the join with track A.***
Up: [Steps](README.md) · [Map](../README.md)

Most independent pack, and exactly one workflow pair (`wiki-audit`) — so it proves the multi-runtime
split and the relative-path source form in one go.

**Precondition** — [B8](b8-migrate-hooks.md), **and [A3](a3-emitters.md)**. `wiki-audit` is a
dialect pair; if it moves as two hand-written files, you have exported
[F2](../02-findings/02-divergent-hand-ports.md) into a pack where it is harder to see. Emit it first.

**Action**

1. Do `knowledge`'s share of [A5](a5-evict-remaining.md) *first* — evict its deterministic logic,
   then extract. Every extraction step should ship a behaviour improvement alongside its structural
   churn.
2. `harness pack split` the 12 skills, `scripts/wiki-*.sh`, and `workflows/wiki-audit.workflow.toml`
   into `packs/knowledge/` in the monorepo.
3. Marketplace entry uses the **relative path** form — `"source": "./packs/knowledge"` — which is the
   whole reason `core` went into a separate repo and everything else did not.
4. Declare `"dependencies": ["core@rvs-harness", "vcs@rvs-harness"]` in its `plugin.json`. `vcs` is
   not extracted yet ([B10](b10-extract-remaining-packs.md)) — expect `harness doctor` to flag the
   unmet edge until it is, and treat that as the check working.

**Done when**

```bash
claude plugin install knowledge@rvs-harness --scope project
harness sync --grok && ls .grok/workflows/wiki-audit.rhai   # emitted from the pack's spec
head -3 .grok/workflows/wiki-audit.rhai                     # provenance stamp names pack + version
harness doctor --sync-drift                                 # exits 0
```

**Back out by** — uninstall, then revert the deletion commit. Same two-commit discipline as
[B7](b7-extract-core.md).

**Size** — 1 day, once A3 is done.

---

**Reads:** [Rec B](../03-recommendations/B-pack-repos.md) ·
[A3 — the emitters](a3-emitters.md) ·
[H3 — sync re-vendors, and the three rules that keep it honest](../audit/02-design-holes.md#h3--grok-delivery-re-vendors-pack-content-per-project)
