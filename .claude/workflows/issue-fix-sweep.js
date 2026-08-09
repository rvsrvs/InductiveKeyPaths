export const meta = {
  name: 'issue-fix-sweep',
  description: 'Prepare all open bugs (reading persisted priority:P* labels) then fix or close them serially — highest priority first. When NOT to use: use /issue-fix for a single known bug ID, or /issue-triage when you only need a priority report without attempting fixes.',
  whenToUse: 'For unattended nightly sweeps. Reads persisted priority:P* labels from all open kind:bug entries, warns about untagged bugs, sorts tagged bugs P0→P3, then attempts to fix or close each one serially in priority order.',
  phases: [
    { title: 'Prepare', detail: 'enumerate open bugs; split by priority:P* label; warn on untagged; sort P0→P3' },
    { title: 'Sweep',   detail: 'serial loop: issue-fix workflow per bug, P0 first' },
    { title: 'Report',  detail: 'summarize outcomes: fixed, closed, failed' },
  ],
}

// ─── Priority ordering ────────────────────────────────────────────────────────

const pOrd = { P0: 0, P1: 1, P2: 2, P3: 3 }

// Parse a labels string (tab-separated TSV field) and return the first matching
// priority:P* value, or null if none found.
function parsePriority(labelsStr) {
  if (!labelsStr) return null
  var parts = labelsStr.split(/\s+/)
  for (var i = 0; i < parts.length; i++) {
    var m = parts[i].match(/^priority:(P[0-3])$/i)
    if (m) return m[1].toUpperCase()
  }
  return null
}

// ─── Phase 1: Prepare ─────────────────────────────────────────────────────────
//
// Pure JS — no LLM agents. Reads persisted priority:P* labels and splits bugs
// into tagged (has priority:P*) and untagged (no priority label at all).

phase('Prepare')

const enumerated = await agent(
  'Run this command and parse its tab-separated output:\n\n' +
  '/opt/homebrew/bin/bash "$(git rev-parse --show-toplevel)/.claude/scripts/plan-bug-enumerate.sh" --kind bug\n\n' +
  'Each output line is: id\\tstatus\\tlabels\\ttitle\n' +
  'Return all bugs in the "bugs" array. If the command produces no output, return bugs: [].',
  {
    label: 'enumerate',
    phase: 'Prepare',
    schema: {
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
    },
  }
)

if (!enumerated || enumerated.bugs.length === 0) {
  log('No open bugs found — nothing to sweep.')
  return { report: '## Issue Fix Sweep\n\nNo open `kind:bug` entries found.', totalCount: 0, results: [] }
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

if (grouped.groups.length === MAX_GROUPS) {
  log('group count at cap (' + MAX_GROUPS + ') — some components may have been merged')
}

const bugMap = {}
for (var i = 0; i < enumerated.bugs.length; i++) {
  var bug = enumerated.bugs[i]
  var priority = parsePriority(bug.labels || '')
  if (priority) {
    taggedBugs.push({ id: bug.id, title: bug.title, priority: priority })
  } else {
    untaggedIds.push(bug.id)
  }
}

if (untaggedIds.length > 0) {
  log(
    'Warning: ' + untaggedIds.length + ' bugs have no priority label and will be skipped.\n' +
    'Run: /issue-triage with these IDs: ' + untaggedIds.join(' ')
  )
}

// Sort tagged bugs P0→P3.
taggedBugs.sort(function(a, b) {
  return (pOrd[a.priority] !== undefined ? pOrd[a.priority] : 4) -
         (pOrd[b.priority] !== undefined ? pOrd[b.priority] : 4)
})

if (taggedBugs.length === 0) {
  log('No tagged bugs to sweep — all ' + totalCount + ' open bugs lack a priority:P* label.')
  return {
    report: '## Issue Fix Sweep\n\nNo tagged `kind:bug` entries found.\n\n' +
      (untaggedIds.length > 0
        ? 'Run `/issue-triage` for these untagged bugs: ' + untaggedIds.join(' ')
        : ''),
    totalCount,
    results: [],
  }
}

log('Prepare complete: ' + taggedBugs.length + ' tagged bugs sorted P0→P3. Starting serial sweep…')

// ─── Phase 2: Sweep ───────────────────────────────────────────────────────────
//
// Serial loop — one bug at a time, highest priority first.
// workflow() is valid here because issue-fix-sweep is the top-level workflow
// and issue-fix.js uses only agent() calls (nesting is one level only).

phase('Sweep')

var results = []
for (var n = 0; n < taggedBugs.length; n++) {
  var bug = taggedBugs[n]

  // Honour the token budget if the caller set one (e.g. "+500k" directive).
  // Each bug costs roughly 4-8 agent calls in the fix path (~40-80k tokens).
  if (budget.total && budget.remaining() < 50000) {
    log('Budget low (' + Math.round(budget.remaining() / 1000) + 'k remaining) — stopping sweep after ' + n + '/' + taggedBugs.length + ' bugs.')
    break
  }

  log('[' + (n + 1) + '/' + taggedBugs.length + '] ' + bug.priority + ' — ' + bug.id + ': ' + bug.title)

  var fixResult = await workflow('issue-fix', { bugId: bug.id })

  var outcome = fixResult
    ? fixResult
    : { bugId: bug.id, action: 'error', success: false, summary: 'issue-fix workflow returned null' }

  results.push({ priority: bug.priority, title: bug.title, result: outcome })
  log('Done: ' + bug.id + ' → ' + outcome.action)
}

// ─── Phase 3: Report ─────────────────────────────────────────────────────────

phase('Report')

var counts = { fixed: 0, 'closed-stale': 0, 'closed-notapplicable': 0, failed: 0, error: 0 }
for (var r = 0; r < results.length; r++) {
  var action = results[r].result.action
  if (counts[action] !== undefined) counts[action]++
  else counts.error++
}

var tableRows = results.map(function(item) {
  var r2 = item.result
  var summary = (r2.summary || '').replace(/\|/g, '\\|').slice(0, 80)
  return '| ' + r2.bugId.slice(0, 7) + ' | ' + item.title.replace(/\|/g, '\\|') + ' | ' + item.priority + ' | ' + r2.action + ' | ' + summary + ' |'
}).join('\n')

var tableHeader = '| ID | Title | Priority | Outcome | Summary |\n|---|---|---|---|---|'
var table = tableRows.length > 0 ? tableHeader + '\n' + tableRows : tableHeader + '\n*(no bugs processed)*'

var summaryLine =
  '**Processed:** ' + results.length + '/' + totalCount +
  '  |  Fixed: ' + counts.fixed +
  '  |  Closed-stale: ' + counts['closed-stale'] +
  '  |  Closed-N/A: ' + counts['closed-notapplicable'] +
  '  |  Failed: ' + counts.failed +
  '  |  Errors: ' + counts.error

var report = '## Issue Fix Sweep\n\n' + table + '\n\n---\n\n' + summaryLine + '\n'

log(summaryLine)
return { report, totalCount, results, counts }
