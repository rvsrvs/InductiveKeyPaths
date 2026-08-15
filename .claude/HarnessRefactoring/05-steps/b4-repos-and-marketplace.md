# B4 · Create both repos and the marketplace

*Track B, step 4. Was sequence step 4, with the commands filled in.*
Up: [Steps](README.md) · [Map](../README.md)

Stand the marketplace up *before* moving a skill, so there is somewhere correct to relocate to.

**Precondition** — [B3](b3-frontmatter-axes.md), so every skill already declares which pack it belongs
to.

## Decide these three first

They are not decidable later, and the plan currently leaves all three implicit.

1. **Is `rvs-harness-core` public or private?** A private repo means every machine that installs it
   needs git credentials, and the `https://…` form in
   [§7.1](../06-reference-schemas.md#71-marketplacejson--at-repoclaude-pluginmarketplacejson) will
   prompt. If private, settle SSH-vs-token now.
2. **Is `rvs` your GitHub handle?** `https://github.com/computecycles/rvs-harness-core.git` appears in §7.1 and
   [Rec G](../03-recommendations/G-repo-and-marketplace-topology.md) as though settled. Confirm it or
   mark it a placeholder.
3. **Install scope** — `user`, `project` or `local`.
   [§7.3](../06-reference-schemas.md#73-project-opt-in--projectclaudesettingsjson) shows
   `enabledPlugins` in the *project's* `.claude/settings.json`, which is checked in and therefore
   shared with anyone who clones. Probably right for `plan-lifecycle`; probably wrong while you are
   still iterating. Decide per pack.

## Action

```bash
# 1 — the monorepo that carries the marketplace
mkdir -p ~/Development/rvs-harness/.claude-plugin && cd ~/Development/rvs-harness
git init -b main
# write .claude-plugin/marketplace.json per §7.1
claude plugin validate . --strict
```

That last command **will fail** while `plugins` is empty:

```text
⚠ plugins: Marketplace has no plugins defined
✘ Validation failed (--strict treats warnings as errors)
```

An empty marketplace loads fine — the warning is real but not fatal. Do not add
`claude plugin validate --strict` to CI until [B7](b7-extract-core.md) lists `core`, or your gate is
red for the whole of B4–B7. See [§8](../08-native-mechanisms.md).

```bash
# 2 — register it from the local path; no GitHub needed yet
claude plugin marketplace add ~/Development/rvs-harness
claude plugin marketplace list

# 3 — the core repo, empty for now; B7 fills it
mkdir -p ~/Development/rvs-harness-core/.claude-plugin && cd ~/Development/rvs-harness-core
git init -b main
# write .claude-plugin/plugin.json per §7.2 — including "dependencies": [] (the field is real, see §8)
claude plugin validate . --strict
```

**Done when**

```bash
claude plugin marketplace list | grep rvs-harness
claude plugin validate ~/Development/rvs-harness            # loads; empty-plugins warning only
claude plugin validate ~/Development/rvs-harness-core --strict   # clean
```

**Back out by**

```bash
claude plugin marketplace remove rvs-harness
rm -rf ~/Development/rvs-harness ~/Development/rvs-harness-core
```

**Size** — half a day.

---

**Reads:** [Rec G](../03-recommendations/G-repo-and-marketplace-topology.md) ·
[§7.1](../06-reference-schemas.md#71-marketplacejson--at-repoclaude-pluginmarketplacejson) ·
[§8 native mechanisms](../08-native-mechanisms.md)
