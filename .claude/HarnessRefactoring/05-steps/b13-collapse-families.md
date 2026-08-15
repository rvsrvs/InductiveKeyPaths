# B13 · Collapse families, one pack at a time

*Track B, step 13. Was sequence step 13.* Up: [Steps](README.md) · [Map](../README.md)

Last, because it changes names and therefore what `enabledPlugins` resolves to.

**Precondition** — [B12](b12-split-commands.md).

**Action**

Collapsing `discovered` families is a **correctness** call — their descriptions compete for the
model's attention. Collapsing `explicit` families is a **maintenance** call — menu entries do not
compete, and flat multi-command families are idiomatic (`hookify` ships 4, `ralph-wiggum` 3). **Only
the first is forced.** The verdicts are in
[Rec D](../03-recommendations/D-command-split-and-collapse.md#family-collapse).

**`explicit` families are namespaced.** Keep the separate entry points *and* stop them cluttering one
flat menu, by moving them into a subdirectory:

```text
packs/knowledge/commands/wiki/{audit,ingest,query,standards}.md
                                        →  /knowledge:wiki:audit  /knowledge:wiki:ingest  …
```

That is a `git mv`, it preserves the distinct entry points, and it gets the grouping that collapsing
into a router was reaching for. Applies to the `explicit` members of `wiki-*` (4 of 6),
`project-*` (4), `issue-*` (4 of 5), `skill-*` (3 of 4), `workflow-*` (2 of 3) and `session-*` (2);
the `discovered` members (`wiki-lint`, `wiki-maintenance`, `issue-create`, `skill-review`,
`workflow-create`) stay skills ([Rec D](../03-recommendations/D-command-split-and-collapse.md#family-collapse)).

Actual collapse is reserved for the `discovered` families, where descriptions genuinely compete, and
for `obsidian-*` (merge 2, keep `defuddle`).

**Done when**

```bash
harness doctor                     # description-competition check green for discovered families
claude plugin list                 # enabledPlugins still resolves — no pack was renamed
ls ~/Development/rvs-harness/packs/*/commands/*/ 2>/dev/null   # namespaced families
```

And in a live session, `/knowledge:wiki:` offers exactly the four namespaced entries. That is the only
check that works — `claude plugin details` does not list nested commands ([§8](../08-native-mechanisms.md)).

**Back out by** — `git mv` in reverse, plus updating `enabledPlugins` if a *pack* name changed. Do
not rename packs in this step; renaming commands is cheap, renaming packs is not.

**Size** — 2–3 days.

---

**Reads:** [Rec D — family collapse](../03-recommendations/D-command-split-and-collapse.md#family-collapse) ·
[§8 native mechanisms](../08-native-mechanisms.md)
