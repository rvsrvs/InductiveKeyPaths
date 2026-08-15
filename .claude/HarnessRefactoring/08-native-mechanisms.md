# Native mechanisms — what Claude Code gives you, and what `harness` must supply

*Up: [Map](README.md)*

This page exists because the boundary between "the harness already does this" and "we must build it"
is where the design is easiest to get wrong: assume a mechanism exists and you build nothing;
assume it does not and you rebuild what the harness already gives you. One table, one place.

**All rows re-probed 2026-08-15** against `claude` 2.1.229 with `claude plugin validate --strict` and
by inspecting `~/.claude/plugins/`. The **Status** column is the important one: *documented* means you
may rely on it; *empirical* means it works today, was found by observation, and needs a
[`harness doctor`](05-steps/b6-doctor-and-split.md) assertion so a Claude Code upgrade fails loudly
rather than silently.

## The table

| Mechanism | Status | What it gives you | Consequence for this plan |
|---|---|---|---|
| `plugin.json` **`dependencies`** | **verified** | array of `plugin@marketplace`; `claude plugin prune` removes orphans | **`requires:` convention deleted** — see below |
| **`<pack>/bin` prepended to `PATH`** | **empirical** | a pack can ship an executable | this is how `harness` gets on `PATH` — see below |
| `${CLAUDE_PLUGIN_ROOT}` | documented | the *calling* pack's cache dir | own-pack refs only ([F10](02-findings/10-plugin-root-insufficient.md)) |
| `${CLAUDE_SKILL_DIR}` | documented | the calling skill's dir | own-resource refs; 9 skills already use it |
| `<plugin>:<name>` addressing | **verified** | skills and commands are namespaced by pack | **renames the whole invocation surface** — see below |
| `disable-model-invocation: true` | documented | the native form of `invocation: explicit` | emit it in [B12](05-steps/b12-split-commands.md) |
| `hide-from-slash-command-tool` | documented | keeps a command out of the menu | 5 uses in the shipped marketplace |
| `argument-hint`, `allowed-tools` | documented | command arg + tool declaration | emit in [B12](05-steps/b12-split-commands.md) |
| commands in **subdirectories** | **verified** | `commands/wiki/lint.md` → `/wiki:lint` | a third option in [B13](05-steps/b13-collapse-families.md) |
| `userConfig` in `plugin.json` | documented | per-install config, `--config k=v` | a native home for pack config; unexplored |
| `claude plugin validate [--strict]` | documented | validates manifests **and** skills | the gate for [B4](05-steps/b4-repos-and-marketplace.md), [B7](05-steps/b7-extract-core.md) |
| `claude plugin tag` | documented | tags `name--vX.Y.Z`, checks manifest vs marketplace entry | use it in [B7](05-steps/b7-extract-core.md) |
| `claude plugin marketplace add\|list\|remove` | documented | **non-interactive** — no `/plugin` session needed | drives [B4](05-steps/b4-repos-and-marketplace.md) |
| `~/.claude/skills/<name>` → `<name>@skills-dir` | documented | a pack auto-loads with no marketplace at all | the dev loop for [B5](05-steps/b5-prove-the-loop.md) |
| plugin cache layout | **internal** | `~/.claude/plugins/cache/<marketplace>/<pack>/<version>/` | `harness exec` arm 3 depends on it — assert it |
| `installed_plugins.json` | **internal** | the installed set, `"version": 2` | same |
| marketplace `source` forms | verified | `"./rel/path"` · `git-subdir` · `url` | [§7.1](06-reference-schemas.md#71-marketplacejson--at-repoclaude-pluginmarketplacejson) |
| **Grok reads `.claude-plugin/`** | **verified** | `grok plugin validate` / `marketplace add` accept Claude's manifests | **one pack, both hosts** — [§9.1](09-target-state.md#91-one-pack-both-hosts) |
| **Grok plugin components** | **verified** | `skills/` `commands/` `agents/` `hooks/hooks.json` `.mcp.json` — **no workflows** | workflows are the only component needing sync |
| **Grok workflow scopes** | documented | `<repo>/.grok/workflows/` **and `~/.grok/workflows/`** | user scope removes most of [H3](audit/02-design-holes.md) |
| Grok plugins off by default | documented | `[plugins] enabled = [...]` in `~/.grok/config.toml` | unlike Claude, enabling is opt-in per pack |
| Grok trust model | documented | hooks/MCP inert until `--trust`; `~/.grok/plugins/` auto-trusted | project `.grok/plugins/` needs explicit trust |

## The three rows that carry the most weight

### `dependencies` — declare the pack graph natively

Nothing in the shipped marketplaces uses this field, which makes it easy to conclude it does not
exist. It does:

```text
$ claude plugin validate <plugin with "dependencies": ["core@rvs-harness"]> --strict
✔ Validation passed

$ claude plugin validate <plugin with "dependencies": {"core": "^1.0.0"}> --strict
✘ dependencies: Invalid input: expected array, received object

$ claude plugin validate <plugin with "totallyBogusField"> --strict
⚠ totallyBogusField: Unknown field 'totallyBogusField'. Claude Code ignores it at load time.
```

Unknown fields warn; `dependencies` does not. It is a **recognised array of `plugin@marketplace`
strings**, and `claude plugin prune|autoremove` exists to "remove auto-installed dependencies that are
no longer needed" — so installation is meant to be transitive.

So declare the [Rec B](03-recommendations/B-pack-repos.md) graph in the manifests rather than by
convention, and `harness doctor` needs no unmet-requires check. The one thing still unverified is
whether install genuinely *resolves* the array — [B5](05-steps/b5-prove-the-loop.md) is where you
find out, and the answer decides how much of `doctor` survives.

**Method note:** absence from a corpus is not absence from a schema. Where a claim is about what the
toolchain permits, probe the validator.

### `<pack>/bin` lands on `PATH` — how `harness` is reachable

A pack can ship an executable and have it on `PATH` for free. A live session's `PATH` contains:

```text
/Users/rvs/.claude/plugins/cache/claude-code-plugins/agent-sdk-dev/1.0.0/bin
/Users/rvs/.claude/plugins/cache/claude-code-plugins/plugin-dev/0.1.0/bin
/Users/rvs/.claude/plugins/cache/claude-code-plugins/pr-review-toolkit/1.0.0/bin
```

— for three plugins, **none of which ship a `bin/` directory at all**. Claude Code speculatively
prepends `<installPath>/bin` for every installed plugin. So `core/bin/harness` works with zero
sysadmin.

Two caveats, both load-bearing:

1. It is **undocumented** — a convention in build 2.1.229, not a contract. Assert it in
   [`harness doctor`](05-steps/b6-doctor-and-split.md).
2. It is **Claude-Code-only**. Grok Build and QuillCode get no such injection, and
   [F1](02-findings/01-multi-runtime.md)'s whole point is that this is a multi-runtime system. The
   dual-dispatch template (`HARNESS=$(harness exec detect-agent-harness --print)`) would fail under
   Grok. [B0](05-steps/b0-harness-exec.md) therefore also installs a `~/.local/bin` symlink.

### Extraction renames everything

Plugin components are addressed as `<plugin>:<name>`. After [B7](05-steps/b7-extract-core.md),
`skill-review` is `meta:skill-review` and `/plan-implement` is `/plan-lifecycle:plan-implement`.

This reaches further than the cross-pack **script** refs of
[F10](02-findings/10-plugin-root-insufficient.md) and the cross-pack **workflow** dispatch of
[Rec B](03-recommendations/B-pack-repos.md): it also renames the 25 cross-skill **prose** references
and the `/name` signatures documented in 19 SKILL.md files. Note that *extraction* triggers this, not
the later family collapse — so the sweep belongs in [B3](05-steps/b3-frontmatter-axes.md), enforced
by [B6](05-steps/b6-doctor-and-split.md).

## Two smaller corrections

**An empty marketplace loads, but is not `--strict`-clean.** It installs fine;
`claude plugin validate --strict` fails on
`⚠ plugins: Marketplace has no plugins defined`. Do not add the strict gate to CI until
[B7](05-steps/b7-extract-core.md) lists `core`.

**Commands are not restricted to flat files.** Subdirectories are supported and namespace the command
(`commands/wiki/lint.md` → `/wiki:lint`). What a command file cannot own is an *adjacent resource
directory* — which is why conversion waits until `references/` and `scripts/` have moved to pack
level. The namespacing gives [B13](05-steps/b13-collapse-families.md) a third option.

---

**Re-derive any row:**

```bash
claude plugin validate <path> --strict     # field recognition, skill frontmatter
echo "$PATH" | tr ':' '\n' | grep plugins  # the bin/ injection
python3 -c "import json;print(json.load(open('$HOME/.claude/plugins/installed_plugins.json'))['version'])"
```

**Audit:** [§7 — how these were probed](audit/07-second-review.md#a--factual-errors-all-re-verified-today) ·
[§8 — revision log](audit/08-revision-log.md)
