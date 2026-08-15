# F11 — The executable index is a whole-tree catalog, and extraction breaks it

*Plan §3.11. Found in review.* Up: [Findings index](README.md) · [Map](../README.md)

`.claude/scripts/INDEX.md` is a **generated** 76-entry catalog of every shared
`.claude/scripts/*.sh` and `.claude/workflows/*.js`, produced by `build-executable-index.sh` and
loaded into every session as `additionalContext` by the `surface-executable-index.sh` SessionStart
hook. It is the demand side of Skill Discovery Optimization for executables — the reason a workflow
with no skill caller is still reachable.

This is a **fourth invocation path** the [§4.3](../recommendations/C-frontmatter-axes.md) axis does
not model: not explicit (you don't type it), not discovered-by-description (it has no skill), but
*discovered through a generated catalog injected at session start*. `stop-review-sweep` is exactly
this case, and it carries `meta.whenToUse` specifically to be surfaced that way.

Extraction breaks it in three places at once:

1. **The scan roots vanish.** `build-executable-index.sh` walks `.claude/scripts/` and
   `.claude/workflows/`. After the split, scripts and workflows live in per-pack plugin caches.
2. **The catalog must become pack-set-relative.** A project enabling only `core` + `swift` must get
   an index of *those* entries — not 76 rows, most naming executables it does not have. A catalog
   advertising uninstalled tooling is worse than none.
3. **The hook's root breaks.** It resolves `${CLAUDE_PROJECT_DIR}` (with a `git rev-parse` fallback
   — itself a [§3.10](10-plugin-root-insufficient.md) violation) to find the index. Migrated into
   `core/hooks/hooks.json` per [sequence step 8](../05-migration-sequence.md),
   `${CLAUDE_PLUGIN_ROOT}` points at core's cache, where a project-specific index cannot live.

**Fix:** `harness doctor` gains index regeneration, or `harness sync` emits
`.claude/scripts/INDEX.md` from the installed pack set as it already will for `.grok/`. Either way
the index becomes a **sync artifact**, not a repo artifact, and `build-executable-index.sh` moves to
`core` and takes the pack set as input rather than scanning a tree. Add this to
[sequence step 8](../05-migration-sequence.md) — the hook and its data source have to move together,
or SessionStart silently surfaces nothing.

---

**Leads to:** [Open question 2 — index emit format](../04-decisions.md#52-open) ·
[Sequence step 8](../05-migration-sequence.md) ·
[Rec E — `harness sync`](../recommendations/E-harness-cli.md)
**Audit:** [H4 — the full write-up](../audit/02-design-holes.md#h4--the-executable-index-does-not-survive-extraction-found-while-checking-c6) ·
[C6 — `stop-review-sweep` is not dead](../audit/03-corrected-facts.md#c6--one-dead-reference-and-one-false-alarm-i-raised)
