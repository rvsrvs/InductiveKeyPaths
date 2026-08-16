// GENERATED FROM issue-compliance-check.workflow.yaml — DO NOT EDIT
// emitter: claude.sh 0.1.0   pack: plan-lifecycle   spec sha: 49d4657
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

const EVALUATE_SCHEMA = {
  properties: {
    bugId: { type: 'string' },
    hasHorizon: { type: 'boolean' },
    hasOwner: { type: 'boolean' },
    hasResolution: { type: 'boolean' },
    missing: { type: 'string' },
    reason: { type: 'string' },
    state: { type: 'string' },
  },
  required: ['bugId', 'state', 'hasOwner', 'hasResolution', 'hasHorizon', 'missing', 'reason'],
  type: 'object',
}

const WRITE_LABEL_SCHEMA = { properties: { ok: { type: 'boolean' } }, required: ['ok'], type: 'object' }

phase('Check')

const evaluate = await agent(
  `Run exactly this command:

/opt/homebrew/bin/bash -c 'cd "$(git rev-parse --show-toplevel)/.claude" && scripts/issue-compliance-eval.sh "${bugId}"'

It prints one JSON object on stdout. Return that object unchanged. Do not decide anything yourself, do not re-read any source, and do not repair or reinterpret any field.`,
  { label: 'evaluate', phase: 'Check', schema: EVALUATE_SCHEMA }
)
if (!evaluate) return { action: 'error', bugId: bugId, reason: 'could not read bug data' }
if (evaluate.state === 'error') return { action: 'error', bugId: bugId, reason: evaluate.reason }
if (evaluate.state === 'already-flagged') return { action: 'already-flagged', bugId: bugId, reason: evaluate.reason }
if (evaluate.state === 'already-ok') return { action: 'already-ok', bugId: bugId, reason: evaluate.reason }

const write_label = await agent(
  `Run this command and report the outcome:
/opt/homebrew/bin/bash -c 'source "$(git rev-parse --show-toplevel)/.claude/scripts/lib/gitbug-store-lock.sh" && with_gitbug_lock git bug bug label new "${bugId}" ${evaluate.state === 'compliant' ? 'compliance-ok' : 'needs-actionability'}'

If it exits with code 0, return ok=true. If it fails, return ok=false. Do not retry.`,
  {
    label: `${evaluate.state === 'compliant' ? 'compliance-ok' : 'needs-actionability'}:${bugId}`,
    phase: 'Check',
    schema: WRITE_LABEL_SCHEMA,
  }
)

return {
  action: evaluate.state === 'compliant' ? 'compliant' : 'flagged',
  bugId: bugId,
  labelWritten: write_label.ok,
  reason: evaluate.reason,
}
