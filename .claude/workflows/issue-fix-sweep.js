export const meta = {
  name: 'issue-fix-sweep',
  description: 'Enumerate open kind:bug entries, sort by priority P0→P3, and return a priority-sorted list. The calling skill drives the per-bug loop via sequential Workflow calls — one issue-fix per bug — reporting each result as a conversation text message so progress is visible in all contexts (CLI and Xcode). Optional args.priority (e.g. "P2") limits to one tier. When NOT to use: use /issue-fix for a single known bug ID, or /issue-triage when you only need a priority report.',
  whenToUse: 'Called by the issue-fix-sweep skill to enumerate and sort open kind:bug entries. Returns { bugs, totalCount } — the skill then loops, calling Workflow({ name: "issue-fix", args: { bugId } }) for each bug one at a time and posting a text message for each result.',
  phases: [
    { title: 'Prepare', detail: 'enumerate open bugs; split by priority:P* label; warn on untagged; apply optional priority filter; sort P0→P3; return list' },
  ],
}

// ─── Priority ordering ────────────────────────────────────────────────────────

const pOrd = { P0: 0, P1: 1, P2: 2, P3: 3 }

// Labels column is comma-separated (e.g. "deferred,design,kind:bug,priority:P2").
function parsePriority(labelsStr) {
  if (!labelsStr) return null
  var parts = labelsStr.split(/[\s,]+/)
  for (var i = 0; i < parts.length; i++) {
    var m = parts[i].match(/^priority:(P[0-3])$/i)
    if (m) return m[1].toUpperCase()
  }
  return null
}

// ─── Phase 1: Prepare ─────────────────────────────────────────────────────────

phase('Prepare')

// Return raw TSV verbatim — the LLM copies stdout without reformatting 174 objects,
// which is the main reason Prepare was slow. JS parses the TSV below.
const enumResult = await agent(
  'Run this command and return its exact stdout as the `raw` field. ' +
  'Do NOT parse or reformat the output — copy it verbatim:\n\n' +
  '/opt/homebrew/bin/bash "$(git rev-parse --show-toplevel)/.claude/scripts/plan-bug-enumerate.sh" --kind bug\n\n' +
  'Each output line is tab-separated: id\\tstatus\\tlabels\\ttitle\n' +
  'If the command produces no output or fails, return { raw: "" }.',
  {
    label: 'enumerate',
    phase: 'Prepare',
    schema: {
      type: 'object',
      properties: { raw: { type: 'string' } },
      required: ['raw'],
    },
  }
)

// Parse TSV in JS — avoids asking the LLM to structure ~170 objects.
var rawLines = (enumResult && enumResult.raw ? enumResult.raw.trim().split('\n') : []).filter(Boolean)
var allBugs = rawLines.map(function(line) {
  var parts = line.split('\t')
  return { id: parts[0] || '', status: parts[1] || '', labels: parts[2] || '', title: parts.slice(3).join('\t') || '' }
}).filter(function(b) { return b.id.length > 0 })

if (allBugs.length === 0) {
  log('No open bugs found — nothing to sweep.')
  return { bugs: [], totalCount: 0 }
}

const totalCount = allBugs.length
log(totalCount + ' open bugs found — splitting by priority:P* label…')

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
    : 'No tagged bugs to sweep — all ' + totalCount + ' open bugs lack a priority:P* label.'
  log(noTagMsg)
  return {
    bugs: [],
    totalCount,
    warning: noTagMsg + (!priorityFilter && untaggedIds.length > 0 ? ' Run `/issue-triage` for: ' + untaggedIds.join(' ') : ''),
  }
}

var sweepLabel = priorityFilter
  ? (taggedBugs.length + ' ' + priorityFilter + ' bug(s)')
  : (taggedBugs.length + ' tagged bugs sorted P0→P3')
log('Prepare complete: ' + sweepLabel + '. Returning list to skill for per-bug Workflow calls.')

return { bugs: taggedBugs, totalCount }
