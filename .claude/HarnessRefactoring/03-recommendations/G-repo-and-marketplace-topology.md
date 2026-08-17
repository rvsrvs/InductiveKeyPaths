# G — Repo + marketplace topology

*Plan §4.7.* Up: [Recommendations index](README.md) · [Map](../README.md)
Depends on: [Rec B — pack decomposition](B-pack-repos.md) · [Rec F — git mechanics](F-git-mechanics.md)

**Decided:** `core` in its own repo (strict semver, slow, heavily tested); everything else in a
monorepo with the marketplace.

A marketplace `source` supports three forms — the second makes this topology free:

```jsonc
"source": "./packs/plan-lifecycle"            // same repo
"source": { "source": "git-subdir",           // another repo, pinned
            "url": "https://github.com/ComputeCycles/cc-harness-core.git",
            "path": ".", "ref": "v1.0.0", "sha": "…" }
"source": { "source": "url", "url": "…", "sha": "…" }   // whole external repo
```

So one marketplace lists mono packs by relative path **and** `core` by pinned tag. A breaking core
change is a one-line `ref` bump, not a parallel PR.

Two practical notes from [§8](../08-native-mechanisms.md): `sha` is the universal pin and `ref` is a
`git-subdir` convention; and a marketplace with `plugins: []` loads but fails
`claude plugin validate --strict`, so do not add that gate to CI until
[B7](../05-steps/b7-extract-core.md) lists `core`.

```text
harness-core/                  # SEPARATE repo — the substrate, including the workflow tooling
  .claude-plugin/plugin.json
  bin/cc-harness                      # THE shim; on PATH via ~/.local/bin symlink (+ appended plugin bin/)
  skills/ commands/ scripts/ scripts/lib/ hooks/hooks.json hooks-handlers/
  rules/{claude,grok,quill}.md
  emitters/claude.sh  emitters/grok.sh    # bash 5 wrappers over workflow-emit (Rec J)
  schemas/workflow.json                   # the JSON Schema (Rec I) — one copy, next to its consumer
  WorkflowSpec/                           # the SwiftPM package: library + workflow-emit + workflow-run

harness/                       # monorepo + marketplace
  .claude-plugin/marketplace.json
  packs/
    plan-lifecycle/
      .claude-plugin/plugin.json
      skills/          # discovered — dirs, may own references/ assets/
      commands/        # explicit — .md files; subdirs namespace them (commands/wiki/lint.md → /<pack>:wiki:lint)
      scripts/         # bash 5 mechanism — serves BOTH
      hooks/hooks.json  hooks-handlers/
      workflows/       # <name>.workflow.yaml (authored) + <name>.js (generated) — Claude Code loads the .js as /<pack>:<name>
      generated/grok/  # <name>.rhai (generated) — cc-harness sync copies these into a .grok/workflows/ scope
    standards/ meta/ vcs/ swift/ knowledge/ vendor/
  archetypes/swiftui-app.yaml
```

**Why the workflow tooling is in `core`, not the monorepo.** `cc-harness sync` (in `core/bin/cc-harness`)
runs the emitters, and every pack's specs are compiled by them; a tool that every pack depends on is
substrate by definition. Putting `emitters/`, `schemas/` and `WorkflowSpec/` at the monorepo root
would leave them outside every installable pack — nothing delivers them to a second machine, and
`harness` in the plugin cache could not find them. During track A, before either repo exists, the
same three live at `.claude/emitters/`, `.claude/schemas/` and `.claude/WorkflowSpec/` in
InductiveKeyPath and move to `core` in [B7](../05-steps/b7-extract-core.md), exactly as `bin/cc-harness`
does. `cc-harness sync` builds `workflow-emit` on demand (`swift build -c release --package-path
<core>/WorkflowSpec`) and `cc-harness doctor` reports the binary and its version.

**`${CLAUDE_PLUGIN_ROOT}` is the relocatability fix** *for own-pack references only.* Installed
plugins are copied to a cache path, so nothing may use repo-relative self-references. This is the
same rewrite [§3.3](../02-findings/03-portability-classifier.md) requires — but see
[§3.10](../02-findings/10-plugin-root-insufficient.md): it does not reach across packs, and roughly
26 skill-instances need to.

**Rules ownership** ([§3.1](../02-findings/01-multi-runtime.md)'s third artifact class). `core` ships
the runtime-neutral discipline as `core/rules/{claude,grok,quill}.md`; each project's own `CLAUDE.md`
and `.grok/rules/` append project-specific rules on top. `cc-harness sync` concatenates core's defaults
with the project layer in that order, so a project can extend but never silently lose the shared
discipline. This is the one place where "ships with every project"
([§3.4](../02-findings/04-six-clusters.md)'s claim about methodology) is enforced mechanically rather
than by convention.

---

**Schemas:** [§7.1 marketplace.json](../06-reference-schemas.md#71-marketplacejson--at-repoclaude-pluginmarketplacejson) ·
[§7.2 plugin.json](../06-reference-schemas.md#72-pluginjson--at-packclaude-pluginpluginjson) ·
[§7.3 project opt-in](../06-reference-schemas.md#73-project-opt-in--projectclaudesettingsjson)
**Leads to:** [Steps B4, B7](../05-steps/README.md)
**Audit:** [verified — three source forms, `renames`, no dependency field](../audit/01-verified-claims.md)
