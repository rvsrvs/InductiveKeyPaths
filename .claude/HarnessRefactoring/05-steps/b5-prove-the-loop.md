# B5 · Prove the loop with two throwaway packs

*Track B, step 5. Was sequence step 5 — which said this was interactive. It is not.*
Up: [Steps](README.md) · [Map](../README.md)

This is the cheapest possible test of the three things that can invalidate
[B7](b7-extract-core.md)–[B10](b10-extract-remaining-packs.md). Two packs, not one: the one-skill
case only tests `${CLAUDE_PLUGIN_ROOT}`, which was never the risk.

**Precondition** — [B0](b0-harness-exec.md). You need a working `harness exec` to test arm 3 against.
[B4](b4-repos-and-marketplace.md) is *not* a precondition — see below.

## You do not need the marketplace for this

`claude plugin init <name>` scaffolds into `~/.claude/skills/<name>/` and **auto-loads next session
as `<name>@skills-dir`**. No marketplace, no repo, no install step. Use it.

```bash
claude plugin init tp-a --description "throwaway pack A"
claude plugin init tp-b --description "throwaway pack B" --with hooks

mkdir -p ~/.claude/skills/tp-a/scripts ~/.claude/skills/tp-a/bin
printf '#!/usr/bin/env bash\necho "A-script ran from $0"\n' > ~/.claude/skills/tp-a/scripts/hello.sh
chmod +x ~/.claude/skills/tp-a/scripts/hello.sh
cp .claude/bin/harness ~/.claude/skills/tp-a/bin/harness
```

Add `"dependencies": ["tp-a@skills-dir"]` to `~/.claude/skills/tp-b/.claude-plugin/plugin.json`, and
register a trivial hook in `tp-b`. Then:

```bash
claude plugin validate ~/.claude/skills/tp-a --strict
claude plugin validate ~/.claude/skills/tp-b --strict
```

Restart Claude Code — `@skills-dir` packs load at session start.

**Done when** — all four run clean *in a session*, i.e. resolving **from the cache, not your source
tree**:

```bash
echo "$PATH" | tr ':' '\n' | grep 'tp-a'      # <pack>/bin really is prepended — see §8
which harness                                  # resolves to tp-a's copy
harness exec --which hello.sh                  # arm 3: cross-pack, from the installed set
harness exec hello.sh                          # actually runs
```

Plus the hook from `tp-b` fires, and:

```bash
claude plugin uninstall tp-b@skills-dir
claude plugin prune --dry-run                  # does it offer to remove tp-a?
```

That last one is the open question from
[SR-A1](../audit/07-second-review.md#a1--pluginjson-does-have-a-dependencies-field-changes-the-design):
`dependencies` is a real, validated field, but whether install is genuinely transitive is the one
thing not yet verified. This is where you find out — and the answer decides how much of
[`harness doctor`](b6-doctor-and-split.md) you still need to write.

**Back out by**

```bash
rm -rf ~/.claude/skills/tp-a ~/.claude/skills/tp-b
```

**Size** — half a day.

---

**Reads:** [§8 native mechanisms](../08-native-mechanisms.md) ·
[F10](../02-findings/10-plugin-root-insufficient.md) ·
[audit — why this became two packs](../audit/04-gaps-closed.md)
