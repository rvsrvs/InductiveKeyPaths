# B8 · Migrate the hooks, and the executable index with them

*Track B, step 8. Was sequence step 8.* Up: [Steps](README.md) · [Map](../README.md)

**Precondition** — [B7](b7-extract-core.md): `core` exists to hold them.

**Action**

1. All 5 declarations in `.claude/settings.json` (PreToolUse ×3, SessionStart, PostToolUse) move to
   `core/hooks/hooks.json`, with handlers under `core/hooks-handlers/`. Shape:
   [§7.4](../06-reference-schemas.md#74-hookshooksjson).
2. `$CLAUDE_PROJECT_DIR` → `${CLAUDE_PLUGIN_ROOT}` is a **semantic change, not a rename**. It
   repoints from the project tree to the plugin cache. Verify each handler still finds its inputs;
   two of them will not, and that is the next item.
3. **Delete the project-level declarations in the same commit.** Project settings hooks and plugin
   hooks both fire, so a partial migration double-runs every guard.
4. **Carry the executable-index fix** ([F11](../02-findings/11-executable-index.md)). All three of
   its moving parts break at once:
   - `build-executable-index.sh` walks `.claude/scripts/` and `.claude/workflows/`, which no longer
     exist → it moves to `core` and takes the **installed pack set** as input instead of scanning;
   - the catalog must become pack-set-relative, or a project enabling only `core` + `swift` gets 76
     rows naming executables it does not have;
   - `surface-executable-index.sh` resolves `${CLAUDE_PROJECT_DIR}` to find the index; once the hook
     lives in `core/hooks/hooks.json`, `${CLAUDE_PLUGIN_ROOT}` points at core's cache, where a
     *project-specific* index cannot live. The index becomes a `harness sync` artifact.

   The hook and its data source have to move together, or SessionStart silently surfaces nothing.

**Done when**

```bash
# exactly one declaration site
grep -c '"PreToolUse"' .claude/settings.json                    # 0
grep -c '"PreToolUse"' <core>/hooks/hooks.json                  # 1

# the guards fire once, not twice — trip one deliberately and count the output
# (this is the failure mode the plan names but never tested)

harness sync --claude && head -5 .claude/scripts/INDEX.md       # regenerated, pack-set-relative
wc -l < .claude/scripts/INDEX.md                                # fewer than 76 if you enabled a subset
```

**Back out by** — restore `.claude/settings.json` from the parent commit **and** remove
`core/hooks/hooks.json` in the same revert. Reverting only one half is the double-fire bug.

**Size** — 1–2 days. The index rework is most of it.

---

**Reads:** [F11](../02-findings/11-executable-index.md) ·
[H4](../audit/02-design-holes.md#h4--the-executable-index-does-not-survive-extraction-found-while-checking-c6) ·
[§7.4](../06-reference-schemas.md#74-hookshooksjson)
