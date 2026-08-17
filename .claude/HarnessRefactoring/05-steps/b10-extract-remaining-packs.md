# B10 · Extract `standards`, `vcs`, `swift`, `meta`, then `plan-lifecycle`

*Track B, step 10. Was sequence step 10.* Up: [Steps](README.md) · [Map](../README.md)

In that order. **`standards` first**, because every other pack depends on it
([Rec B](../03-recommendations/B-pack-repos.md#standards--the-cross-cutting-pack)) and it is one skill,
two scripts and one hook — the cheapest possible rehearsal of the relative-path source form after
`knowledge`. `plan-lifecycle` last: most skills (15), deepest coupling, and it depends on `vcs`.

**Precondition** — [B9](b9-extract-knowledge.md).

**Action**

For each pack, in order, as its own commit pair:

1. Evict that pack's deterministic logic first ([A5](a5-evict-remaining.md)).
2. Emit any workflow pairs it owns ([A3](a3-emitters.md)) — `plan-lifecycle` owns 8 of the 13, `meta`
   owns 4. This is the bulk of [A4](a4-migrate-workflows.md), and it lands here.
3. `cc-harness pack split` → `packs/<name>/`, relative-path source form.
4. Declare `dependencies` per [Rec B's table](../03-recommendations/B-pack-repos.md):
   `standards` → core; `vcs` → core, standards; `swift` → core, standards; `meta` → core, standards;
   `plan-lifecycle` → core, standards, vcs. Ship each pack's hook(s) in the same commit
   ([B8](b8-migrate-hooks.md)) and its `index.yaml`.
5. **Delete `retrofit-plan-names.sh`, do not port it.** A one-time Dewey→date-slug plan-file
   migration; extraction is the moment to drop dead migration tooling rather than carry it into a
   versioned pack forever ([§9.6](../09-target-state.md#96-scripts--the-derived-assignment)). Do it in
   the `plan-lifecycle` commit.
6. **Cross-pack workflow callers.** [C5](../audit/03-corrected-facts.md#c5--no-workflow-straddles-a-pack-is-false)
   — every workflow has one owning pack, but callers cross packs (`plan-implement` is called from
   `vcs`, `core` and four `meta` skills). Those dispatches also go through `cc-harness exec`, and must
   fail loudly when the owning pack is not installed rather than silently falling back to an ad-hoc
   subagent.

**Done when**

```bash
claude plugin list                       # core, knowledge, standards, vcs, swift, meta, plan-lifecycle
cc-harness doctor                           # green — including --cycles and the dangling sweep
cc-harness graph --mermaid                  # matches Rec B's target graph exactly
ls .claude/skills/                       # only inductive-keypath, law-verify, vision-consistency-review
ls .claude/workflows/ .grok/workflows/   # no tracked .js/.rhai left; only synced (ignored) .rhai
```

That last one is the definition of done for the whole packaging track: three project-local skills and
nothing else.

**Back out by** — per pack, uninstall + revert the deletion commit. Do not batch four extractions
into one commit; the whole point of ordering them is that each is independently revertible.

**Size** — about a week.

---

**Reads:** [Rec B](../03-recommendations/B-pack-repos.md) ·
[C5](../audit/03-corrected-facts.md#c5--no-workflow-straddles-a-pack-is-false) ·
[Rec F](../03-recommendations/F-git-mechanics.md)
