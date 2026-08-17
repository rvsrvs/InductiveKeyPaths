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
2. `cc-harness pack split` the 12 skills, `scripts/wiki-*.sh` (the 2 + 2 libs in
   [§9.6](../09-target-state.md#96-scripts--the-derived-assignment)), and
   `workflows/wiki-audit.workflow.yaml` **with its generated `wiki-audit.js` beside it** into
   `packs/knowledge/` in the monorepo. The `.rhai` goes to `packs/knowledge/generated/grok/`. Then
   delete `.claude/workflows/wiki-audit.js` and `.grok/workflows/wiki-audit.rhai` from
   InductiveKeyPath in the *deletion* commit — Claude Code will load the pack's copy as
   `/knowledge:wiki-audit`, and `cc-harness sync` writes the Grok copy. Add `index.yaml`.
3. Marketplace entry uses the **relative path** form — `"source": "./packs/knowledge"` — which is the
   whole reason `core` went into a separate repo and everything else did not.
4. Declare `"dependencies": ["core@cc-harness", "vcs@cc-harness"]` in its `plugin.json`. `vcs` is
   not extracted yet ([B10](b10-extract-remaining-packs.md)) — expect `cc-harness doctor` to flag the
   unmet edge until it is, and treat that as the check working.

**Done when**

```bash
claude plugin install knowledge@cc-harness --scope project
cc-harness sync && ls .grok/workflows/wiki-audit.rhai         # emitted from the pack's spec (project scope → <repo>/.grok/)
head -3 .grok/workflows/wiki-audit.rhai                     # provenance stamp names pack + version
git check-ignore -q .grok/workflows/wiki-audit.rhai         # the synced copy is ignored, by the .gitignore sync wrote
cc-harness doctor --sync-drift                                 # exits 0
ls .claude/workflows/ | grep -c wiki-audit                  # 0 — the .js now ships in the pack
```

And in a Claude Code session, `/knowledge:` offers `wiki-audit`; in Grok Build (after enabling
`knowledge` in `~/.grok/config.toml`), the workflow list shows `wiki-audit`.

**Back out by** — uninstall, then revert the deletion commit. Same two-commit discipline as
[B7](b7-extract-core.md).

**Size** — 1 day, once A3 is done.

---

**Reads:** [Rec B](../03-recommendations/B-pack-repos.md) ·
[A3 — the emitters](a3-emitters.md) ·
[H3 — sync re-vendors, and the two rules that keep it honest](../audit/02-design-holes.md#h3--grok-delivery-re-vendors-pack-content-per-project)
