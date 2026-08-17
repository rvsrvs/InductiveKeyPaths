# F11 — The executable index is a whole-tree catalog, and extraction breaks it

*Plan §3.11. Found in review.* Up: [Findings index](README.md) · [Map](../README.md)

`.claude/scripts/INDEX.md` is a **generated** 76-entry catalog of every shared
`.claude/scripts/*.sh` and `.claude/workflows/*.js`, produced by `build-executable-index.sh` and
loaded into every session as `additionalContext` by the `surface-executable-index.sh` SessionStart
hook. It is the demand side of Skill Discovery Optimization for executables — the reason a workflow
with no skill caller is still reachable.

This is a **fourth invocation path** the [§4.3](../03-recommendations/C-frontmatter-axes.md) axis does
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
   `core/hooks/hooks.json` per [step B8](../05-steps/b8-migrate-hooks.md),
   `${CLAUDE_PLUGIN_ROOT}` points at core's cache, where a project-specific index cannot live.

**Fix: each pack declares its own entries.** A pack ships `index.yaml` — one record per executable,
carrying `name`, `kind` and `whenToUse` — and `cc-harness sync` merges the installed set and renders
`.claude/scripts/INDEX.md`. The index becomes a **sync artifact**, not a repo artifact.

Declaring beats scanning here. Today's `build-executable-index.sh` parses `meta.whenToUse` out of
each executable's header, which is the fragile part; a pack that owns its own `index.yaml` keeps its
entries intact through extraction, and the merge becomes data rather than a tree walk. Merge order is
**pack dependency order, then name within a pack** — `core` first, so the substrate reads before the
things built on it. Add this to
[step B8](../05-steps/b8-migrate-hooks.md) — the hook and its data source have to move together,
or SessionStart silently surfaces nothing.

---

**Note on names after extraction:** a pack-shipped workflow runs as `/<pack>:<name>`
([§8](../08-native-mechanisms.md)), so each `index.yaml` entry records the *unqualified* name and the
merge qualifies it with the pack — otherwise the surfaced catalog advertises `/stop-review-sweep`
while the harness only answers to `/meta:stop-review-sweep`.

**Leads to:** [Decisions — executable index](../04-decisions.md#51-settled) ·
[Step B8](../05-steps/b8-migrate-hooks.md) ·
[Rec E — `cc-harness sync`](../03-recommendations/E-harness-cli.md)
**Audit:** [H4 — the full write-up](../audit/02-design-holes.md#h4--the-executable-index-does-not-survive-extraction-found-while-checking-c6) ·
[C6 — `stop-review-sweep` is not dead](../audit/03-corrected-facts.md#c6--one-dead-reference-and-one-false-alarm-i-raised)
