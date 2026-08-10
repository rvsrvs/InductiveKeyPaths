export const meta = {
  name: 'plan-review-complete',
  description: 'Post-review completion: file design-concern bugs in parallel then (optionally) apply Should-fix findings, sync to git-bug, and commit',
  whenToUse: 'Invoked by /plan-review after the user answers the consent gate. Runs regardless of Yes/No: always files design bugs; applies findings only when apply:true.',
  phases: [
    { title: 'File', detail: 'file a design bug per designConcern (parallel fan-out)' },
    { title: 'Apply', detail: 'apply Should-fix findings to the plan file, run plan-reimport.sh, and commit' },
  ],
}

// Schema for the apply+sync+commit agent. Structured output lets the caller
// know exactly which findings were applied vs skipped (judgment calls).
const APPLY_SCHEMA = {
  type: 'object',
  properties: {
    applied: {
      type: 'array',
      items: { type: 'string' },
      description: 'Descriptions of findings successfully applied to the plan file',
    },
    skipped: {
      type: 'array',
      items: { type: 'string' },
      description: 'Findings skipped because they require judgment or were already satisfied',
    },
    committed: { type: 'boolean' },
  },
  required: ['applied', 'skipped', 'committed'],
}

const planFile = args && args.planFile
const plan = (args && args.plan) || ''
const findings = (args && args.findings) || []
const designConcerns = (args && args.designConcerns) || []
const applyFindings = !!(args && args.apply)

if (!planFile) {
  log('plan-review-complete: planFile argument is absent — nothing to do')
  return { status: 'DISCOVER_ERROR', reason: 'planFile is required' }
}

// ---------------------------------------------------------------------------
// Phase 1: File design bugs — one agent per concern, all in parallel.
// Design concerns are structural observations for future planning; filing them
// now ensures they are tracked even when the user declines to apply findings.
// ---------------------------------------------------------------------------
phase('File')

if (designConcerns.length > 0) {
  log(`Filing ${designConcerns.length} design concern(s) as git-bug issues`)
  await parallel(
    designConcerns.map(dc => () =>
      agent(
        `File a design concern bug for this finding from the plan-review of "${plan}".\n\n` +
        `Item: ${dc.item}\n` +
        `Rationale: ${dc.rationale}\n\n` +
        `Use \`git bug bug new --non-interactive\` to create a kind:bug bug. Title:\n` +
        `  "design concern (${plan}): ${dc.item.slice(0, 60)}"\n\n` +
        `Body: Design concern surfaced during plan-review of ${plan}.\n\n` +
        `Rationale: ${dc.rationale}\n\n` +
        `Then stamp it kind:bug:\n` +
        `  git bug bug label new <id> kind:bug\n\n` +
        `Return the bug ID.`,
        { label: `file: ${dc.item.slice(0, 40)}`, phase: 'File' }
      )
    )
  )
} else {
  log('No design concerns to file')
}

// ---------------------------------------------------------------------------
// Phase 2: Apply findings + sync + commit.
// Runs only when apply:true (user said Yes to the consent gate).
// The apply agent edits the plan file, runs plan-reimport.sh to sync to git-bug,
// and commits. It returns structured output so skipped findings are visible.
// ---------------------------------------------------------------------------
phase('Apply')

if (!applyFindings || findings.length === 0) {
  log(applyFindings
    ? 'No Should-fix findings to apply — returning COMPLETE'
    : 'Apply not requested (user declined) — design bugs filed; returning COMPLETE')
  return { status: 'COMPLETE', applied: [], skipped: [], committed: false }
}

log(`Applying ${findings.length} Should-fix finding(s) to ${planFile}`)
const applyResult = await agent(
  `Apply the following Should-fix findings to the plan file "${planFile}".\n\n` +
  `Findings:\n` +
  findings.map((f, i) => `${i + 1}. ${f.item}\n   Location: ${f.location}`).join('\n\n') +
  `\n\nAfter applying ALL findings that can be resolved automatically:\n` +
  `1. Sync to git-bug:\n` +
  `   REPO=$(git rev-parse --show-toplevel)\n` +
  `   bash "$REPO/.claude/scripts/plan-reimport.sh" --file "${planFile}"\n` +
  `2. If the plan file changed, commit via /git-commit:\n` +
  `   Title: "Plan ${plan} — apply plan-review Should-fix findings"\n\n` +
  `Return the structured result listing which findings you applied and which ` +
  `you skipped (because they require judgment or are already satisfied), ` +
  `and whether a commit was made.`,
  { label: 'apply-sync-commit', phase: 'Apply', schema: APPLY_SCHEMA }
)

return {
  status: applyResult ? 'COMPLETE' : 'APPLY_ERROR',
  applied: applyResult ? applyResult.applied : [],
  skipped: applyResult ? applyResult.skipped : [],
  committed: applyResult ? applyResult.committed : false,
}
