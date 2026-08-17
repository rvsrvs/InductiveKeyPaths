# Native mechanisms — what Claude Code gives you, and what `harness` must supply

*Up: [Map](README.md)*

This page exists because the boundary between "the harness already does this" and "we must build it"
is where the design is easiest to get wrong: assume a mechanism exists and you build nothing;
assume it does not and you rebuild what the harness already gives you. One table, one place.

**All rows re-probed 2026-08-15** against `claude` 2.1.223–2.1.229 with `claude plugin validate
--strict`, `claude --plugin-dir … plugin details`, a live session's `PATH`, and the published docs
(`code.claude.com/docs/en/{plugins,plugins-reference,skills,workflows,hooks}.md`). The **Status**
column is the important one: *documented* means you may rely on it; *empirical* means it works today,
was found by observation, and needs a [`cc-harness doctor`](05-steps/b6-doctor-and-split.md) assertion
so a Claude Code upgrade fails loudly rather than silently.

## The table

| Mechanism | Status | What it gives you | Consequence for this plan |
|---|---|---|---|
| `plugin.json` **`dependencies`** | **documented** | array of `plugin@marketplace`; "auto-installs required plugins and enables them transitively"; `claude plugin prune` removes orphans | **`requires:` convention deleted** — see below; [B5](05-steps/b5-prove-the-loop.md) observes the transitivity |
| **`<pack>/bin` on `PATH`** | documented (**order empirical: appended**) | "executables added to the Bash tool's `PATH` while the plugin is enabled" — at the *end* of `PATH`, after `~/.local/bin` | `core/bin/cc-harness` is the fallback; the `~/.local/bin` symlink is the primary route — see below |
| **plugin `workflows/`** | **documented** | a plugin ships workflow scripts in `workflows/` (or the `workflows` manifest field); runs as `/<plugin>:<meta.name>` | **Claude-side workflows need no sync** — the pack carries them ([§9.5](09-target-state.md#95-workflows--the-one-component-that-still-needs-sync)) |
| `~/.claude/workflows/` | documented | user-scope workflows; project `.claude/workflows/` wins on a name clash | a third place a workflow can live; nothing here uses it |
| `${CLAUDE_PLUGIN_ROOT}` | documented | the *calling* pack's cache dir; substituted in plugin skills and `hooks.json` — **unset outside a plugin** | hooks only; skill refs use `cc-harness exec` ([B2](05-steps/b2-relocatability.md)) |
| `${CLAUDE_SKILL_DIR}` | documented | the calling skill's dir, substituted in skill content and `allowed-tools`, for project *and* plugin skills | own-resource refs; 9 skills already use it |
| `<plugin>:<name>` addressing | documented | skills, commands **and workflows** are namespaced by pack | **renames the whole invocation surface** — see below |
| `disable-model-invocation: true` | documented | the native form of `invocation: explicit`; applies to skills and commands alike (merged in 2.1+) | emit it in [B12](05-steps/b12-split-commands.md) |
| `hide-from-slash-command-tool` | **corpus only** | keeps a command out of the menu; 5 uses in the shipped marketplace, not in the docs | use sparingly; may vanish |
| `argument-hint`, `allowed-tools` | documented | command arg + tool declaration | emit in [B12](05-steps/b12-split-commands.md) |
| commands in **subdirectories** | **empirical** | every `.md` under `commands/` loads, path segments joined by `:` — `commands/wiki/lint.md` in pack `knowledge` → **`/knowledge:wiki:lint`** (observed on user-scope `commands/create-plan/references/phase-gate.md` → `create-plan:references:phase-gate`); `claude plugin details` does **not** list nested entries | the third option in [B13](05-steps/b13-collapse-families.md); and why a command cannot own an adjacent `references/` |
| `enabledPlugins` in project settings | documented | enables an *installed* plugin; does **not** install it (as of 2.1.195) | a fresh machine still needs `marketplace add` + `install` ([B4](05-steps/b4-repos-and-marketplace.md)) |
| marketplace `source.url` SSH form | documented | `git@github.com:owner/repo.git` accepted for `git-subdir` and `url` | private repos need no token config beyond your SSH key |
| `userConfig` in `plugin.json` | documented | per-install config, `--config k=v` | a native home for pack config; unexplored |
| `claude plugin validate [--strict]` | documented | validates manifests **and** skills; `--strict` also demands `plugin.json` `author` and `marketplace.json` `description` | the gate for [B4](05-steps/b4-repos-and-marketplace.md), [B7](05-steps/b7-extract-core.md) |
| `claude plugin tag` | documented | tags `name--vX.Y.Z`, checks manifest vs marketplace entry | use it in [B7](05-steps/b7-extract-core.md) |
| `claude plugin marketplace add\|list\|remove` | documented | **non-interactive** — no `/plugin` session needed | drives [B4](05-steps/b4-repos-and-marketplace.md) |
| `~/.claude/skills/<name>` → `<name>@skills-dir` | documented | a pack auto-loads with no marketplace at all | the dev loop for [B5](05-steps/b5-prove-the-loop.md) |
| plugin cache layout | **internal** | `~/.claude/plugins/cache/<marketplace>/<pack>/<version>/` | `cc-harness exec` arm 3 depends on it — assert it |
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
$ claude plugin validate <plugin with "dependencies": ["core@cc-harness"]> --strict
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
convention, and `cc-harness doctor` needs no Claude-side unmet-requires check. The docs (plugins
reference, `dependencies`) say Claude Code "auto-installs required plugins and enables them
transitively"; [B5](05-steps/b5-prove-the-loop.md) is where you watch it happen. Grok Build has no
equivalent field — packs are enabled one at a time in `~/.grok/config.toml` — so `doctor` keeps a
Grok-side check.

**Method note:** absence from a corpus is not absence from a schema. Where a claim is about what the
toolchain permits, probe the validator.

### `<pack>/bin` lands on `PATH` — how `harness` is reachable

A pack can ship an executable and have it on `PATH` for free — documented ("executables added to the
Bash tool's `PATH` while the plugin is enabled"). A live session's `PATH`, numbered:

```text
 1: /Users/rvs/.grok/bin
 …
34: /Users/rvs/.local/bin
36: /Users/rvs/.claude/plugins/cache/claude-code-plugins/agent-sdk-dev/1.0.0/bin
37: /Users/rvs/.claude/plugins/cache/claude-code-plugins/plugin-dev/0.1.0/bin
38: /Users/rvs/.claude/plugins/cache/claude-code-plugins/pr-review-toolkit/1.0.0/bin
40: /Users/rvs/.claude/plugins/cache/claude-code-plugins/plugin-dev/0.1.0/bin      (40 entries total)
```

— for three plugins, **none of which ship a `bin/` directory at all**. Claude Code speculatively adds
`<installPath>/bin` for every installed plugin, **at the end**. So `core/bin/cc-harness` works with zero
sysadmin — but only as a fallback: `~/.local/bin` (34) beats it, and so does anything else you have on
`PATH` named `harness`.

Three caveats, all load-bearing:

1. The **order** is undocumented — appended in builds 2.1.223–2.1.229. Do not rely on the pack copy
   winning; assert in [`cc-harness doctor`](05-steps/b6-doctor-and-split.md) that the *first* `harness`
   on `PATH` matches the installed `core` version, whichever copy it is.
2. It is **Claude-Code-only**. Grok Build and QuillCode get no such injection, and
   [F1](02-findings/01-multi-runtime.md)'s whole point is that this is a multi-runtime system. The
   dual-dispatch template (`HARNESS=$(cc-harness exec detect-agent-harness --print)`) would fail under
   Grok. [B0](05-steps/b0-harness-exec.md) therefore installs a `~/.local/bin` symlink as the
   **primary** route, and [B7](05-steps/b7-extract-core.md) repoints it at the `harness-core`
   clone (not the versioned cache path, which changes on every update).
3. Whether `@skills-dir` packs get the injection is unobserved; [B5](05-steps/b5-prove-the-loop.md)
   checks.

### Extraction renames everything

Plugin components are addressed as `<plugin>:<name>`. After [B7](05-steps/b7-extract-core.md),
`skill-review` is `meta:skill-review`, `/plan-implement` is `/plan-lifecycle:plan-implement`, and a
pack-shipped **workflow** `stop-review-sweep` is `/meta:stop-review-sweep` (documented for
workflows: "a plugin called `acme-tools` containing a script whose `meta.name` is `release-audit`
runs as `/acme-tools:release-audit`").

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

**Commands are not restricted to flat files — and every `.md` under `commands/` is an entry.**
Subdirectories load and namespace the command with `:` (`packs/knowledge/commands/wiki/lint.md` →
`/knowledge:wiki:lint`; the plugin prefix is always there). The same rule is why a command file
cannot own an *adjacent resource directory*: `commands/foo/references/x.md` would surface as
`/pack:foo:references:x`. That is why conversion waits until `references/` and `scripts/` have moved
to pack level. The namespacing gives [B13](05-steps/b13-collapse-families.md) a third option.
`claude plugin details` lists neither nested commands nor workflows — verify both in a live session.

---

**Re-derive any row:**

```bash
claude plugin validate <path> --strict                 # field recognition, skill frontmatter
echo "$PATH" | tr ':' '\n' | grep -nE 'plugins|\.local/bin'   # the bin/ injection, and its position
claude --plugin-dir <path> plugin details <name>       # component inventory (skills/agents/hooks/mcp/lsp only)
python3 -c "import json;print(json.load(open('$HOME/.claude/plugins/installed_plugins.json'))['version'])"
```

**Audit:** [§7 — how these were probed](audit/07-second-review.md#a--factual-errors-all-re-verified-today) ·
[§8 — revision log](audit/08-revision-log.md)
