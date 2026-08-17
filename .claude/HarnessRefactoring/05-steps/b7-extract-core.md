# B7 · Extract `core` into its own repo

*Track B, step 7. Was sequence step 7.* Up: [Steps](README.md) · [Map](../README.md)

`core` first, because it exercises the harder source form (another repo, pinned by `sha`) while
the pack is small — 8 skills, no workflows.

**Precondition** — [B6](b6-doctor-and-split.md): `pack split` exists and `doctor` is green.

**Action**

1. Work on a **clone**, never the live repo ([Rec F](../03-recommendations/F-git-mechanics.md)).
2. `cc-harness pack split` the 8 skills plus `scripts/` (the 13 + 3 in
   [§9.6](../09-target-state.md#96-scripts--the-derived-assignment)), `scripts/lib/` (11),
   `rules/{claude,grok,quill}.md`, `bin/cc-harness`, and the track-A tooling — `emitters/`, `schemas/`,
   `WorkflowSpec/` ([Rec G](../03-recommendations/G-repo-and-marketplace-topology.md)) — into
   `harness-core`. The `.build/` directory is gitignored and rebuilt on first use.
3. Tag it. `claude plugin tag .` creates `core--v0.1.0` **and validates that `plugin.json` and the
   enclosing marketplace entry agree** — which is exactly the mistake this step invites.
4. Add the entry to the marketplace as the **`url` form, pinned by `sha`**:

```jsonc
{ "name": "core", "description": "Shared mechanism layer", "category": "development",
  "source": { "source": "url", "url": "git@github.com:ComputeCycles/cc-harness-core.git",
              "sha": "<git -C $HR_WORK/harness-core rev-parse HEAD>" } }
```

**Not** `git-subdir` with `"path": "."` — that installs an empty pack (Claude Code's sparse pattern
for `.` excludes every directory) and Grok rejects it; found when this step ran, corrected in
[§7.1](../06-reference-schemas.md#71-marketplacejson--at-repoclaude-pluginmarketplacejson) and
[Rev 9](../audit/08-revision-log.md#rev-9--the-run-corrections). A tag can be moved; the `sha` is
what makes the pin reproducible, and the tag stays useful as a human-readable name for the same
commit. The repo is private, so the URL is the SSH form ([B4](b4-repos-and-marketplace.md)); push
the commit **before** installing, or the marketplace fetch fails.

5. **Repoint the symlink.** `bin/cc-harness` has just left the InductiveKeyPath tree, so
   `~/.local/bin/cc-harness` now dangles:

   ```bash
   ln -sf $HR_WORK/harness-core/bin/cc-harness ~/.local/bin/cc-harness
   cc-harness --version
   ```

   The clone, not the plugin cache: the cache path carries the version number and changes on every
   `core` update. `cc-harness doctor` warns if the clone's version and the installed pack's differ.
6. Install and enable it. Scope is per pack ([§5.1](../04-decisions.md#51-settled)); `core` is the
   substrate for every project, so `--scope user` is the natural choice — the "done when" below shows
   it. In Grok: add `core` to `enabled` under `[plugins]` in `~/.grok/config.toml`
   ([§9.7](../09-target-state.md#97-your-machine--every-scope-both-hosts)).

**Done when**

```bash
claude plugin install core@cc-harness --scope user
claude plugin list | grep core
cc-harness exec --which check-portability.sh    # arm 3 now — resolving from the plugin cache
cc-harness doctor                               # still green with core out of the tree
readlink ~/.local/bin/cc-harness                # …/harness-core/bin/cc-harness — not the old worktree path
```

Run the third command from a directory *outside* the InductiveKeyPath worktree as well: inside it,
arm 2 still finds `.claude/scripts/` until the deletion commit lands, which is why the deletion is a
separate commit below.

The third command is the real test: it proves the tree survived `core` leaving. If it still reports
arm 2, the old copies are still in `.claude/` and you have not actually extracted anything.

**Back out by**

```bash
claude plugin uninstall core@cc-harness
git revert <the commit that deleted core's files from .claude/>
```

Keep those two as **separate commits** — deletion from `.claude/` last — so the revert is one commit.

**Size** — 1–2 days.

---

**Reads:** [Rec F](../03-recommendations/F-git-mechanics.md) ·
[Rec G](../03-recommendations/G-repo-and-marketplace-topology.md) ·
[§7.1](../06-reference-schemas.md#71-marketplacejson--at-repoclaude-pluginmarketplacejson)
