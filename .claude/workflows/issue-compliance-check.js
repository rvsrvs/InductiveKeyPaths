export const meta = {
  name: 'issue-compliance-check',
  description: 'Check one open bug for actionability compliance (Owner: body line, Resolution: body line, horizon:* label). Writes needs-actionability if non-compliant, compliance-ok if compliant. Returns { bugId, action, reason }.',
  whenToUse: 'Called per-bug by the issue-triage skill compliance sweep. Pass args.bugId (full or 7-char prefix).',
  phases: [
    { title: 'Check', detail: 'read bug body + labels, evaluate three compliance fields, write appropriate label under store lock' },
  ],
}

const bugId = args && args.bugId
if (!bugId) return { error: 'args.bugId is required' }

const BUG_DATA_SCHEMA = {
  type: 'object',
  properties: {
    body: { type: 'string' },
    labels: { type: 'string' },
  },
  required: ['body', 'labels'],
}

const REPO_SCHEMA = {
  type: 'object',
  properties: { path: { type: 'string' } },
  required: ['path'],
}

phase('Check')

// Read body and labels in one agent call.
const bugData = await agent(
  `Run these two commands and return their combined output:
1. git bug bug show --field body "${bugId}" 2>/dev/null || echo ""
2. git bug bug show --field labels "${bugId}" 2>/dev/null || echo ""

Return: { "body": "<full body text or empty string>", "labels": "<space-separated label string or empty string>" }`,
  { label: `read:${bugId.slice(0, 7)}`, phase: 'Check', schema: BUG_DATA_SCHEMA }
)

if (!bugData) return { bugId, action: 'error', reason: 'could not read bug data' }

const labelsStr = bugData.labels || ''
const bodyStr = bugData.body || ''
const labelSet = labelsStr.split(/[\s,]+/).filter(Boolean)

// Skip if already handled by a previous compliance sweep.
if (labelSet.some(l => l === 'needs-actionability')) {
  return { bugId, action: 'already-flagged', reason: 'already carries needs-actionability' }
}
if (labelSet.some(l => l === 'compliance-ok')) {
  return { bugId, action: 'already-ok', reason: 'already carries compliance-ok' }
}

// Evaluate the three compliance fields.
const hasOwner = /^Owner:/m.test(bodyStr)
const hasResolution = /^Resolution:/m.test(bodyStr)
const hasHorizon = labelSet.some(l => l.startsWith('horizon:') && l.length > 'horizon:'.length)
const compliant = hasOwner && hasResolution && hasHorizon

const repoResult = await agent(
  'Run: git rev-parse --show-toplevel\nReturn the path as a plain string.',
  { label: 'repo-root', phase: 'Check', schema: REPO_SCHEMA }
)
const root = repoResult ? repoResult.path.trim() : ''
if (!root) return { bugId, action: 'error', reason: 'could not determine repo root' }

if (compliant) {
  const labelResult = await agent(
    `Run this command and report the outcome:
/opt/homebrew/bin/bash -c 'source "${root}/.claude/scripts/lib/gitbug-store-lock.sh" && with_gitbug_lock git bug bug label new "${bugId}" compliance-ok'

If it exits with code 0, report: "ok". If it fails, report the error message. Do not retry.`,
    { label: `label-ok:${bugId.slice(0, 7)}`, phase: 'Check' }
  )
  const ok = labelResult && String(labelResult).trim().toLowerCase().startsWith('ok')
  return { bugId, action: 'compliant', reason: `Owner:${hasOwner} Resolution:${hasResolution} horizon:${hasHorizon}`, labelWritten: ok }
}

const missing = [!hasOwner && 'Owner', !hasResolution && 'Resolution', !hasHorizon && 'horizon'].filter(Boolean).join(', ')
const labelResult = await agent(
  `Run this command and report the outcome:
/opt/homebrew/bin/bash -c 'source "${root}/.claude/scripts/lib/gitbug-store-lock.sh" && with_gitbug_lock git bug bug label new "${bugId}" needs-actionability'

If it exits with code 0, report: "ok". If it fails, report the error message. Do not retry.`,
  { label: `flag:${bugId.slice(0, 7)}`, phase: 'Check' }
)
const ok = labelResult && String(labelResult).trim().toLowerCase().startsWith('ok')
return { bugId, action: 'flagged', reason: `missing: ${missing}`, labelWritten: ok }
