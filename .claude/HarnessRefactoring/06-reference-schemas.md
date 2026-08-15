# Verified reference schemas

*Plan §7.* Up: [Map](README.md)

All verified against `~/.claude/plugins/marketplaces/` on 2026-08-15 — see
[audit §1](audit/01-verified-claims.md).

## 7.1 `marketplace.json` — at `<repo>/.claude-plugin/marketplace.json`

```jsonc
{
  "$schema": "https://json.schemastore.org/claude-code-marketplace.json",
  "name": "rvs-harness",
  "version": "1.0.0",
  "description": "Swift project harness packs",
  "owner": { "name": "Van Simmons" },
  "plugins": [
    { "name": "core", "description": "Shared mechanism layer", "category": "development",
      "source": { "source": "git-subdir",
                  "url": "https://github.com/computecycles/rvs-harness-core.git",
                  "path": ".", "ref": "v0.1.0",
                  "sha": "30287f5e3f122a646d1ac5ca3ab96e130c52a3ad" } },
    { "name": "plan-lifecycle", "description": "Plan/phase/issue methodology",
      "category": "development", "source": "./packs/plan-lifecycle" }
  ]
}
```

Optional top-level `renames: { "old": "new" }` is supported. **`sha` is the universal pin; `ref` is
a `git-subdir` convention** — across the 286 plugins in `claude-plugins-official`, 82 of 83
`git-subdir` entries carry both, while all 150 `url` entries carry `sha` alone
([SR-A6](audit/07-second-review.md#a6--every-real-world-entry-pins-both-ref-and-sha-is-not-quite-true)).
Pin both for `core` regardless: without the `sha` you do not get the reproducibility the pinned-tag
story claims, since a tag can be moved. The `ref` above matches the `v0.1.0` tag cut in
[B7](05-steps/b7-extract-core.md).

## 7.2 `plugin.json` — at `<pack>/.claude-plugin/plugin.json`

```jsonc
{
  "name": "plan-lifecycle",
  "version": "1.0.0",
  "description": "Plan, phase and issue lifecycle skills and workflows",
  "author": { "name": "Van Simmons" },
  "dependencies": ["core@rvs-harness", "vcs@rvs-harness"]
}
```

**`dependencies` is a native field.** `claude plugin validate --strict` accepts an array of
`plugin@marketplace` strings, rejects the object form with "expected array", and does **not** emit
the unknown-field warning it gives a genuinely unrecognised key. Note that no manifest in the shipped
marketplaces uses it, so its absence there is not evidence of its absence from the schema — probe the
validator, not the corpus ([§8](08-native-mechanisms.md)).

Declare the [Rec B](03-recommendations/B-pack-repos.md) graph here rather than by convention.
Whether install genuinely *resolves* the array is [open question 4](04-decisions.md#52-open), and
[B5](05-steps/b5-prove-the-loop.md) answers it.

## 7.3 Project opt-in — `<project>/.claude/settings.json`

```jsonc
{
  "enabledPlugins": {
    "core@rvs-harness": true,
    "vcs@rvs-harness": true,
    "swift@rvs-harness": true,
    "plan-lifecycle@rvs-harness": true
  }
}
```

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

  # Step 2 — the only part that needs an agent.
  - id: write-label
    phase: Check
    kind: agent
    capability: execute
    prompt: >-
      Run exactly this command …
      ${evaluate.state == 'compliant' ? 'compliance-ok' : 'needs-actionability'}

return:
  bugId: "${args.bugId}"
  action: "${evaluate.state == 'compliant' ? 'compliant' : 'flagged'}"
  labelWritten: "${write-label.ok}"
```

**Quote every `${…}` value.** A ternary contains a colon-space, which YAML reads as a mapping separator in a
plain scalar — the example above is invalid without the quotes. This is the one ergonomic cost of
YAML over TOML, where every value is quoted already, and it is worth a `spec-gate.sh` check that
rejects an unquoted expression rather than letting the parser produce a confusing error.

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
