export const meta = {
  name: 'issue-fix-sweep',
  description: 'When the /issue-fix-sweep skill needs a priority-sorted bug list: enumerate open kind:bug entries, classify P0-P3, return sorted list for the conversation-driven fix loop.',
  whenToUse: 'Called by the /issue-fix-sweep skill before it drives the serial fix loop. Returns bugs[] sorted P0-P3 and totalCount.',
  phases: [
    { title: 'Triage', detail: 'enumerate + classify open bugs into P0-P3 priority order' },
  ],
}

// ─── Schemas (mirror issue-triage.js for the triage phase) ───────────────────

const BUGS_SCHEMA = {
  type: 'object',
  properties: {
    bugs: {
      type: 'array',
      items: {
        type: 'object',
        properties: {
          id:     { type: 'string' },
          status: { type: 'string' },
          labels: { type: 'string' },
          title:  { type: 'string' },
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
          bugIds:    { type: 'array', items: { type: 'string' } },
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
          id:       { type: 'string' },
          title:    { type: 'string' },
          priority: { type: 'string', enum: ['P0', 'P1', 'P2', 'P3'] },
          notes:    { type: 'string' },
        },
        required: ['id', 'title', 'priority', 'notes'],
      },
    },
  },
  required: ['component', 'classified'],
}

const MAX_GROUPS = 10
const pOrd = { P0: 0, P1: 1, P2: 2, P3: 3 }

const P0P3_SIGNALS =
  'P0-P3 Severity:\n' +
  '- P0: Blocking with no workaround; data-loss risk; CI/land path broken\n' +
  '- P1: Performance regression with measured numbers; hard workflow stall\n' +
  '- P2: Design-question bug; deferred with known resolution path; soft workflow degradation\n' +
  '- P3: Out-of-scope; accepted residual; cosmetic or doc-only'

// ─── Phase 1: Triage ─────────────────────────────────────────────────────────

phase('Triage')

const enumerated = await agent(
  'Run this command and parse its tab-separated output:\n\n' +
  '/opt/homebrew/bin/bash "$(git rev-parse --show-toplevel)/.claude/scripts/plan-bug-enumerate.sh" --kind bug\n\n' +
  'Each output line is: id\\tstatus\\tlabels\\ttitle\n' +
  'Return all bugs in the "bugs" array. If the command produces no output, return bugs: [].',
  { label: 'enumerate', phase: 'Triage', schema: BUGS_SCHEMA }
)

if (!enumerated || enumerated.bugs.length === 0) {
  log('No open bugs found — nothing to sweep.')
  return { bugs: [], totalCount: 0 }
}

const totalCount = enumerated.bugs.length
log(totalCount + ' open bugs — grouping by component for priority classification…')

const grouped = await agent(
  'Group these ' + totalCount + ' bugs by component into AT MOST ' + MAX_GROUPS + ' groups.\n' +
  'Use label prefixes and title keywords as heuristics. Assign each bug to exactly one group.\n' +
  'Merge small or closely related components so the total does not exceed ' + MAX_GROUPS + '.\n' +
  'Use "Uncategorized" as the catch-all.\n\n' +
  'Bugs (id, labels, title):\n' +
  enumerated.bugs.map(function(b) { return b.id + '\t' + (b.labels || '') + '\t' + b.title }).join('\n') + '\n\n' +
  'Return groups with "component" name and "bugIds" array. Total groups must be ≤ ' + MAX_GROUPS + '.',
  { label: 'group', phase: 'Triage', schema: GROUP_SCHEMA }
)

if (!grouped || grouped.groups.length === 0) {
  log('Grouping failed — aborting sweep.')
  return { bugs: [], totalCount }
}

if (grouped.groups.length >= MAX_GROUPS) {
  log('group cap hit — ' + grouped.groups.length + '/' + MAX_GROUPS + ' groups; some components were merged')
}

if (grouped.groups.length >= MAX_GROUPS) {
  log('group cap hit — ' + grouped.groups.length + '/' + MAX_GROUPS + ' groups; some components were merged')
}

const bugMap = {}
for (var i = 0; i < enumerated.bugs.length; i++) {
  bugMap[enumerated.bugs[i].id] = enumerated.bugs[i]
}

// Classify each group in parallel (same pipeline pattern as issue-triage.js).
const pipelineResults = await pipeline(
  grouped.groups,
  function(group) {
    var bugsInGroup = group.bugIds.map(function(id) { return bugMap[id] }).filter(Boolean)
    return agent(
      'Classify these bugs for component "' + group.component + '" using P0-P3 severity.\n\n' +
      P0P3_SIGNALS + '\n\n' +
      'Bugs:\n' +
      bugsInGroup.map(function(b) {
        return 'id: ' + b.id + ', labels: ' + (b.labels || 'none') + ', title: ' + b.title
      }).join('\n') + '\n\n' +
      'Return the component name and each bug with id, title, priority (P0/P1/P2/P3), and a brief one-line notes field.',
      { label: 'classify:' + group.component, phase: 'Triage', schema: CLASSIFIED_SCHEMA }
    ).then(function(r) {
      if (!r) { log('classify:' + group.component + ' — no result'); return null }
      var counts = { P0: 0, P1: 0, P2: 0, P3: 0 }
      for (var j = 0; j < r.classified.length; j++) {
        var p = r.classified[j].priority
        if (counts[p] !== undefined) counts[p]++
      }
      var parts = ['P0', 'P1', 'P2', 'P3'].filter(function(p) { return counts[p] > 0 }).map(function(p) { return counts[p] + ' ' + p })
      log('classify:' + group.component + ' — ' + (parts.length ? parts.join(', ') : 'no bugs'))
      return r
    })
  }
)

// Flatten all classified bugs into one priority-sorted list.
var allBugs = []
for (var k = 0; k < pipelineResults.length; k++) {
  var result = pipelineResults[k]
  if (!result) continue
  for (var m = 0; m < result.classified.length; m++) {
    allBugs.push(result.classified[m])
  }
}
allBugs.sort(function(a, b) {
  return (pOrd[a.priority] !== undefined ? pOrd[a.priority] : 4) -
         (pOrd[b.priority] !== undefined ? pOrd[b.priority] : 4)
})

log('Triage complete: ' + allBugs.length + ' bugs prioritised (P0→P3). Returning list to skill for per-bug reporting.')

// Return the sorted list — the /issue-fix-sweep skill drives the fix loop
// from the conversation so each result is reported inline as it finishes.
return { bugs: allBugs, totalCount }
