// Emitted-by-hand from issue-compliance-check.workflow.yaml (HarnessRefactoring step A1).
// Orchestration only: the compliance rules live in .claude/scripts/issue-compliance-eval.sh,
// which both this file and .grok/workflows/issue-compliance-check.rhai call. Do not re-add a
// field test here — a rule that lives in a dialect is a rule the other dialect decides differently.
export const meta = {
  name: 'issue-compliance-check',
  description: 'Check one open bug for actionability compliance (Owner: body line, Resolution: body line, horizon:* label). Writes needs-actionability if non-compliant, compliance-ok if compliant. Returns { bugId, action, reason }.',
  whenToUse: 'Called per-bug by the issue-triage skill compliance sweep. Pass args.bugId (full or 7-char prefix).',
  phases: [
    { title: 'Check', detail: 'evaluate compliance deterministically via issue-compliance-eval.sh, then write the appropriate label under store lock' },
  ],
}

const bugId = args && args.bugId
if (!bugId) return { error: 'args.bugId is required' }

// The script's §7.5 contract. state ∈ already-flagged | already-ok | compliant | non-compliant | error.
const EVAL_SCHEMA = {
  type: 'object',
  properties: {
    bugId: { type: 'string' },
    state: { type: 'string' },
    hasOwner: { type: 'boolean' },
    hasResolution: { type: 'boolean' },
    hasHorizon: { type: 'boolean' },
    missing: { type: 'string' },
    reason: { type: 'string' },
  },
  required: ['bugId', 'state', 'hasOwner', 'hasResolution', 'hasHorizon', 'missing', 'reason'],
}

phase('Check')

// Step 1 — the deterministic half. The agent is a shell, not a judge.
const evaluate = await agent(
  `Run exactly this command:
/opt/homebrew/bin/bash -c '"$(git rev-parse --show-toplevel)/.claude/scripts/issue-compliance-eval.sh" "${bugId}"'

It prints one JSON object on stdout. Return that object unchanged. Do not decide compliance
yourself, do not re-read the bug, and do not repair or reinterpret any field.`,
  { label: `evaluate:${bugId}`, phase: 'Check', schema: EVAL_SCHEMA }
)

if (!evaluate) return { bugId, action: 'error', reason: 'could not read bug data' }
if (evaluate.state === 'error') return { bugId, action: 'error', reason: evaluate.reason }
if (evaluate.state === 'already-flagged') return { bugId, action: 'already-flagged', reason: evaluate.reason }
if (evaluate.state === 'already-ok') return { bugId, action: 'already-ok', reason: evaluate.reason }

// Step 2 — the only part that needs an agent: one label write under the store lock.
const label = evaluate.state === 'compliant' ? 'compliance-ok' : 'needs-actionability'
const labelResult = await agent(
  `Run this command and report the outcome:
/opt/homebrew/bin/bash -c 'source "$(git rev-parse --show-toplevel)/.claude/scripts/lib/gitbug-store-lock.sh" && with_gitbug_lock git bug bug label new "${bugId}" ${label}'

If it exits with code 0, report: "ok". If it fails, report the error message. Do not retry.`,
  { label: `${label}:${bugId}`, phase: 'Check' }
)

const ok = labelResult ? String(labelResult).trim().toLowerCase().startsWith('ok') : false
return {
  bugId,
  action: evaluate.state === 'compliant' ? 'compliant' : 'flagged',
  reason: evaluate.reason,
  labelWritten: ok,
}
