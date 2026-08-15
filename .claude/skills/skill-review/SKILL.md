---
name: skill-review
description: This skill should be used when asked to review, audit, or check a skill for quality, SDO compliance, or conformance to skill-creator standards.
allowed-tools: [Agent, Bash, Skill]
portable: true
---

# skill-review

Review a skill against `${CLAUDE_SKILL_DIR}/references/criteria.md` **enforceable
rules**. The same `${CLAUDE_SKILL_DIR}/scripts/skill-signals.sh` signal gate and
per-family rule files in `${CLAUDE_SKILL_DIR}/references/rules/` underpin every
review — neither restates the rules.

**Vocabulary (do not conflate):**

| Term | What it is | Where defined |
|---|---|---|
| **Quality dimensions** | Four **trade-offs** used when authoring: discoverability, usability, token efficiency, improvability | `skill-creator` |
| **Enforceable rules** | Threshold/conformance checks (structure, SDO, body style, body content, interface over examples, resource focus & altitude, workflow shape, scriptability, decomposition, verification-trigger reliability) | `${CLAUDE_SKILL_DIR}/references/criteria.md` (thin index); rule content: `${CLAUDE_SKILL_DIR}/references/rules/` |

This skill **gates rules**. It does not score the four dimensions; those are design
judgment in `skill-creator`. Calling a rule family a "dimension" blurs the
trade-off language.

## Invocation

Run the signals script, then invoke the `skill-review` workflow:

1. Capture signals:

   ```bash
   SIGNALS=$(/opt/homebrew/bin/bash "${CLAUDE_SKILL_DIR}/scripts/skill-signals.sh" <name-or-path>)
   ```

2. Detect the active harness and dispatch the workflow:

   ```bash
   HARNESS_SCRIPT="${CLAUDE_CONFIG_DIR:-$HOME/.claude}/scripts/detect-agent-harness.sh"
   HARNESS=$( [[ -f "$HARNESS_SCRIPT" ]] && /opt/homebrew/bin/bash "$HARNESS_SCRIPT" --print || echo "claude" )
   ```

   | Host | Require | Invoke |
   |---|---|---|
   | `claude` | `.claude/workflows/skill-review.js` (project-scoped; see D5 spike in design doc) | Claude `Workflow` tool |
   | `grok` | `.grok/workflows/skill-review.rhai` | Grok `workflow` tool |

   Args: `{ target: '<skill name or SKILL.md path>', skillDir: '${CLAUDE_SKILL_DIR}' }`.

   Pass `skillDir: '${CLAUDE_SKILL_DIR}'` so the workflow resolves its own bundled
   scripts and references via `args.skillDir` rather than reconstructing the path
   via `git rev-parse`. This satisfies the workflow-args resolution rule (§17.8 of
   `coding-standards/references/workflow/01-WorkflowRouteDiscipline.md`).

The workflow fans each rule family out to its own agent (reading only its
`references/rules/<key>.md` file), then synthesizes. It returns
`{verdict, findings}`. Report the verdict and render `findings` as the
recommendation table (columns: Priority, Item, Location).

## Post-review: Local graph

After reporting the verdict, refresh the skill's local invocation graph. Do
**not** hand-roll BFS / Mermaid / `mmdc` — use the scripts:

```bash
/opt/homebrew/bin/bash "${CLAUDE_SKILL_DIR}/scripts/refresh-graph.sh" <name-or-path>
```

`generate-focus-graph.sh` writes `.claude/skills/<SKILL>/graph.{mmd,md,png}` and
re-checks staleness (exits non-zero if still not CURRENT).

## Arguments

Pass a skill name or path: e.g. `code-review` or
`.claude/skills/code-review/SKILL.md`. If omitted, ask which skill to review.

## Review criteria

Family catalog, signal-key map, and threshold-edit notes live in
`${CLAUDE_SKILL_DIR}/references/criteria.md`. Portability rule:
`${CLAUDE_SKILL_DIR}/references/rules/portability.md`. Classifier:
`${CLAUDE_SKILL_DIR}/scripts/check-portability.sh`.

The four **quality dimensions** remain in
`skill-creator/references/quality-dimensions.md` as design trade-offs — not
restated as gates here.

`${CLAUDE_SKILL_DIR}/scripts/decision-signals.sh` is the advisory
transform-direction detector this skill owns. `/workflow-promote` and
`/script-extract` consume it; it never blocks.

## Related Skills

- `/skill-review-sweep` — one-skill-per-turn review over `--all` or a name list

## Additional Resources

- `${CLAUDE_SKILL_DIR}/references/rules/structure.md`
- `${CLAUDE_SKILL_DIR}/references/rules/sdo.md`
- `${CLAUDE_SKILL_DIR}/references/rules/body-style.md`
- `${CLAUDE_SKILL_DIR}/references/rules/body-content.md`
- `${CLAUDE_SKILL_DIR}/references/rules/interface.md`
- `${CLAUDE_SKILL_DIR}/references/rules/resources.md`
- `${CLAUDE_SKILL_DIR}/references/rules/graphy-ness.md`
- `${CLAUDE_SKILL_DIR}/references/rules/scriptability.md`
- `${CLAUDE_SKILL_DIR}/references/rules/decomposition.md`
- `${CLAUDE_SKILL_DIR}/references/rules/verification-trigger.md`
- `${CLAUDE_SKILL_DIR}/references/rules/portability.md`
- `${CLAUDE_SKILL_DIR}/references/rules/test-coverage.md`
- `${CLAUDE_SKILL_DIR}/references/rules/plan-projection-sync.md`
- `${CLAUDE_SKILL_DIR}/references/criteria.md` — family index and signals map
- `${CLAUDE_SKILL_DIR}/scripts/skill-signals.sh` — deterministic signal gate
- `${CLAUDE_SKILL_DIR}/scripts/vale-signals.sh` — Vale probe
- `${CLAUDE_SKILL_DIR}/scripts/lib/skill-signals-lib.sh` — signal helpers
- `${CLAUDE_SKILL_DIR}/scripts/lib/skill-signals-more-lib.sh` — more signal helpers
- `${CLAUDE_SKILL_DIR}/scripts/check-portability.sh` — scope classifier
- `${CLAUDE_SKILL_DIR}/scripts/lib/check-portability-lib.sh` — `--list-portable` helpers
- `${CLAUDE_SKILL_DIR}/scripts/refresh-graph.sh` — local invocation graph
- `${CLAUDE_SKILL_DIR}/scripts/check-rule-families-sync.sh` — JS/Rhai/rules lockstep
- `${CLAUDE_SKILL_DIR}/scripts/decision-signals.sh` — advisory promote/extract/keep

---

`assets/graph.mmd` · `assets/graph.png` — invocation graph; generated by `refresh-graph.sh`.

## Post-completion audit (optional)

After this skill completes, run:

```bash
AUDIT="${CLAUDE_CONFIG_DIR:-$HOME/.claude}/scripts/session-subagent-audit.sh"
if [[ -f "$AUDIT" ]]; then
  /opt/homebrew/bin/bash "$AUDIT" --since-minutes 90 --sidechains
fi
```

to audit spawned subagent contexts and surface scriptability candidates.
The `session-subagent-audit.sh` call degrades gracefully if the shared script is absent.
