export const meta = {
  name: 'issue-triage',
  description: 'Enumerate open kind:bug entries, classify by severity in parallel, synthesize a priority report',
  phases: [
    { title: 'Enumerate', detail: 'run plan-bug-enumerate.sh --kind bug to list open bugs' },
    { title: 'Classify', detail: 'group by component then parallel P0-P3 classification' },
    { title: 'Synthesize', detail: 'format Markdown triage report with totals summary' },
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

const REPORT_SCHEMA = {
  type: 'object',
  properties: {
    report: { type: 'string' },
  },
  required: ['report'],
}

const P0P3_SIGNALS = `P0-P3 Severity:
- P0: Blocking with no workaround; data-loss risk; CI/land path broken
- P1: Performance regression with measured numbers; hard workflow stall
- P2: Design-question bug; deferred with known resolution path; soft workflow degradation
- P3: Out-of-scope; accepted residual; cosmetic or doc-only`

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

// Phase 2: Classify
phase('Classify')

const grouped = await agent(
  `Group these ${totalCount} bugs by component. Use label prefixes and title keywords as heuristics. Assign each bug to exactly one group. Use "Uncategorized" for bugs that don't match any component.

Bugs (id, labels, title):
${enumerated.bugs.map(b => `${b.id}\t${b.labels || ''}\t${b.title}`).join('\n')}

Return groups with "component" name and "bugIds" array (IDs only).`,
  { label: 'group', phase: 'Classify', schema: GROUP_SCHEMA }
)

if (!grouped || grouped.groups.length === 0) {
  return { report: '## Bug Triage\n\nGrouping failed.', totalCount }
}

const bugMap = {}
for (const bug of enumerated.bugs) {
  bugMap[bug.id] = bug
}

const classifiedGroups = await parallel(grouped.groups.map(group => () => {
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
}))

// Phase 3: Synthesize
phase('Synthesize')

const classified = classifiedGroups.filter(Boolean)
log(`Synthesizing ${classified.length} component group${classified.length === 1 ? '' : 's'}…`)
const totals = { P0: 0, P1: 0, P2: 0, P3: 0 }
for (const group of classified) {
  for (const bug of group.classified) {
    const p = bug.priority
    if (totals[p] !== undefined) totals[p]++
  }
}

// Sort bugs within groups by priority; sort groups by their highest-priority bug
const pOrd = { P0: 0, P1: 1, P2: 2, P3: 3 }
for (const group of classified) {
  group.classified.sort((a, b) => pOrd[a.priority] - pOrd[b.priority])
}
classified.sort((a, b) => {
  const topA = a.classified.length ? Math.min(...a.classified.map(bug => pOrd[bug.priority])) : 4
  const topB = b.classified.length ? Math.min(...b.classified.map(bug => pOrd[bug.priority])) : 4
  return topA - topB
})

const summaryLine = `**Total open:** ${totalCount}  |  P0: ${totals.P0}  |  P1: ${totals.P1}  |  P2: ${totals.P2}  |  P3: ${totals.P3}`

const synthesized = await agent(
  `Produce a Markdown bug triage report from these pre-classified, pre-sorted groups.

Groups (sorted by highest priority first):
${JSON.stringify(classified, null, 2)}

Format:
## Bug Triage — <today's date>

### <Component>

| ID | Title | Priority | Notes |
|---|---|---|---|
| <7-char prefix> | <title> | P0-P3 | <one-line note> |

(one table per component group)

${summaryLine}

Return only the full Markdown as the "report" field.`,
  { label: 'synthesize', phase: 'Synthesize', schema: REPORT_SCHEMA }
)

// Post-completion audit (optional): /opt/homebrew/bin/bash "$REPO/.claude/scripts/session-subagent-audit.sh" --since-minutes 90 --sidechains
return {
  report: synthesized ? synthesized.report : summaryLine,
  totalCount,
  totals,
}
