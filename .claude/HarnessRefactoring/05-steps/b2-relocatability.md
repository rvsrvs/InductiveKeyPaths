# B2 · Fix relocatability

*Track B, step 2. Was sequence step 2.* Up: [Steps](README.md) · [Map](../README.md)

44 skills resolve resources through `$(git rev-parse --show-toplevel)/.claude/…`. Those refs are
three classes, not one ([F10](../02-findings/10-plugin-root-insufficient.md)), and only the first two
are fixed by `${CLAUDE_PLUGIN_ROOT}`.

**Precondition** — [B1](b1-break-edges.md), because the cross-pack class cannot be rewritten until
the graph is a DAG and `cc-harness exec` resolves.

**Action**

| Class | Rewrite to | Mechanical? |
|---|---|---|
| own-resource (skill → its own `scripts/`) | `${CLAUDE_SKILL_DIR}/…` — 9 skills already do, and it is substituted for project skills today, not only plugin skills | yes |
| cross-skill, same pack | **`cc-harness exec <script>` too** — not `${CLAUDE_PLUGIN_ROOT}`, which is unset until the pack is installed as a plugin and would leave the tree broken from here to extraction | yes |
| cross-pack | `cc-harness exec <script>` | needed [B1](b1-break-edges.md) first |

`${CLAUDE_PLUGIN_ROOT}` is still the right variable in one place: `hooks/hooks.json`, which only
exists once a pack is a plugin ([B8](b8-migrate-hooks.md)). In skill bodies, use `${CLAUDE_SKILL_DIR}`
for your own files and `cc-harness exec` for anyone else's; that pair works identically in the working
tree, in a `@skills-dir` pack, and in the plugin cache.

Also covers the two out-of-scope skills. **"Out of scope" is not "untouched":** `law-verify` and
`vision-consistency-review` both reach `.claude/scripts/session-subagent-audit.sh` — a **`core`**
script — through `git rev-parse`. Staying in `.claude/` exempts a skill from *extraction*, never from
*relocatability*. They break the moment `core` leaves the repo.

**Done when**

```bash
grep -rl 'rev-parse --show-toplevel' .claude/skills/*/SKILL.md   # empty
cc-harness exec --which session-subagent-audit.sh                   # resolves (arm 2, working tree)
```

The second command is the one that matters: it proves
[B0](b0-harness-exec.md)'s working-tree arm is carrying the tree through the gap before
[B7](b7-extract-core.md).

**Back out by** — `git revert`. Purely textual; no files moved.

**Size** — 2–3 days. Mechanical, but 44 files and the last class needs reading.

---

**Reads:** [F10](../02-findings/10-plugin-root-insufficient.md) ·
[F3](../02-findings/03-portability-classifier.md) ·
[Rec D — out-of-scope is not untouched](../03-recommendations/D-command-split-and-collapse.md#residue-resolved)
