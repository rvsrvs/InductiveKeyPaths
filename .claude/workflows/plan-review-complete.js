export const meta = {
  name: 'plan-review-complete',
  description: 'Post-review completion: file design-concern bugs in parallel then (optionally) apply findings, sync to git-bug, import/reimport, and commit',
  whenToUse: 'Invoked by /plan-lifecycle:plan-review after the user answers the consent gate (or automatically when --approve is set). Runs regardless of Yes/No: always files design bugs; applies findings only when apply:true.',
  phases: [
    { title: 'File', detail: 'file a design bug per designConcern (parallel fan-out)' },
    { title: 'Apply', detail: 'apply findings to the plan file, import/reimport into git-bug, update INDEX.md if new, and commit' },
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

if (!applyFindings) {
  log('Apply not requested (user declined) — design bugs filed; returning COMPLETE')
  return { status: 'COMPLETE', applied: [], skipped: [], committed: false }
}

// findings may be empty when the caller already applied the fixes manually
// (e.g. the /plan-lifecycle:plan-review skill made all edits before invoking this workflow).
// In that case skip the edit step but still run git-bug sync + commit.
const editStep = findings.length > 0
  ? `Apply the following findings to the plan file "${planFile}":\n\n` +
    `Findings:\n` +
    findings.map((f, i) => `${i + 1}. [${f.priority}] ${f.item}\n   Location: ${f.location}`).join('\n\n') +
    `\n\nSkip any finding that requires judgment the plan text alone cannot resolve — ` +
    `list it in "skipped" rather than guessing.\n\n`
  : `Findings were already applied by the caller before this workflow ran — skip the edit step (applied=[], skipped=[]).\n\n`

const commitTitle = findings.length > 0
  ? `Plan ${plan} — register reviewed plan (plan-review passed)`
  : `plan-review: sync and commit ${plan} (findings applied by caller)`

log(findings.length > 0
  ? `Applying ${findings.length} finding(s) to ${planFile}, then syncing and committing`
  : `Findings already applied — syncing to git-bug and committing ${planFile}`)

const applyResult = await agent(
  editStep +
  `After the edit step (or skipping it), sync to git-bug and commit:\n\n` +
  `1. Detect whether the plan is already registered in git-bug:\n` +
  `   REPO=$(git rev-parse --show-toplevel)\n` +
  `   eval "$(/opt/homebrew/bin/bash "$REPO/.claude/scripts/plan-resolve.sh" "${plan}")"\n` +
  `   # Sets SOURCE (gitbug|file), PLAN_BUG_ID, PLAN_FILE\n\n` +
  `2a. If SOURCE=gitbug (plan already in git-bug): reimport to sync comments:\n` +
  `   /opt/homebrew/bin/bash "$REPO/.claude/scripts/plan-reimport.sh" --file "${planFile}"\n\n` +
  `2b. If SOURCE=file (plan not yet in git-bug): initial import + additive INDEX row:\n` +
  `   /opt/homebrew/bin/bash "$REPO/.claude/scripts/plan-import.sh" import --file "${planFile}"\n` +
  `   # Then append one row if not already present:\n` +
  `   if ! grep -qF "${plan}" "$REPO/plans/INDEX.md"; then\n` +
  `     TITLE=$(grep -m1 '^# ' "${planFile}" | sed 's/^# //')\n` +
  `     printf '| [${plan}](${plan}.md) | %s | — (pending) | in-progress | — |\\n' "$TITLE" >> "$REPO/plans/INDEX.md"\n` +
  `     git diff --stat "$REPO/plans/INDEX.md"  # must show exactly 1 insertion\n` +
  `   fi\n\n` +
  `3. Commit via /vcs:git-commit:\n` +
  `   Files: ${planFile} (plus plans/INDEX.md if a new row was added)\n` +
  `   Title: "${commitTitle}"\n` +
  `   Body: list the findings applied (or note they were pre-applied) and whether the plan was newly imported or reimported\n\n` +
  `Return the structured result.`,
  { label: 'apply-sync-commit', phase: 'Apply', schema: APPLY_SCHEMA }
)

return {
  status: applyResult ? 'COMPLETE' : 'APPLY_ERROR',
  applied: applyResult ? applyResult.applied : [],
  skipped: applyResult ? applyResult.skipped : [],
  committed: applyResult ? applyResult.committed : false,
}
