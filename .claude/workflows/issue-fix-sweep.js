export const meta = {
  name: 'issue-fix-sweep',
  description: 'Parse and sort a pre-fetched bug list from args.bugsRaw (raw stdout of plan-bug-enumerate.sh --kind bug). Returns { bugs, totalCount } sorted P0→P3. The calling skill runs the enumeration script via Bash tool and passes stdout here so no agent is needed just to copy script output. Optional args.priority limits to one tier.',
  whenToUse: 'Called by the issue-fix-sweep skill after it runs plan-bug-enumerate.sh --kind bug directly via Bash tool. Pass the full stdout as args.bugsRaw. Returns { bugs, totalCount } — the skill then loops, calling Workflow({ name: "issue-fix", args: { bugId } }) for each bug one at a time.',
  phases: [
    { title: 'Parse', detail: 'parse pre-fetched TSV from args.bugsRaw; split by priority; sort P0→P3; apply optional priority filter; return list' },
  ],
}

// ─── Pure computation — no agent() calls needed ───────────────────────────────
//
// The calling skill runs plan-bug-enumerate.sh via Bash tool and passes its
// full stdout here as args.bugsRaw. This workflow only parses, sorts, and
// filters that data. No LLM round-trip is needed to copy script output.

const pOrd = { P0: 0, P1: 1, P2: 2, P3: 3 }

function parsePriority(labelsStr) {
  if (!labelsStr) return null
  var parts = labelsStr.split(/[\s,]+/)
  for (var i = 0; i < parts.length; i++) {
    var m = parts[i].match(/^priority:(P[0-3])$/i)
    if (m) return m[1].toUpperCase()
  }
  return null
}

if (!args || typeof args.bugsRaw !== 'string') {
  log('ERROR: args.bugsRaw is required. Run plan-bug-enumerate.sh --kind bug via Bash tool and pass its stdout here.')
  return { bugs: [], totalCount: 0, error: 'args.bugsRaw missing — see skill Step 1' }
}

var rawLines = args.bugsRaw.trim().split('\n').filter(Boolean)
var allBugs = rawLines.map(function(line) {
  var parts = line.split('\t')
  return {
    id: parts[0] || '',
    status: parts[1] || '',
    labels: parts[2] || '',
    title: parts.slice(3).join('\t') || '',
  }
}).filter(function(b) { return b.id.length > 0 })

if (allBugs.length === 0) {
  log('No open bugs found in args.bugsRaw — nothing to sweep.')
  return { bugs: [], totalCount: 0 }
}

var taggedBugs = []
var untaggedIds = []

for (var i = 0; i < allBugs.length; i++) {
  var bug = allBugs[i]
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

taggedBugs.sort(function(a, b) {
  return (pOrd[a.priority] !== undefined ? pOrd[a.priority] : 4) -
         (pOrd[b.priority] !== undefined ? pOrd[b.priority] : 4)
})

var priorityFilter = (args && args.priority) ? args.priority.toUpperCase() : null
if (priorityFilter) {
  taggedBugs = taggedBugs.filter(function(b) { return b.priority === priorityFilter })
  log('Priority filter active: ' + priorityFilter + ' only — ' + taggedBugs.length + ' matching bug(s).')
}

if (taggedBugs.length === 0) {
  var noTagMsg = priorityFilter
    ? 'No ' + priorityFilter + ' bugs to sweep.'
    : 'No tagged bugs to sweep — all ' + allBugs.length + ' open bugs lack a priority:P* label.'
  log(noTagMsg)
  return {
    bugs: [],
    totalCount: allBugs.length,
    warning: noTagMsg + (!priorityFilter && untaggedIds.length > 0 ? ' Run `/issue-triage` for: ' + untaggedIds.join(' ') : ''),
  }
}

var sweepLabel = priorityFilter
  ? (taggedBugs.length + ' ' + priorityFilter + ' bug(s)')
  : (taggedBugs.length + ' tagged bugs sorted P0→P3')
log('Prepare complete: ' + sweepLabel + '. Returning list to skill for per-bug Workflow calls.')

return { bugs: taggedBugs, totalCount: allBugs.length }
