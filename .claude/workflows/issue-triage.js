// GENERATED FROM issue-triage.workflow.yaml — DO NOT EDIT
// emitter: claude.sh 0.3.0   pack: plan-lifecycle   spec sha: da9703c
export const meta = {
  name: 'issue-triage',
  description: 'Two-mode bug triage workflow. Mode 1 (default): classify untagged bugs (args.all=true re-evaluates all open bugs), write priority labels, synthesize a report. Compliance sweep is handled separately by the issue-triage skill after this workflow completes. Mode 2 (args.bugIds): targeted re-triage — filter to requested IDs, classify, overwrite labels, return old→new report.',
  whenToUse: 'Mode 1: classify and label open kind:bug entries — e.g. before a bug-fix sweep, after a plan lands, or when the user asks what bugs are open. Pre-labeled bugs are skipped by default (near-instant second runs); pass args.all=true to re-evaluate all open bugs. Mode 2: pass args.bugIds (string[]) to re-triage specific bugs. Example: { bugIds: ["abc1234", "def5678"] }.',
  phases: [
    { title: 'Enumerate', detail: 'read the open kind:bug set, join it to the triage cache, and select what needs classifying' },
    { title: 'Classify', detail: 'group by component, then one classifying agent per group' },
    { title: 'Write Labels', detail: 'write each classified bug\'s priority label and cache entry' },
    { title: 'Report', detail: 'assemble the Markdown report and the totals' },
  ],
}

const bugIds = (args && args.bugIds) ?? []

const all = (args && args.all) ?? false

const date = (args && args.date) ?? ''

const ENUMERATE_SCHEMA = {
  properties: {
    alreadyLabeled: { type: 'integer' },
    bugs: {
      items: {
        properties: {
          id: { type: 'string' },
          labels: { type: 'string' },
          priority: { type: 'string' },
          shortId: { type: 'string' },
          status: { type: 'string' },
          title: { type: 'string' },
        },
        required: ['id', 'shortId', 'labels', 'priority', 'title'],
        type: 'object',
      },
      type: 'array',
    },
    mode: { type: 'integer' },
    notFound: { items: { type: 'string' }, type: 'array' },
    notFoundCount: { type: 'integer' },
    selectedCount: { type: 'integer' },
    totalCount: { type: 'integer' },
  },
  required: ['mode', 'bugs', 'totalCount', 'selectedCount', 'alreadyLabeled', 'notFound', 'notFoundCount'],
  type: 'object',
}

const GROUPER_SCHEMA = {
  properties: {
    groups: {
      items: {
        properties: { bugIds: { items: { type: 'string' }, type: 'array' }, component: { type: 'string' } },
        required: ['component', 'bugIds'],
        type: 'object',
      },
      type: 'array',
    },
  },
  required: ['groups'],
  type: 'object',
}

const CLASSIFY_GROUP_SCHEMA = {
  properties: {
    classified: {
      items: {
        properties: {
          id: { type: 'string' },
          notes: { type: 'string' },
          priority: { enum: ['P0', 'P1', 'P2', 'P3'], type: 'string' },
          title: { type: 'string' },
        },
        required: ['id', 'title', 'priority', 'notes'],
        type: 'object',
      },
      type: 'array',
    },
    component: { type: 'string' },
  },
  required: ['component', 'classified'],
  type: 'object',
}

const WRITE_SCHEMA = {
  properties: {
    errors: { items: { type: 'object' }, type: 'array' },
    writeCount: { type: 'integer' },
    writeErrors: { type: 'integer' },
  },
  required: ['writeCount', 'writeErrors', 'errors'],
  type: 'object',
}

const REPORT_SCHEMA = {
  properties: {
    P0: { type: 'integer' },
    P1: { type: 'integer' },
    P2: { type: 'integer' },
    P3: { type: 'integer' },
    classifiedCount: { type: 'integer' },
    report: { type: 'string' },
  },
  required: ['report', 'P0', 'P1', 'P2', 'P3', 'classifiedCount'],
  type: 'object',
}

phase('Enumerate')

const enumerate = await agent(
  `Run exactly this command, feeding it the here-document that follows on standard input:

/opt/homebrew/bin/bash -c 'harness exec issue-triage-enumerate.sh ${all ? '--all' : ''} --ids-stdin' <<'HARNESS_STDIN'
${JSON.stringify(bugIds, null, 2)}
HARNESS_STDIN

It prints one JSON object on stdout. Return that object unchanged. Do not decide anything yourself, do not re-read any source, and do not repair or reinterpret any field.`,
  { label: 'enumerate', phase: 'Enumerate', schema: ENUMERATE_SCHEMA }
)
if (!enumerate) {
  return {
    report: `## Bug Triage

The bug store could not be read.`,
    totalCount: 0,
  }
}
if (enumerate.totalCount === 0) {
  return {
    report: `## Bug Triage

No open \`kind:bug\` entries found.`,
    totalCount: 0,
  }
}
if (enumerate.selectedCount === 0) {
  return {
    newlyLabeled: 0,
    report: `## Bug Triage

All ${enumerate.totalCount} open bug(s) already carry a priority label. Nothing to classify — no model was called.`,
    totalCount: enumerate.totalCount,
  }
}

log(`${enumerate.notFoundCount} requested id(s) were not found in the open bug store: ${JSON.stringify(enumerate.notFound, null, 2)}`)

log(`Mode ${enumerate.mode}: ${enumerate.selectedCount} bug(s) to classify of ${enumerate.totalCount} open (${enumerate.alreadyLabeled} already labeled).`)

phase('Classify')

const grouper = await agent(
  `Group these ${enumerate.selectedCount} bugs by component into AT MOST 10 groups. Use label
prefixes and title keywords as heuristics. Assign each bug to exactly one group. Merge
small or closely related components so the total does not exceed 10. Use "Uncategorized" as
the catch-all for anything that does not fit elsewhere.

Bugs (JSON):
${JSON.stringify(enumerate.bugs, null, 2)}

Return groups with a "component" name and a "bugIds" array (ids only, exactly as given).
Total groups must be at most 10.`,
  { label: 'group', phase: 'Classify', schema: GROUPER_SCHEMA }
)
if (!grouper) {
  return {
    report: `## Bug Triage

Grouping failed — the grouping agent returned nothing; no bug was classified or labeled.`,
    totalCount: enumerate.totalCount,
  }
}

const classify_results = (await parallel(
  grouper.groups.map((group) => () => agent(
    `Classify these bugs for component "${group.component}" using P0–P3 severity.

P0-P3 Severity:
- P0: Blocking with no workaround; data-loss risk; CI/land path broken
- P1: Performance regression with measured numbers; hard workflow stall
- P2: Design-question bug; deferred with known resolution path; soft workflow degradation
- P3: Out-of-scope; accepted residual; cosmetic or doc-only

The bugs in your group, by id:
${JSON.stringify(group.bugIds, null, 2)}

The full record of every selected bug (JSON — use the entries whose id is in your
group, and ignore the rest):
${JSON.stringify(enumerate.bugs, null, 2)}

Return the component name and each bug with id (exactly as given), title, priority
(P0/P1/P2/P3), and a brief one-line notes field.`,
    { label: `classify:${group.component}`, phase: 'Classify', schema: CLASSIFY_GROUP_SCHEMA }
  ))
)).filter(Boolean)
const classify = { results: classify_results, count: classify_results.length }
if (classify.count === 0) {
  return {
    report: `## Bug Triage

Classification returned nothing for all ${JSON.stringify(grouper.groups, null, 2)} group(s); no bug was labeled.`,
    totalCount: enumerate.totalCount,
  }
}

phase('Write Labels')

const write = await agent(
  `Run exactly this command, feeding it the here-document that follows on standard input:

/opt/homebrew/bin/bash -c 'harness exec issue-triage-write.sh' <<'HARNESS_STDIN'
${JSON.stringify(classify.results, null, 2)}
HARNESS_STDIN

It prints one JSON object on stdout. Return that object unchanged. Do not decide anything yourself, do not re-read any source, and do not repair or reinterpret any field.`,
  { label: 'write', phase: 'Write Labels', schema: WRITE_SCHEMA }
)
if (!write) {
  return {
    newlyLabeled: 0,
    report: `## Bug Triage

Every bug was classified, but the label writer produced no result — no priority label was written. Re-run to write them.`,
    totalCount: enumerate.totalCount,
  }
}

log(`Write Labels: ${write.writeCount} label(s) written, ${write.writeErrors} error(s) skipped.`)

phase('Report')

const report = await agent(
  `Run exactly this command, feeding it the here-document that follows on standard input:

/opt/homebrew/bin/bash -c 'harness exec issue-triage-report.sh --mode ${enumerate.mode} --total ${enumerate.totalCount} --newly ${enumerate.selectedCount} --write-count ${write.writeCount} --write-errors ${write.writeErrors} ${date !== '' ? '--date ' + date : ''}' <<'HARNESS_STDIN'
{ "classified": ${JSON.stringify(classify.results, null, 2)}, "bugs": ${JSON.stringify(enumerate.bugs, null, 2)}, "notFound": ${JSON.stringify(enumerate.notFound, null, 2)} }
HARNESS_STDIN

It prints one JSON object on stdout. Return that object unchanged. Do not decide anything yourself, do not re-read any source, and do not repair or reinterpret any field.`,
  { label: 'report', phase: 'Report', schema: REPORT_SCHEMA }
)
if (!report) {
  return {
    newlyLabeled: write.writeCount,
    report: `## Bug Triage

The report could not be assembled, but ${write.writeCount} label(s) were written.`,
    totalCount: enumerate.totalCount,
  }
}

return {
  P0: report.P0,
  P1: report.P1,
  P2: report.P2,
  P3: report.P3,
  mode: enumerate.mode,
  newlyLabeled: write.writeCount,
  notFound: enumerate.notFound,
  report: report.report,
  totalCount: enumerate.totalCount,
  writeErrors: write.writeErrors,
}
