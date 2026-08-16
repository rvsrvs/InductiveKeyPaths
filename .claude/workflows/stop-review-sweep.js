// GENERATED FROM stop-review-sweep.workflow.yaml — DO NOT EDIT
// emitter: claude.sh 0.3.0   pack: meta   spec sha: 3196508
export const meta = {
  name: 'stop-review-sweep',
  description: 'Enumerate false-positive STOP bugs (completeness class), run phase-commit-gate.sh against each, close confirmed false-positives, and label ambiguous cases needs-review. When NOT to use: for non-completeness STOP bugs (scope, test-validity, test-failure) — those require manual review and this workflow will not close them.',
  whenToUse: 'When open kind:bug entries whose titles contain "STOP" and "(completeness)" have accumulated and need triage. Pass args.bugIds (a space-separated id list) to target specific bugs, or omit to sweep all matching open bugs.',
  phases: [
    { title: 'Enumerate', detail: 'resolve the target bug set and read each one\'s stop-cause plan label and phase id' },
    { title: 'Gate', detail: 'run phase-commit-gate.sh per bug' },
    { title: 'Close', detail: 'close PASS bugs with the confirming SHA; label FAIL bugs needs-review' },
  ],
}

const bugIds = (args && args.bugIds) ?? ''

const ENUMERATE_SCHEMA = {
  properties: {
    bugCount: { type: 'integer' },
    bugs: {
      items: {
        properties: {
          id: { type: 'string' },
          phaseId: { type: 'string' },
          planLabel: { type: 'string' },
          title: { type: 'string' },
        },
        required: ['id', 'title', 'planLabel', 'phaseId'],
        type: 'object',
      },
      type: 'array',
    },
    skipped: { items: { type: 'string' }, type: 'array' },
  },
  required: ['bugs', 'bugCount', 'skipped'],
  type: 'object',
}

const GATE_BUG_SCHEMA = {
  properties: {
    bugId: { type: 'string' },
    commit: { type: 'string' },
    output: { type: 'string' },
    passed: { type: 'boolean' },
  },
  required: ['bugId', 'passed', 'commit', 'output'],
  type: 'object',
}

phase('Enumerate')

const enumerate = await agent(
  `Run exactly this command:

/opt/homebrew/bin/bash -c 'harness exec stop-review-enumerate.sh ${bugIds}'

It prints one JSON object on stdout. Return that object unchanged. Do not decide anything yourself, do not re-read any source, and do not repair or reinterpret any field.`,
  { label: 'enumerate', phase: 'Enumerate', schema: ENUMERATE_SCHEMA }
)
if (!enumerate) return { status: 'ENUMERATE_ERROR', swept: '0' }
if (enumerate.bugCount === 0) return { skipped: enumerate.skipped, status: 'COMPLETE', swept: '0' }

log(`Enumerate: ${enumerate.bugCount} completeness STOP bug(s) to gate; ${enumerate.skipped} skipped for want of a stop-cause line.`)

phase('Gate')

const gate_results = (await pipeline(
  enumerate.bugs,
  (bug) => agent(
    `Run exactly this command:

/opt/homebrew/bin/bash -c 'harness exec stop-review-gate.sh --bug "${bug.id}" --plan "${bug.planLabel}" --phase "${bug.phaseId}"'

It prints one JSON object on stdout. Return that object unchanged. Do not decide anything yourself, do not re-read any source, and do not repair or reinterpret any field.`,
    { label: `gate:${bug.id}`, phase: 'Gate', schema: GATE_BUG_SCHEMA }
  )
)).filter(Boolean)
const gate = { results: gate_results, count: gate_results.length }
if (gate.count === 0) return { status: 'GATE_ERROR', swept: enumerate.bugCount }

phase('Close')

const record_results = (await pipeline(
  gate.results,
  (verdict) => agent(
    `Run exactly this command:

/opt/homebrew/bin/bash -c 'harness exec stop-review-record.sh --bug "${verdict.bugId}" --passed ${verdict.passed} --commit "${verdict.commit}"'

It prints one JSON object on stdout. Return that object unchanged. Do not decide anything yourself, do not re-read any source, and do not repair or reinterpret any field.`,
    { label: `record:${verdict.bugId}`, phase: 'Close' }
  )
)).filter(Boolean)
const record = { results: record_results, count: record_results.length }

return {
  recorded: record.count,
  results: record.results,
  skipped: enumerate.skipped,
  status: 'COMPLETE',
  swept: enumerate.bugCount,
}
