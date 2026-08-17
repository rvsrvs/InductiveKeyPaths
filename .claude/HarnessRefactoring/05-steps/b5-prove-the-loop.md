# B5 · Prove the loop with two throwaway packs

*Track B, step 5. Was sequence step 5 — which said this was interactive. It is not.*
Up: [Steps](README.md) · [Map](../README.md)

This is the cheapest possible test of the three things that can invalidate
[B7](b7-extract-core.md)–[B10](b10-extract-remaining-packs.md). Two packs, not one: the one-skill
case only tests `${CLAUDE_PLUGIN_ROOT}`, which was never the risk.

**Precondition** — [B0](b0-harness-exec.md). You need a working `cc-harness exec` to test arm 3 against.
[B4](b4-repos-and-marketplace.md) is *not* a precondition — see below.

## You do not need the marketplace for this

`claude plugin init <name>` scaffolds into `~/.claude/skills/<name>/` and **auto-loads next session
as `<name>@skills-dir`**. No marketplace, no repo, no install step. Use it.

```bash
claude plugin init tp-a --description "throwaway pack A"
claude plugin init tp-b --description "throwaway pack B" --with hooks

mkdir -p ~/.claude/skills/tp-a/scripts ~/.claude/skills/tp-a/bin ~/.claude/skills/tp-a/workflows
printf '#!/usr/bin/env bash\necho "A-script ran from $0"\n' > ~/.claude/skills/tp-a/scripts/hello.sh
chmod +x ~/.claude/skills/tp-a/scripts/hello.sh
cp "$REPO/.claude/bin/cc-harness" ~/.claude/skills/tp-a/bin/cc-harness
# a pack-shipped workflow — the Claude-side delivery path Rec B relies on (§8)
cat > ~/.claude/skills/tp-a/workflows/hello.js <<'JS'
export const meta = { name: 'hello', description: 'throwaway pack-shipped workflow' }
return { ok: true }
JS
```

Add `"dependencies": ["tp-a@skills-dir"]` to `~/.claude/skills/tp-b/.claude-plugin/plugin.json`, and
register a trivial hook in `tp-b`. Then:

```bash
claude plugin validate ~/.claude/skills/tp-a --strict
claude plugin validate ~/.claude/skills/tp-b --strict
```

Restart Claude Code — `@skills-dir` packs load at session start.

**Done when** — all of these run clean *in a Claude Code session* (the Bash tool, not your terminal),
resolving **from the installed set, not your source tree**:

```bash
echo "$PATH" | tr ':' '\n' | grep -n 'tp-a'          # <pack>/bin is on PATH — appended, so a high position number
which harness                                         # ~/.local/bin/cc-harness — the symlink wins; that is expected (§8)
"$(echo "$PATH" | tr ':' '\n' | grep tp-a)/harness" --version   # and the pack's own copy also runs
cc-harness exec --which hello.sh                         # arm 3: cross-pack, from the installed set
cc-harness exec hello.sh                                 # actually runs
```

Then, still in the session: type `/tp-a:` and confirm `hello` is offered — that is the pack-shipped
workflow loading under its namespaced name. Note that `claude plugin details` does **not** list
workflows or nested commands in its inventory (checked 2026-08-15), so a live session is the only
check for those two.

Two things this step must also settle, because arm 3 depends on them: **do `@skills-dir` packs
appear in `~/.claude/plugins/installed_plugins.json` at all?** If not, arm 3 must additionally scan
`~/.claude/skills/*/.claude-plugin/plugin.json` — cheap, and worth knowing before B7. And **does the
`bin/` injection cover `@skills-dir` packs?** The first command answers it.

Plus the hook from `tp-b` fires, and:

```bash
claude plugin uninstall tp-b@skills-dir
claude plugin prune --dry-run                  # does it offer to remove tp-a?
```

That last one is the open question from
[SR-A1](../audit/07-second-review.md#a1--pluginjson-does-have-a-dependencies-field-changes-the-design):
`dependencies` is a real, validated field, and the docs now say Claude Code "auto-installs required
plugins and enables them transitively" ([§8](../08-native-mechanisms.md)) — this is where you
confirm it against a marketplace install rather than a `@skills-dir` load, and the answer decides
whether [`cc-harness doctor`](b6-doctor-and-split.md) needs a Claude-side unmet-dependency check (it
keeps the Grok-side one either way).

**Back out by**

```bash
rm -rf ~/.claude/skills/tp-a ~/.claude/skills/tp-b
```

**Size** — half a day.

---

**Reads:** [§8 native mechanisms](../08-native-mechanisms.md) ·
[F10](../02-findings/10-plugin-root-insufficient.md) ·
[audit — why this became two packs](../audit/04-gaps-closed.md)
