// GENERATED FROM plan-review-complete.workflow.yaml — DO NOT EDIT
// emitter: claude.sh 0.3.0   pack: plan-lifecycle   spec sha: e45ccea
export const meta = {
  name: 'plan-review-complete',
  description: 'Post-review completion: file design-concern bugs in parallel then (optionally) apply findings, sync to git-bug, import/reimport, and commit',
  whenToUse: 'Invoked by /plan-lifecycle:plan-review after the user answers the consent gate (or automatically when --approve is set). Runs regardless of Yes/No: always files design bugs; applies findings only when apply:true.',
  phases: [
    { title: 'File', detail: 'file a design bug per designConcern (parallel fan-out)' },
    { title: 'Apply', detail: 'apply findings to the plan file, import/reimport into git-bug, update INDEX.md if new, and commit' },
  ],
}

const planFile = args && args.planFile
if (!planFile) return { error: 'args.planFile is required' }

const plan = (args && args.plan) ?? ''

const findings = (args && args.findings) ?? []

const designConcerns = (args && args.designConcerns) ?? []

const apply = (args && args.apply) ?? false

const FILE_CONCERN_SCHEMA = {
  properties: { bugId: { type: 'string' }, filed: { type: 'boolean' }, title: { type: 'string' } },
  required: ['bugId', 'title', 'filed'],
  type: 'object',
}

const APPLY_FINDINGS_SCHEMA = {
  properties: {
    applied: { items: { type: 'string' }, type: 'array' },
    committed: { type: 'boolean' },
    skipped: { items: { type: 'string' }, type: 'array' },
  },
  required: ['applied', 'skipped', 'committed'],
  type: 'object',
}

phase('File')

const filed_results = (await parallel(
  designConcerns.map((concern) => () => agent(
    `Run exactly this command:

/opt/homebrew/bin/bash -c 'harness exec plan-review-file-design-bug.sh --plan "${plan}" --item "${concern.item}" --rationale "${concern.rationale}"'

It prints one JSON object on stdout. Return that object unchanged. Do not decide anything yourself, do not re-read any source, and do not repair or reinterpret any field.`,
    { label: `file:${concern.item}`, phase: 'File', schema: FILE_CONCERN_SCHEMA }
  ))
)).filter(Boolean)
const filed = { results: filed_results, count: filed_results.length }

log(`Filed ${filed.count} design concern(s) as kind:bug entries.`)

phase('Apply')

log(`Apply requested: ${apply}.`)
if (!apply) return { applied: '[]', committed: 'false', designBugs: filed.results, skipped: '[]', status: 'COMPLETE' }

const apply_findings = await agent(
  `You are completing a plan review for plan "${plan}", whose file is
"${planFile}".

Findings to apply (JSON — an EMPTY array means the caller already applied every finding
before invoking this workflow, in which case skip the edit step entirely and return
applied=[] and skipped=[]):
${findings}

Step 1 — the edit step. Apply each finding to the plan file. Skip any finding that
requires judgement the plan text alone cannot resolve, and list it in "skipped" rather
than guessing at it.

Step 2 — sync to git-bug. Detect whether the plan is already registered:

    eval "$(harness exec plan-resolve.sh "${plan}")"
    # sets SOURCE (gitbug|file), PLAN_BUG_ID, PLAN_FILE

If SOURCE=gitbug, the plan is already in the store — reimport to sync its comments:

    harness exec plan-reimport.sh --file "${planFile}"

If SOURCE=file, this is the initial import, and the index gains one additive row:

    harness exec plan-import.sh import --file "${planFile}"
    REPO="$(git rev-parse --show-toplevel)"
    if ! grep -qF "${plan}" "$REPO/plans/INDEX.md"; then
      TITLE=$(grep -m1 '^# ' "${planFile}" | sed 's/^# //')
      printf '| [${plan}](${plan}.md) | %s | — (pending) | in-progress | — |\\n' "$TITLE" >> "$REPO/plans/INDEX.md"
      git diff --stat "$REPO/plans/INDEX.md"   # must show exactly 1 insertion
    fi

Step 3 — commit via /vcs:git-commit. Files: the plan file, plus plans/INDEX.md when a row
was added. Title the commit "Plan ${plan} — register reviewed plan (plan-review
passed)" when you applied findings in step 1, and "plan-review: sync and commit
${plan} (findings applied by caller)" when the findings array was empty. In the body,
list the findings you applied (or note that they were pre-applied) and say whether the
plan was newly imported or reimported.

Return the structured result.`,
  { label: 'apply-sync-commit', phase: 'Apply', schema: APPLY_FINDINGS_SCHEMA }
)
if (!apply_findings) {
  return {
    applied: '[]',
    committed: 'false',
    designBugs: filed.results,
    skipped: '[]',
    status: 'APPLY_ERROR',
  }
}

return {
  applied: apply_findings.applied,
  committed: apply_findings.committed,
  designBugs: filed.results,
  skipped: apply_findings.skipped,
  status: 'COMPLETE',
}
