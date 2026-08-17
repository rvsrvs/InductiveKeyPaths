# B0 · Build **and install** `cc-harness exec`

*Track B, step 0.* Up: [Steps](README.md) · [Map](../README.md)

Nothing in track B is safe until this exists. It is the answer to
[F10](../02-findings/10-plugin-root-insufficient.md), and
[Rec E](../03-recommendations/E-harness-cli.md) is right that it is load-bearing rather than
convenient.

## Two problems it has to solve

**1 — the chicken and egg.** `cc-harness exec <script>` resolves a script to "whichever pack owns it".
But no pack exists until [B7](b7-extract-core.md). [B2](b2-relocatability.md) rewrites every
cross-pack call site to `cc-harness exec`, four steps earlier. Between B2 and B7 — weeks — every
rewritten call resolves to nothing, and the tree is unusable. **Build both resolution arms now**, or
this is where the migration strands.

**2 — how it gets on `PATH`.** Claude Code adds every enabled plugin's `bin/` to the Bash tool's
`PATH` (documented) — but it **appends** it, after `~/.local/bin` and everything else, and it does not
cover the other two runtimes. So the `~/.local/bin` symlink you make below is the copy that actually
runs in all three; the pack's `bin/` is the fallback on a machine that has installed `core` and not
yet made the symlink. See
[§8 native mechanisms](../08-native-mechanisms.md#the-three-rows-that-carry-the-most-weight).

## Resolution order — specify this before writing a line

```text
cc-harness exec <script> [args…]

  1. $CC_HARNESS_DEV_ROOT, if set          → <root>/.claude/scripts/, <root>/.claude/skills/*/scripts/
  2. the enclosing git repo's worktree  → .claude/scripts/, .claude/skills/*/scripts/
  3. the installed pack set             → ~/.claude/plugins/cache/<marketplace>/<pack>/<ver>/scripts/
                                          read from ~/.claude/plugins/installed_plugins.json
  4. fail, naming the pack that would have owned it
```

Arms 1–2 are **working-tree mode** and carry you from [B2](b2-relocatability.md) all the way through
[B10](b10-extract-remaining-packs.md). Arm 3 is production. They coexist permanently: arm 2 is also
how you develop a pack after extraction.

Add `cc-harness exec --which <script>`, which prints the resolved path and which arm produced it. You
will use it constantly, and it turns "did B7 break everything?" from an afternoon into one command.

Arm 3 depends on the plugin cache layout, which is **internal and undocumented**. Do not treat it as
a contract — assert it in [`cc-harness doctor`](b6-doctor-and-split.md) so a Claude Code upgrade fails
loudly instead of silently resolving nothing.

## Installation — three runtimes, two routes

| Runtime | How `harness` is found | Set up by |
|---|---|---|
| Claude Code | `~/.local/bin/cc-harness` (position 34 of 40 on this machine's `PATH`); `core/bin/cc-harness` **appended** at the end as a fallback once `core` is installed | you, once, in this step; the fallback is free from [B7](b7-extract-core.md) |
| Grok Build | the same symlink | you, once, in this step |
| QuillCode | the same symlink | you, once, in this step |

The append order is **empirical, not documented** ([§8](../08-native-mechanisms.md)) — the fact of
`bin/` being on `PATH` is documented. The symlink route is what makes the multi-runtime premise of
[F1](../02-findings/01-multi-runtime.md) true; without it, `cc-harness exec` works in exactly one of the
three runtimes and the dual-dispatch template
(`HARNESS=$(cc-harness exec detect-agent-harness --print)`) fails under Grok.

**Do the symlink now, in this step**, so that arms 1–2 work everywhere before anything moves.
`~/.local/bin` is already on your `PATH` (checked 2026-08-15); if it were not, you would add
`export PATH="$HOME/.local/bin:$PATH"` to `~/.zshrc`:

```bash
mkdir -p ~/.local/bin
ln -sf "$(git rev-parse --show-toplevel)/.claude/bin/cc-harness" ~/.local/bin/cc-harness
cc-harness --version
```

The symlink target is the working-tree copy for now; [B7](b7-extract-core.md) repoints it at your
`harness-core` clone when `bin/cc-harness` moves there.

**Precondition** — none. This is genuinely the first thing.

**Action**

0. **First, amend facet (a).** Replace the hardcoded `#!/opt/homebrew/bin/bash` rule with
   "`#!/usr/bin/env bash` **+ the bash-5 guard preamble, before any other executable line**" in
   `check-scripting-language-policy.sh` **and** `block-scripting-language-policy.sh`, and re-shebang
   **every tracked shell file — not just the 61 shared scripts.** The gate walks `git ls-files`
   (facet (a): "every tracked shell script — a `*.sh`, or an extension-less file whose first line
   is a shebang naming bash/sh"), and on 2026-08-15 that is **241 `.sh` + 24 extension-less = 265
   files**, all carrying the old shebang. In the same commit, update the three places that *state*
   the rule — `CLAUDE.md` ("Bash-5 only (HARD)"), `AGENTS.md` (the two are kept in sync by
   `check-agents-claude-sync.sh`, which is itself a gate), and
   `coding-standards/references/bash/01-ScriptDevelopment.md` — or the next commit trips a different
   guard. Mechanically:

   ```bash
   cd "$REPO"
   git ls-files -z | xargs -0 grep -lZ '^#!/opt/homebrew/bin/bash' | wc -l    # 265 today
   # write the F6 preamble once to /tmp/preamble.sh, then for each file: replace line 1 with
   # '#!/usr/bin/env bash' and insert the preamble after it. Do it with one script, commit once,
   # and run the gate before committing:
   bash .claude/scripts/check-scripting-language-policy.sh
   ```

   The new rule is stricter — it asserts the version at runtime rather than inferring it from a
   path, so bash 3 can never reach line 12 — but until the gate knows about it, the very first
   commit of this step is rejected by your own tooling.
   → [§10.4](../10-language-policy.md#104-the-bash-5-guarantee-and-one-open-conflict)
1. Write `.claude/bin/cc-harness` (**bash 5 + `yq`** — [§10](../10-language-policy.md); mikefarah `yq`
   reads `installed_plugins.json` for arm 3 despite it being JSON, so `jq` is not needed and
   `lib/yq-helpers.sh` already guards the mikefarah-vs-python distinction), with the
   [F6](../02-findings/06-homebrew-prefix.md) re-exec preamble — this is the one script that
   absolutely must survive a stripped `PATH`.
2. Implement `exec` with all four arms above, plus `--which`.
3. Symlink into `~/.local/bin` as shown.
4. Nothing else. `doctor`, `pack split`, `sync` and the rest of
   [Rec E](../03-recommendations/E-harness-cli.md)'s surface wait for
   [B6](b6-doctor-and-split.md).

One exemption to write down now: `harness` itself uses `git rev-parse --show-toplevel` — that *is*
arm 2. The [B6](b6-doctor-and-split.md) `doctor` rule "no artifact contains `rev-parse
--show-toplevel`" exempts `bin/cc-harness` by name; nothing else.

**Done when**

```bash
which harness                                            # ~/.local/bin/cc-harness
cc-harness exec --which detect-agent-harness.sh             # arm 2, resolves in the worktree
cc-harness exec detect-agent-harness.sh --print             # runs
cc-harness exec no-such-script.sh; echo $?                  # non-zero, names the owning pack
env -i PATH=/usr/bin:/bin HOME="$HOME" ~/.local/bin/cc-harness --version   # survives a stripped PATH
```

**Back out by** — `rm ~/.local/bin/cc-harness` and revert `.claude/bin/`. No call site has been
rewritten yet; that is [B2](b2-relocatability.md).

**Size** — 2–3 days.

---

**Reads:** [Rec E](../03-recommendations/E-harness-cli.md) ·
[F10](../02-findings/10-plugin-root-insufficient.md) ·
[§8 native mechanisms](../08-native-mechanisms.md) ·
[F6 — the bash re-exec preamble](../02-findings/06-homebrew-prefix.md)
