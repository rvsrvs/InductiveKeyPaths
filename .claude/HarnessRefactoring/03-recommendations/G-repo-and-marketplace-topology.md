# G — Repo + marketplace topology

*Plan §4.7.* Up: [Recommendations index](README.md) · [Map](../README.md)
Depends on: [Rec B — pack decomposition](B-pack-repos.md) · [Rec F — git mechanics](F-git-mechanics.md)

**Decided:** `core` in its own repo (strict semver, slow, heavily tested); everything else in a
monorepo with the marketplace.

A marketplace `source` supports three forms — the second makes this topology free:

```jsonc
"source": "./packs/plan-lifecycle"            // same repo
"source": { "source": "git-subdir",           // another repo, pinned
            "url": "https://github.com/computecycles/rvs-harness-core.git",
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
rvs-harness-core/                  # SEPARATE repo
  .claude-plugin/plugin.json
  skills/ commands/ scripts/ scripts/lib/ hooks/ hooks-handlers/
  rules/{claude,grok,quill}.md

rvs-harness/                       # monorepo + marketplace
  .claude-plugin/marketplace.json
  packs/
    plan-lifecycle/
      .claude-plugin/plugin.json
      skills/          # discovered — dirs, may own references/ assets/
      commands/        # explicit — .md files; subdirs namespace them (commands/wiki/lint.md → /wiki:lint)
      scripts/         # bash 5 mechanism — serves BOTH
      hooks/hooks.json  hooks-handlers/
      workflows/*.workflow.yaml + generated/{claude,grok}/
    meta/ vcs/ swift/ knowledge/ vendor/
  emitters/claude.sh  emitters/grok.sh
  bin/harness
  archetypes/swiftui-app.yaml
```

**`${CLAUDE_PLUGIN_ROOT}` is the relocatability fix** *for own-pack references only.* Installed
plugins are copied to a cache path, so nothing may use repo-relative self-references. This is the
same rewrite [§3.3](../02-findings/03-portability-classifier.md) requires — but see
[§3.10](../02-findings/10-plugin-root-insufficient.md): it does not reach across packs, and 44 skills
need to.

**Rules ownership** ([§3.1](../02-findings/01-multi-runtime.md)'s third artifact class). `core` ships
the runtime-neutral discipline as `core/rules/{claude,grok,quill}.md`; each project's own `CLAUDE.md`
and `.grok/rules/` append project-specific rules on top. `harness sync` concatenates core's defaults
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
