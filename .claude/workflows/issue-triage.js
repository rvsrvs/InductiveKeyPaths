export const meta = {
  name: 'issue-triage',
  description: 'Enumerate open kind:bug entries, classify by severity in parallel, synthesize a priority report',
  whenToUse: 'When you need a prioritized, severity-classified report of all open kind:bug entries — e.g. before starting a bug-fix sweep, after a plan lands, or when the user asks what bugs are open.',
  phases: [
    { title: 'Enumerate', detail: 'run plan-bug-enumerate.sh --kind bug to list open bugs' },
    { title: 'Classify', detail: 'pipeline: classify each group then immediately format its table (no barrier)' },
    { title: 'Synthesize', detail: 'JS-only assembly: sort groups by priority, concatenate tables, add totals' },
  ],
}

const BUGS_SCHEMA = {
  type: 'object',
  properties: {
    bugs: {
      type: 'array',
      items: {
        type: 'object',
        properties: {
          id: { type: 'string' },
          status: { type: 'string' },
          labels: { type: 'string' },
          title: { type: 'string' },
        },
        required: ['id', 'status', 'title'],
      },
    },
  },
  required: ['bugs'],
}

const GROUP_SCHEMA = {
  type: 'object',
  properties: {
    groups: {
      type: 'array',
      items: {
        type: 'object',
        properties: {
          component: { type: 'string' },
          bugIds: { type: 'array', items: { type: 'string' } },
        },
        required: ['component', 'bugIds'],
      },
    },
  },
  required: ['groups'],
}

const CLASSIFIED_SCHEMA = {
  type: 'object',
  properties: {
    component: { type: 'string' },
    classified: {
      type: 'array',
      items: {
        type: 'object',
        properties: {
          id: { type: 'string' },
          title: { type: 'string' },
          priority: { type: 'string', enum: ['P0', 'P1', 'P2', 'P3'] },
          notes: { type: 'string' },
        },
        required: ['id', 'title', 'priority', 'notes'],
      },
    },
  },
  required: ['component', 'classified'],
}

// Hard cap on classify agents — keeps concurrency predictable and limits token burn.
const MAX_GROUPS = 10

const P0P3_SIGNALS = `P0-P3 Severity:
- P0: Blocking with no workaround; data-loss risk; CI/land path broken
- P1: Performance regression with measured numbers; hard workflow stall
- P2: Design-question bug; deferred with known resolution path; soft workflow degradation
- P3: Out-of-scope; accepted residual; cosmetic or doc-only`

// Priority ordering used in both the classify-log and the JS format stage.
const pOrd = { P0: 0, P1: 1, P2: 2, P3: 3 }

// Build a Markdown table for one classified group (pure JS, no LLM).
// Bugs are sorted by priority within the table.
function buildGroupTable(component, classified) {
  const sorted = classified.slice().sort((a, b) => (pOrd[a.priority] ?? 4) - (pOrd[b.priority] ?? 4))
  const rows = sorted.map(b =>
    `| ${b.id.slice(0, 7)} | ${b.title.replace(/\|/g, '\\|')} | ${b.priority} | ${(b.notes || '').replace(/\|/g, '\\|')} |`
  ).join('\n')
  return `### ${component}\n\n| ID | Title | Priority | Notes |\n|---|---|---|---|\n${rows}\n`
}

// Phase 1: Enumerate
phase('Enumerate')
const enumerated = await agent(
  `Run this command and parse its tab-separated output:

/opt/homebrew/bin/bash "$(git rev-parse --show-toplevel)/.claude/scripts/plan-bug-enumerate.sh" --kind bug

Each output line is: id\\tstatus\\tlabels\\ttitle
Return all bugs in the "bugs" array. If the command produces no output, return bugs: [].`,
  { label: 'enumerate', phase: 'Enumerate', schema: BUGS_SCHEMA }
)

if (!enumerated || enumerated.bugs.length === 0) {
  log('No open bugs found.')
  return { report: '## Bug Triage\n\nNo open `kind:bug` entries found.', totalCount: 0 }
}

const totalCount = enumerated.bugs.length

if (totalCount > 50) {
  log(`WARNING: ${totalCount} open bugs found — classification will consume substantial tokens. Proceeding.`)
}
log(`${totalCount} open bugs — grouping by component…`)

// Phase 2: Classify (group then pipeline: classify + immediate JS format)
phase('Classify')

const grouped = await agent(
  `Group these ${totalCount} bugs by component into AT MOST ${MAX_GROUPS} groups. Use label prefixes and title keywords as heuristics. Assign each bug to exactly one group. Merge small or closely related components so the total does not exceed ${MAX_GROUPS}. Use "Uncategorized" as the catch-all for anything that does not fit elsewhere.

Bugs (id, labels, title):
${enumerated.bugs.map(b => `${b.id}\t${b.labels || ''}\t${b.title}`).join('\n')}

Return groups with "component" name and "bugIds" array (IDs only). Total groups must be ≤ ${MAX_GROUPS}.`,
  { label: 'group', phase: 'Classify', schema: GROUP_SCHEMA }
)

if (!grouped || grouped.groups.length === 0) {
  return { report: '## Bug Triage\n\nGrouping failed.', totalCount }
}

const bugMap = {}
for (const bug of enumerated.bugs) {
  bugMap[bug.id] = bug
}

// pipeline(): classify each group then IMMEDIATELY format its Markdown table without
// waiting for other groups (no barrier). Stage 2 is pure JS — no LLM call per group.
const pipelineResults = await pipeline(
  grouped.groups,
  // Stage 1: classify
  (group) => {
    const bugsInGroup = group.bugIds.map(id => bugMap[id]).filter(Boolean)
    return agent(
      `Classify these bugs for component "${group.component}" using P0-P3 severity.

${P0P3_SIGNALS}

Bugs:
${bugsInGroup.map(b => `id: ${b.id}, labels: ${b.labels || 'none'}, title: ${b.title}`).join('\n')}

Return the component name and each bug with id, title, priority (P0/P1/P2/P3), and a brief one-line notes field.`,
      { label: `classify:${group.component}`, phase: 'Classify', schema: CLASSIFIED_SCHEMA }
    ).then((r) => {
      if (!r) { log(`classify:${group.component} — no result`); return r }
      const counts = { P0: 0, P1: 0, P2: 0, P3: 0 }
      for (const bug of r.classified) { if (counts[bug.priority] !== undefined) counts[bug.priority]++ }
      const parts = ['P0', 'P1', 'P2', 'P3'].filter((p) => counts[p]).map((p) => `${counts[p]} ${p}`)
      log(`classify:${group.component} — ${parts.length ? parts.join(', ') : 'no bugs'}`)
      return r
    })
  },
  // Stage 2: format to Markdown table immediately (pure JS, no LLM).
  // prevResult is the classified group from stage 1; originalItem is the original group.
  (classified) => {
    if (!classified) return Promise.resolve(null)
    const table = buildGroupTable(classified.component, classified.classified)
    const topPriority = classified.classified.reduce(
      (best, b) => Math.min(best, pOrd[b.priority] ?? 4), 4
    )
    return Promise.resolve({
      component: classified.component,
      table,
      topPriority,
      classified: classified.classified,
    })
  }
)

// Phase 3: Synthesize — JS-only assembly, no LLM.
// Groups arrive pre-formatted from the pipeline; we only sort and concatenate.
phase('Synthesize')

const formatted = pipelineResults.filter(Boolean)
log(`Synthesizing ${formatted.length} component group${formatted.length === 1 ? '' : 's'} — JS assembly, no LLM`)

// Sort groups by their highest-priority bug
formatted.sort((a, b) => a.topPriority - b.topPriority)

const totals = { P0: 0, P1: 0, P2: 0, P3: 0 }
for (const g of formatted) {
  for (const bug of g.classified) {
    const p = bug.priority
    if (totals[p] !== undefined) totals[p]++
  }
}

const summaryLine = `**Total open:** ${totalCount}  |  P0: ${totals.P0}  |  P1: ${totals.P1}  |  P2: ${totals.P2}  |  P3: ${totals.P3}`

// Get today's date. Use args.date if the caller passed it; otherwise a single tiny agent.
const dateStr = (args && args.date)
  ? args.date
  : await agent(
      'Return today\'s date in YYYY-MM-DD format. Reply with only the date string, nothing else.',
      { label: 'get-date', phase: 'Synthesize' }
    )
const today = dateStr ? String(dateStr).trim() : '(date unknown)'

const reportBody = formatted.map((g) => g.table).join('\n')
const report = `## Bug Triage — ${today}\n\n${reportBody}\n---\n\n${summaryLine}\n`

// Post-completion audit (optional): /opt/homebrew/bin/bash "$REPO/.claude/scripts/session-subagent-audit.sh" --since-minutes 90 --sidechains
return {
  report,
  totalCount,
  totals,
}
