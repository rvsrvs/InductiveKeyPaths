# Verified reference schemas

*Plan §7.* Up: [Map](README.md)

All verified against `~/.claude/plugins/marketplaces/` on 2026-08-15 — see
[audit §1](audit/01-verified-claims.md).

## 7.1 `marketplace.json` — at `<repo>/.claude-plugin/marketplace.json`

```jsonc
{
  "$schema": "https://json.schemastore.org/claude-code-marketplace.json",
  "name": "harness",
  "version": "1.0.0",
  "description": "Swift project cc-harness packs",
  "owner": { "name": "Van Simmons" },
  "plugins": [
    { "name": "core", "description": "Shared mechanism layer", "category": "development",
      "source": { "source": "url",
                  "url": "git@github.com:ComputeCycles/cc-harness-core.git",
                  "sha": "30287f5e3f122a646d1ac5ca3ab96e130c52a3ad" } },
    { "name": "plan-lifecycle", "description": "Plan/phase/issue methodology",
      "category": "development", "source": "./packs/plan-lifecycle" }
  ]
}
```

Optional top-level `renames: { "old": "new" }` is supported. **`core` is a whole repository, so
its entry is the `url` form, pinned by `sha`.** Do not use `git-subdir` with `"path": "."` for it:
Claude Code writes the sparse-checkout pattern `/*` + `!/*/` for that path, so every directory is
excluded and the pack installs **empty**; Grok rejects the entry outright (found in B7, logged in
[Rev 9](audit/08-revision-log.md#rev-9--the-run-corrections)). `git-subdir` is for a pack that is a
subdirectory of another repo — the `ref`/`sha` pair is that form's convention; the `url` form
carries `sha` alone, which is the universal pin
([SR-A6](audit/07-second-review.md#a6--every-real-world-entry-pins-both-ref-and-sha-is-not-quite-true)).
The `sha` is what makes the pin reproducible (a tag can be moved); the marketplace re-pins it in a
follow-up PR after every `core` release.

## 7.2 `plugin.json` — at `<pack>/.claude-plugin/plugin.json`

```jsonc
{
  "name": "plan-lifecycle",
  "version": "1.0.0",
  "description": "Plan, phase and issue lifecycle skills and workflows",
  "author": { "name": "Van Simmons" },
  "dependencies": ["core@cc-harness", "vcs@cc-harness"]
}
```

**`dependencies` is a native field.** `claude plugin validate --strict` accepts an array of
`plugin@marketplace` strings, rejects the object form with "expected array", and does **not** emit
the unknown-field warning it gives a genuinely unrecognised key. Note that no manifest in the shipped
marketplaces uses it, so its absence there is not evidence of its absence from the schema — probe the
validator, not the corpus ([§8](08-native-mechanisms.md)).

Declare the [Rec B](03-recommendations/B-pack-repos.md) graph here rather than by convention.
The docs say install is transitive; [§5.2 #1](04-decisions.md#52-open) keeps it open until
[B5](05-steps/b5-prove-the-loop.md) has observed it. Two `--strict` requirements found by probing the
validator: `author` on a `plugin.json`, and `description` on a `marketplace.json`.

## 7.3 Project opt-in — `<project>/.claude/settings.json`

```jsonc
{
  "enabledPlugins": {
    "core@cc-harness": true,
    "standards@cc-harness": true,
    "vcs@cc-harness": true,
    "swift@cc-harness": true,
    "plan-lifecycle@cc-harness": true
  }
}
```

This *enables*; it does not *install*. A machine that has never installed a pack ignores the entry
until `claude plugin marketplace add` + `claude plugin install` have run there (documented, as of
2.1.195). `cc-harness new` ([B14](05-steps/b14-archetypes.md)) scripts that bootstrap.

## 7.4 `hooks/hooks.json`

Target for the 5 declarations currently in `.claude/settings.json` (PreToolUse ×3, SessionStart,
PostToolUse), all of which today use `$CLAUDE_PROJECT_DIR` and a hardcoded `/opt/homebrew`. See
[step B8](05-steps/b8-migrate-hooks.md) — the project-level declarations must be deleted in the
same commit or every guard fires twice.

```jsonc
{
  "description": "…",
  "hooks": {
    "SessionStart": [
      { "hooks": [ { "type": "command",
                     "command": "${CLAUDE_PLUGIN_ROOT}/hooks-handlers/session-start.sh" } ] }
    ]
  }
}
```

## 7.5 Worked example — a workflow spec

Source of truth, authored:

```yaml
# issue-compliance-check.workflow.yaml
meta:
  name: issue-compliance-check
  description: Check one open bug for actionability compliance.
  pack: plan-lifecycle

args:
  - name: bugId
    type: string
    required: true

phases:
  - title: Check

steps:
  # Step 1 — the deterministic half. No model involved.
  - id: evaluate
    phase: Check
    kind: script
    run: "scripts/issue-compliance-eval.sh ${args.bugId}"
    capability: read
    emits: json
    branch:
      - when: "evaluate.state == 'already-flagged'"
        return:
          bugId: "${args.bugId}"
          action: already-flagged
          reason: "${evaluate.reason}"

  # Step 2 — the only part that needs an agent. Ids are identifiers — no hyphens (Rec H).
  - id: write_label
    phase: Check
    kind: agent
    capability: execute
    prompt: >-
      Run exactly this command …
      ${evaluate.state == 'compliant' ? 'compliance-ok' : 'needs-actionability'}

return:
  bugId: "${args.bugId}"
  action: "${evaluate.state == 'compliant' ? 'compliant' : 'flagged'}"
  labelWritten: "${write_label.ok}"
```

**Quote every `${…}` value.** A ternary contains a colon-space, which YAML reads as a mapping separator in a
plain scalar — the example above is invalid without the quotes. This is the one ergonomic cost of
YAML over TOML, where every value is quoted already, and it is worth a `spec-gate.sh` check that
rejects an unquoted expression rather than letting the parser produce a confusing error.

`run:` names the script relative to the pack (`scripts/<name>.sh`); it is the *printer* that decides
how that resolves on each host — a repo-relative path while the workflow lives in `.claude/`, and
`cc-harness exec <name>.sh` once it ships in a pack ([B9](05-steps/b9-extract-knowledge.md)+). Keeping
the spec free of `harness` is what lets track A run without [B0](05-steps/b0-harness-exec.md).

Companion script `scripts/issue-compliance-eval.sh` emits one JSON object:
`{ bugId, state, hasOwner, hasResolution, hasHorizon, missing, reason }` where `state` is
`already-flagged | already-ok | compliant | non-compliant | error`.

Effect, measured against the current hand-written pair:

| | Agent calls | Prose-rule lines | Who decides compliance |
|---|---|---|---|
| JS today | 4 | 0 | the JS regex |
| Rhai today | 1 | 20 | **the model** |
| Generated JS | 2 | 1 | the script |
| Generated Rhai | 2 | 1 | the same script |

> This example is the payload of [step A1](05-steps/a1-pilot-eviction.md), and the expression
> strings in it are what [Rec H](03-recommendations/H-spec-format-and-grammar.md) exists to bound.
