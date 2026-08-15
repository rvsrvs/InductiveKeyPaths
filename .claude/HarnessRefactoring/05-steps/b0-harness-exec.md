# B0 · Build **and install** `harness exec`

*Track B, step 0. New — hoisted out of the old step 1, which built it, and out of the old step 6,
which built it again. See
[SR-B1](../audit/07-second-review.md#b1--harness-exec-is-built-twice-and-step-5-needs-it-before-step-6-builds-it-blocker)
and [SR-B2](../audit/07-second-review.md#b2--harness-exec-has-a-chicken-and-egg-problem-with-core-and-it-is-never-addressed-blocker).*
Up: [Steps](README.md) · [Map](../README.md)

Nothing in track B is safe until this exists. It is the answer to
[F10](../02-findings/10-plugin-root-insufficient.md), and
[Rec E](../03-recommendations/E-harness-cli.md) is right that it is load-bearing rather than
convenient.

## The two problems the old sequence left open

**1 — the chicken and egg.** `harness exec <script>` resolves a script to "whichever pack owns it".
But no pack exists until [B7](b7-extract-core.md). [B2](b2-relocatability.md) rewrites every
cross-pack call site to `harness exec`, four steps earlier. Between B2 and B7 — weeks — every
rewritten call resolves to nothing, and the tree is unusable. **Build both resolution arms now**, or
this is where the migration strands.

**2 — how it gets on `PATH`.** [F10](../02-findings/10-plugin-root-insufficient.md) decides "`core`
installs a `harness` shim on `PATH`" without naming a mechanism. There is one, and it is free inside
Claude Code — but it does not cover the other two runtimes. See
[§8 native mechanisms](../08-native-mechanisms.md#the-three-rows-that-change-the-design).

## Resolution order — specify this before writing a line

```text
harness exec <script> [args…]

  1. $HARNESS_DEV_ROOT, if set          → <root>/.claude/scripts/, <root>/.claude/skills/*/scripts/
  2. the enclosing git repo's worktree  → .claude/scripts/, .claude/skills/*/scripts/
  3. the installed pack set             → ~/.claude/plugins/cache/<marketplace>/<pack>/<ver>/scripts/
                                          read from ~/.claude/plugins/installed_plugins.json
  4. fail, naming the pack that would have owned it
```

Arms 1–2 are **working-tree mode** and carry you from [B2](b2-relocatability.md) all the way through
[B10](b10-extract-remaining-packs.md). Arm 3 is production. They coexist permanently: arm 2 is also
how you develop a pack after extraction.

Add `harness exec --which <script>`, which prints the resolved path and which arm produced it. You
will use it constantly, and it turns "did B7 break everything?" from an afternoon into one command.

Arm 3 depends on the plugin cache layout, which is **internal and undocumented**. Do not treat it as
a contract — assert it in [`harness doctor`](b6-doctor-and-split.md) so a Claude Code upgrade fails
loudly instead of silently resolving nothing.

## Installation — three runtimes, two routes

| Runtime | How `harness` is found | Set up by |
|---|---|---|
| Claude Code | `core/bin/harness`, auto-prepended to `PATH` | free, once `core` is installed ([B7](b7-extract-core.md)) |
| Grok Build | symlink in `~/.local/bin` (already on your `PATH`) | you, once, in this step |
| QuillCode | same symlink | you, once, in this step |

The Claude Code route is **empirical, not documented** ([§8](../08-native-mechanisms.md)). The
symlink route is what makes the multi-runtime premise of
[F1](../02-findings/01-multi-runtime.md) true; without it, `harness exec` works in exactly one of the
three runtimes and the dual-dispatch template
(`HARNESS=$(harness exec detect-agent-harness --print)`) fails under Grok.

**Do the symlink now, in this step**, so that arms 1–2 work everywhere before anything moves:

```bash
mkdir -p ~/.local/bin
ln -sf "$(git rev-parse --show-toplevel)/.claude/bin/harness" ~/.local/bin/harness
harness --version
```

**Precondition** — none. This is genuinely the first thing.

**Action**

1. Write `.claude/bin/harness` (bash 5, with the [F6](../02-findings/06-homebrew-prefix.md) re-exec
   preamble — this is the one script that absolutely must survive a stripped `PATH`).
2. Implement `exec` with all four arms above, plus `--which`.
3. Symlink into `~/.local/bin` as shown.
4. Nothing else. `doctor`, `pack split`, `sync` and the rest of
   [Rec E](../03-recommendations/E-harness-cli.md)'s surface wait for
   [B6](b6-doctor-and-split.md).

**Done when**

```bash
which harness                                            # ~/.local/bin/harness
harness exec --which detect-agent-harness.sh             # arm 2, resolves in the worktree
harness exec detect-agent-harness.sh --print             # runs
harness exec no-such-script.sh; echo $?                  # non-zero, names the owning pack
```

**Back out by** — `rm ~/.local/bin/harness` and revert `.claude/bin/`. No call site has been
rewritten yet; that is [B2](b2-relocatability.md).

**Size** — 2–3 days.

---

**Reads:** [Rec E](../03-recommendations/E-harness-cli.md) ·
[F10](../02-findings/10-plugin-root-insufficient.md) ·
[§8 native mechanisms](../08-native-mechanisms.md) ·
[F6 — the bash re-exec preamble](../02-findings/06-homebrew-prefix.md)
