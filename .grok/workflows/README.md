# Dual-runtime workflow contract

**Plan:** `2026-07-31-claude-workflow-uplift-to-grok-workflows`  
**Claude source of truth:** `.claude/workflows/<name>.js`  
**Grok mirrors:** `.grok/workflows/<name>.rhai` (same `meta.name`)

## Harness dialects

| Dialect | Path | Host |
|---|---|---|
| JavaScript | `.claude/workflows/*.js` | Claude Code `Workflow` tool |
| Rhai | `.grok/workflows/*.rhai` | Grok Build `workflow` tool |

Mechanism scripting remains brew bash 5 elsewhere. No `.rhai` outside `.grok/workflows/`.

## Dual-dispatch (skill paragraph template)

Copy into each skill that launches a named workflow:

1. Detect host (or set `AGENT_HARNESS=claude|grok`):

   `HARNESS=$(/opt/homebrew/bin/bash "$(git rev-parse --show-toplevel)/.claude/scripts/detect-agent-harness.sh" --print)`

2. **Claude** (`HARNESS=claude`): require `.claude/workflows/<name>.js`; invoke Claude `Workflow` tool with `name` + args.

3. **Grok** (`HARNESS=grok`): require `.grok/workflows/<name>.rhai`; invoke Grok `workflow` tool with `name` + args (optional `validate_only` smoke).

4. **Missing file for host:** fail-closed with the expected path; do not emulate with ad-hoc subagents when a port exists.

Detect helper: `.claude/scripts/detect-agent-harness.sh` — without `--print` prints `HARNESS=<token>`; with `--print` prints only the bare token.

## Named workflows and args

| name | Claude file | Grok file | Primary args |
|---|---|---|---|
| `plan-review` | `plan-review.js` | `plan-review.rhai` | `plan`, `planFile` |
| `plan-implement` | `plan-implement.js` | `plan-implement.rhai` | `plan`, `endPhase`, `pauseBeforePR`, `pauseBeforeMerge` (inert), resume via host journal if any |
| `skill-review` | `skill-review.js` | `skill-review.rhai` | `target` (skill name or SKILL.md path) |
| `session-audit` | `session-audit.js` | `session-audit.rhai` | `since` (optional date/ref), `transcript` (optional JSONL path) |
| `session-refine` | `session-refine.js` | `session-refine.rhai` | `sessionBrief` (optional free text) |
| `wiki-audit` | `wiki-audit.js` | `wiki-audit.rhai` | `vault` (default `"."`) |
| `workflow-create` | `workflow-create.js` | `workflow-create.rhai` | `intent` (required), `wrap` (optional bool) |
| `issue-fix-sweep` | `issue-fix-sweep.js` | `issue-fix-sweep.rhai` | (none — called by /issue-fix-sweep skill; returns `bugs[]` sorted P0→P3 + `totalCount`) |

## Skill-facing status shapes

### plan-review

`status`: `COMPLETE` | `DISCOVER_ERROR`  
On complete: `verdict`, `findings[]` (`priority`, `item`, `location`), `designConcerns[]` (`item`, `rationale`), `plan`, `planFile`

### plan-implement

`status`: `COMPLETE` | `DISCOVER_ERROR` | `AGENT_ERROR` | `STOPPED`  
Also: `phase`, `findings`, `handoff`, `isFinalPhase`, `completedPhases` as applicable

### skill-review

`verdict`: `Ready` | `Needs fixes` | `Needs redesign`  
`findings[]` same priority/item/location shape

### session-audit

`status`: `COMPLETE` | `AGENT_ERROR`  
On complete: `contextGrowth`, `permissionGaps`, `subagentAudit`, `inventory`, `languageCompliance`, `couldBeScripted`, `findings` (full FINDINGS_SCHEMA object)

### session-refine

`status`: `PROPOSALS_READY` | `AGENT_ERROR`  
On `PROPOSALS_READY`: `persistentRecord` (string), `proposals[]` (`op`, `target`, `content`, `citation`, `confidence`)

### wiki-audit

Report-only aggregate: per-page verdicts + structural synthesis. **Never** writes or deletes vault pages.

### workflow-create

`status`: `COMPLETE` | `NOT_WORKFLOW_SHAPED` | `REVIEW_FAILED` | `AGENT_ERROR`  
On `COMPLETE`: `scriptPath`, optional `skillPath` (when `wrap` was true)  
On `NOT_WORKFLOW_SHAPED`: `reason`  
On `REVIEW_FAILED`: `findings[]`

## Parity checklist (every port phase)

- [ ] `meta.name` matches Claude
- [ ] Phase titles align with Claude `meta.phases` where possible
- [ ] Args listed above accepted (defaults documented)
- [ ] Status / verdict fields skills consume are returned via `complete(…)`
- [ ] Host N/A gaps documented in this README or the Rhai file header comment

## Host N/A map (Grok Rhai)

| Claude JS feature | Grok Rhai |
|---|---|
| `pipeline()` | N/A — inline sequential agents |
| Nested Workflow launches | N/A — workflows cannot launch workflows |
| Claude interrupt / AskUserQuestion | `await_user` / `pause` |
| `validate_only` | Prefer when available; else manual dry-run residual |
| Journal resume | Host journal if present; map or N/A in port |

## Smoke

```text
workflow tool: { name: 'plan-review', args: { plan: '…', planFile: '…/plans/….md' }, validate_only: true }
```

If `validate_only` is unavailable, document residual in the phase commit and run one live dry path when safe.
