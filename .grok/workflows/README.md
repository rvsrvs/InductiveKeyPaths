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
| `plan-review-complete` | `plan-review-complete.js` | `plan-review-complete.rhai` | `plan`, `planFile`, `findings[]`, `designConcerns[]`, `apply` (bool) |
| `plan-implement` | `plan-implement.js` | `plan-implement.rhai` | `plan`, `endPhase`, `pauseBeforePR`, `pauseBeforeMerge` (inert), resume via host journal if any |
| `skill-review` | `skill-review.js` | `skill-review.rhai` | `target` (skill name or SKILL.md path), `skillDir` (absolute path to skill-review skill dir; passed by invoking skill via `${CLAUDE_SKILL_DIR}`) |
| `session-audit` | `session-audit.js` | `session-audit.rhai` | `since` (optional date/ref), `transcript` (optional JSONL path), `sessionId` (optional string), `mostRecent` (optional bool) |
| `session-refine` | `session-refine.js` | `session-refine.rhai` | `sessionBrief` (optional free text) |
| `wiki-audit` | `wiki-audit.js` | `wiki-audit.rhai` | `vault` (default `"."`) |
| `workflow-create` | `workflow-create.js` | `workflow-create.rhai` | `intent` (required), `wrap` (optional bool) |
| `issue-triage` | `issue-triage.js` | `issue-triage.rhai` | `date` (optional YYYY-MM-DD); `bugIds` (optional string[] — enables Mode 2 targeted re-triage); `all` (bool) |
| `issue-fix` | `issue-fix.js` | `issue-fix.rhai` | `bugId` (required) |
| `issue-fix-sweep` | `issue-fix-sweep.js` | `issue-fix-sweep.rhai` | (none — called by /issue-fix-sweep skill; returns `bugs[]` sorted P0→P3 + `totalCount`) |
| `stop-review-sweep` | `stop-review-sweep.js` | `stop-review-sweep.rhai` | `bugIds` (optional string[] — targets specific bugs; omit to sweep all open completeness STOP bugs) |
| `issue-compliance-check` | `issue-compliance-check.js` | `issue-compliance-check.rhai` | `bugId` (required) |

## Skill-facing status shapes

### plan-review

`status`: `COMPLETE` | `DISCOVER_ERROR`  
On complete: `verdict`, `findings[]` (`priority`, `item`, `location`), `designConcerns[]` (`item`, `rationale`, `owner`, `resolutionPath`, `deferHorizon`), `plan`, `planFile`

### plan-review-complete

`status`: `COMPLETE` | `DISCOVER_ERROR` | `APPLY_ERROR`  
On complete: `applied[]`, `skipped[]`, `committed` (bool). Claude host: foreground-dispatch
only (see `.claude/skills/plan-review/references/post-review-dispatch.md`) — never via the
background `Workflow` tool, since a denied tool-approval prompt inside a background run stalls
silently with no recovery. Rhai: File concerns via `parallel()` over `args.designConcerns`;
Apply is one agent (`plan-reimport` / `plan-import` + `git-commit`). Does not stage `plans/INDEX.md`.

### plan-implement

`status`: `COMPLETE` | `DISCOVER_ERROR` | `AGENT_ERROR` | `STOPPED`  
Also: `phase`, `findings`, `handoff`, `isFinalPhase`, `completedPhases` as applicable

### skill-review

`verdict`: `Ready` | `Needs fixes` | `Needs redesign`  
`findings[]` same priority/item/location shape

### session-audit

`status`: `COMPLETE` | `AGENT_ERROR`  
On complete: `contextGrowth`, `permissionGaps`, `subagentAudit`, `inventory`, `languageCompliance`, `couldBeScripted`, `interruptAudit`, `findings` (full FINDINGS_SCHEMA object)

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

### stop-review-sweep

Returns `{ status, swept, closed, labelled, errors, results }`.  
`results` — per-bug `{ action, bugId, detail }` array; `action` is `closed`, `labelled`, or `error`.  
Rhai: one execute agent runs enumerate → `phase-commit-gate.sh` → close/label under store lock.

### issue-triage

Two-mode workflow. Select mode via args:

**Mode 1** (default — no `bugIds`): `{ report, totalCount, newlyLabeled, totals }`  
`totals` — `{ P0, P1, P2, P3 }` counts after labeling.

**Mode 2** (`bugIds: string[]` present): `{ mode: 2, report, requestedIds, notFound, reclassified, writeCount, writeErrors }`  
`reclassified` — array of `{ id, title, oldPriority, newPriority, notes }` (old priority is `null` if the bug had no priority label before re-triage).  
`notFound` — array of requested IDs not present in the open bug store.  
Rhai: one execute agent per mode (enumerate + classify + `plan-bug-set-priority.sh` / cache write).

### issue-compliance-check

Returns `{ bugId, action, reason, labelWritten }`.  
`action` — `compliant` · `flagged` · `already-ok` · `already-flagged` · `error`.

### issue-fix

Returns `{ bugId, action, success, summary }`.  
`action` — one of `fixed`, `closed-stale`, `closed-notapplicable`, `failed`, `error`.  
Rhai: sequential Read → Assess → Fix → Record. Close/comment via `issue-review.sh`.  
Build/test use `swift build` / targeted tests (no Xcode MCP). Commit via `git-commit` skill.

### issue-fix-sweep

Returns `{ bugs: [{id, priority}], totalCount, untaggedCount }`.  
The skill drives the per-bug `issue-fix` loop. Rhai: one read-only enumerate agent.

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
| `meta.whenToUse` | `meta.when_to_use` — Grok host schema rejects camelCase (`unknown field whenToUse`) |

## Tests

Source-contract suite (every shipped `.rhai`): `.grok/workflows/tests/run-tests.sh`.  
Asserts inventory, no stub, JS/Rhai parity, and per-workflow route strings. Not live agents (`f38d50b`).

## Smoke

```text
workflow tool: { name: 'plan-review', args: { plan: '…', planFile: '…/plans/….md' }, validate_only: true }
```

If `validate_only` is unavailable, document residual in the phase commit and run one live dry path when safe.
