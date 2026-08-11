export const meta = {
  name: 'issue-triage',
  description: 'Two-mode bug triage workflow. Mode 1 (default): classify untagged bugs (args.all=true re-evaluates all open bugs), write priority labels, synthesize a report. Compliance sweep is handled separately by the issue-triage skill after this workflow completes. Mode 2 (args.bugIds): targeted re-triage — filter to requested IDs, classify via LLM, overwrite labels, return old→new report.',
  whenToUse: 'Mode 1: classify and label open kind:bug entries — e.g. before a bug-fix sweep, after a plan lands, or when the user asks what bugs are open. Pre-labeled bugs are skipped by default (near-instant second runs); pass args.all=true to re-evaluate all open bugs. Mode 2: pass args.bugIds (string[]) to re-triage specific bugs. Example: { bugIds: ["abc1234", "def5678"] }.',
  phases: [
    { title: 'Mode 1 — Enumerate', detail: 'run plan-bug-enumerate.sh --kind bug to list all open bugs' },
    { title: 'Mode 1 — Filter', detail: 'read JSONL cache; pure-JS skip for pre-labeled bugs (default) or re-evaluate all when args.all=true; return immediately if nothing to classify' },
    { title: 'Mode 1 — Classify', detail: 'pipeline: classify each untagged group then immediately format its table (no barrier)' },
    { title: 'Mode 1 — Write Labels', detail: 'call plan-bug-set-priority.sh + triage-cache-write.sh for each classified bug; log and skip individual errors' },
    { title: 'Mode 1 — Synthesize', detail: 'JS-only assembly: sort groups by priority, concatenate tables, add totals' },
    { title: 'Mode 2 — Enumerate + Filter to requested IDs', detail: 'enumerate all open bugs, filter to args.bugIds; warn on IDs not found in the store' },
    { title: 'Mode 2 — Classify', detail: 'pass the filtered bug set (no grouping) through LLM classify using P0P3_SIGNALS + CLASSIFIED_SCHEMA' },
    { title: 'Mode 2 — Write Labels', detail: 'call plan-bug-set-priority.sh per bug; individual errors logged and skipped' },
    { title: 'Mode 2 — Report', detail: 'return structured report of each re-classified bug with old priority → new priority' },
  ],
}

// Enumeration returns raw stdout; JS parses TSV deterministically to prevent hallucination.
const RAW_OUTPUT_SCHEMA = {
  type: 'object',
  properties: { stdout: { type: 'string' } },
  required: ['stdout'],
}

// Parse the tab-separated output of plan-bug-enumerate.sh.
// Format per line: id\tstatus\tlabels\ttitle (title may itself contain tabs — join remaining fields).
function parseBugTsv(raw) {
  if (!raw || !raw.trim()) return []
  return raw.split('\n').filter(l => l.trim()).map(line => {
    const parts = line.split('\t')
    return {
      id: (parts[0] || '').trim(),
      status: (parts[1] || '').trim(),
      labels: (parts[2] || '').trim(),
      title: parts.slice(3).join('\t').trim(),
    }
  }).filter(b => b.id)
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

// Parse the labels column (space- or comma-separated label strings) to detect priority:P* labels.
function hasPriorityLabel(labelsStr) {
  if (!labelsStr) return false
  return labelsStr.split(/[\s,]+/).some((l) => /^priority:P[0-3]$/.test(l))
}

// Extract the first priority:P* label from a labels string, or null if none found.
function extractPriority(labelsStr) {
  if (!labelsStr) return null
  const match = labelsStr.split(/[\s,]+/).find((l) => /^priority:P[0-3]$/.test(l))
  return match ? match.replace('priority:', '') : null
}

// ─── MODE DISPATCH ───────────────────────────────────────────────────────────
// Mode 2: targeted re-triage when args.bugIds is present (non-empty string[]).
const isMode2 = args && Array.isArray(args.bugIds) && args.bugIds.length > 0
// args.all=true → re-evaluate all open bugs (including pre-labeled); default = untagged only.
const isAll = !isMode2 && args && args.all === true

if (isMode2) {
  // ── Mode 2 ── Enumerate + Filter to requested IDs ──────────────────────────
  phase('Mode 2 — Enumerate + Filter to requested IDs')

  const enumRaw2 = await agent(
    `Run this exact command and return its complete stdout as a string. Do not parse, transform, or summarize the output — return it verbatim, preserving tabs and newlines:

/opt/homebrew/bin/bash "$(git rev-parse --show-toplevel)/.claude/scripts/plan-bug-enumerate.sh" --kind bug

If the command produces no output, return stdout: "".`,
    { label: 'enumerate-mode2', phase: 'Enumerate', schema: RAW_OUTPUT_SCHEMA }
  )
  const enumResult = { bugs: parseBugTsv(enumRaw2 ? enumRaw2.stdout : '') }

  if (!enumResult || enumResult.bugs.length === 0) {
    log('Mode 2: No open bugs found in the store.')
    return {
      mode: 2,
      report: '## Bug Re-Triage (Mode 2)\n\nNo open `kind:bug` entries found in the store.',
      requestedIds: args.bugIds,
      reclassified: [],
    }
  }

  // Build a map from ID prefix (7 chars) and full ID to the bug entry.
  const allBugMap = {}
  for (const bug of enumResult.bugs) {
    allBugMap[bug.id] = bug
    // Also index by 7-char prefix so callers can pass short IDs.
    if (bug.id.length >= 7) {
      allBugMap[bug.id.slice(0, 7)] = bug
    }
  }

  // Filter the store down to the requested IDs; warn on any not found.
  const targeted = []
  const notFound = []
  for (const reqId of args.bugIds) {
    const bug = allBugMap[reqId] || allBugMap[reqId.slice(0, 7)]
    if (bug) {
      // Avoid duplicates if both short and full ID were requested.
      if (!targeted.find((b) => b.id === bug.id)) {
        targeted.push(bug)
      }
    } else {
      notFound.push(reqId)
    }
  }

  if (notFound.length > 0) {
    log(`Mode 2: WARNING — ${notFound.length} requested ID(s) not found in the store: ${notFound.join(', ')}`)
  }

  if (targeted.length === 0) {
    log('Mode 2: None of the requested IDs were found in the open bug store.')
    return {
      mode: 2,
      report: `## Bug Re-Triage (Mode 2)\n\nNone of the requested IDs were found: ${args.bugIds.join(', ')}`,
      requestedIds: args.bugIds,
      notFound,
      reclassified: [],
    }
  }

  log(`Mode 2: ${targeted.length} bug(s) targeted for re-triage${notFound.length ? ` (${notFound.length} not found)` : ''}.`)

  // Capture old priorities before re-classification.
  const oldPriorities = {}
  for (const bug of targeted) {
    oldPriorities[bug.id] = extractPriority(bug.labels || '')
  }

  // ── Mode 2 — Classify ───────────────────────────────────────────────────────
  phase('Mode 2 — Classify')

  // Targeted re-triage skips grouping — treat all bugs as one "Targeted" component.
  const mode2Classified = await agent(
    `Classify these bugs using P0-P3 severity. These are targeted for re-triage — classify each one independently and carefully.

${P0P3_SIGNALS}

Bugs:
${targeted.map(b => `id: ${b.id}, labels: ${b.labels || 'none'}, title: ${b.title}`).join('\n')}

Return the component name as "Targeted" and each bug with id, title, priority (P0/P1/P2/P3), and a brief one-line notes field.`,
    { label: 'classify:Targeted', phase: 'Classify', schema: CLASSIFIED_SCHEMA }
  )

  if (!mode2Classified || !mode2Classified.classified || mode2Classified.classified.length === 0) {
    log('Mode 2: Classification returned no results.')
    return {
      mode: 2,
      report: '## Bug Re-Triage (Mode 2)\n\nClassification failed — no results returned.',
      requestedIds: args.bugIds,
      notFound,
      reclassified: [],
    }
  }

  const classifiedCount = mode2Classified.classified.length
  const priorityCounts = { P0: 0, P1: 0, P2: 0, P3: 0 }
  for (const bug of mode2Classified.classified) {
    if (priorityCounts[bug.priority] !== undefined) priorityCounts[bug.priority]++
  }
  const countParts = ['P0', 'P1', 'P2', 'P3'].filter((p) => priorityCounts[p]).map((p) => `${priorityCounts[p]} ${p}`)
  log(`Mode 2 classify:Targeted — ${classifiedCount} bug(s): ${countParts.length ? countParts.join(', ') : 'none'}`)

  // ── Mode 2 — Write Labels ───────────────────────────────────────────────────
  phase('Mode 2 — Write Labels')

  const mode2RepoRoot = await agent(
    'Run the command: git rev-parse --show-toplevel\nReturn the single line of output as a plain string.',
    { label: 'get-repo-root-mode2', phase: 'Write Labels', schema: { type: 'object', properties: { path: { type: 'string' } }, required: ['path'] } }
  )
  const mode2Root = mode2RepoRoot ? mode2RepoRoot.path.trim() : ''

  let mode2WriteCount = 0
  let mode2WriteErrors = 0

  if (mode2Root) {
    for (const bug of mode2Classified.classified) {
      const setPriorityResult = await agent(
        `Run this shell command and report the outcome:

/opt/homebrew/bin/bash "${mode2Root}/.claude/scripts/plan-bug-set-priority.sh" "${bug.id}" "${bug.priority}"

If it exits with code 0, report: "ok". If it fails, report the error message from stderr. Do not retry.`,
        { label: `set-priority-mode2:${bug.id}`, phase: 'Write Labels' }
      )
      const outcome = setPriorityResult ? String(setPriorityResult).trim().toLowerCase() : ''
      if (outcome === 'ok' || outcome.startsWith('ok')) {
        mode2WriteCount++
      } else {
        log(`Mode 2 set-priority:${bug.id} — error (skipping): ${setPriorityResult}`)
        mode2WriteErrors++
      }
    }
    log(`Mode 2 Write Labels: ${mode2WriteCount} label(s) written, ${mode2WriteErrors} error(s) skipped.`)
  } else {
    log('Mode 2 Write Labels: could not determine repo root — skipping label writes.')
  }

  // ── Mode 2 — Report ─────────────────────────────────────────────────────────
  phase('Mode 2 — Report')

  const reclassified = mode2Classified.classified.map((bug) => ({
    id: bug.id,
    title: bug.title,
    oldPriority: oldPriorities[bug.id] ?? null,
    newPriority: bug.priority,
    notes: bug.notes,
  }))

  // Build a Markdown table sorted by new priority.
  const reclassifiedSorted = reclassified.slice().sort(
    (a, b) => (pOrd[a.newPriority] ?? 4) - (pOrd[b.newPriority] ?? 4)
  )
  const reclassifiedRows = reclassifiedSorted.map(
    (b) =>
      `| ${b.id.slice(0, 7)} | ${b.title.replace(/\|/g, '\\|')} | ${b.oldPriority ?? '—'} | ${b.newPriority} | ${(b.notes || '').replace(/\|/g, '\\|')} |`
  ).join('\n')

  const mode2Report = [
    '## Bug Re-Triage (Mode 2)',
    '',
    `| ID | Title | Old Priority | New Priority | Notes |`,
    `|---|---|---|---|---|`,
    reclassifiedRows,
    '',
    notFound.length > 0
      ? `**Warning:** ${notFound.length} requested ID(s) not found in the store: ${notFound.join(', ')}`
      : '',
    `**Re-triaged:** ${mode2WriteCount} of ${reclassified.length} bug(s) updated  |  ${mode2WriteErrors} error(s) skipped`,
  ].filter((line) => line !== '').join('\n')

  return {
    mode: 2,
    report: mode2Report,
    requestedIds: args.bugIds,
    notFound,
    reclassified,
    writeCount: mode2WriteCount,
    writeErrors: mode2WriteErrors,
  }
}

// ─── MODE 1 (DEFAULT) ────────────────────────────────────────────────────────

// Phase 1: Enumerate
phase('Mode 1 — Enumerate')
const enumRaw = await agent(
  `Run this exact command and return its complete stdout as a string. Do not parse, transform, or summarize the output — return it verbatim, preserving tabs and newlines:

/opt/homebrew/bin/bash "$(git rev-parse --show-toplevel)/.claude/scripts/plan-bug-enumerate.sh" --kind bug

If the command produces no output, return stdout: "".`,
  { label: 'enumerate', phase: 'Enumerate', schema: RAW_OUTPUT_SCHEMA }
)
const enumerated = { bugs: parseBugTsv(enumRaw ? enumRaw.stdout : '') }

if (!enumerated || enumerated.bugs.length === 0) {
  log('No open bugs found.')
  return { report: '## Bug Triage\n\nNo open `kind:bug` entries found.', totalCount: 0 }
}

const totalCount = enumerated.bugs.length

// Phase 2: Filter — cache read + pure JS.
// args.all=true skips the filter and re-evaluates all open bugs.
// Default: skip bugs that already carry a priority:P* label or a cached decision.
phase('Mode 1 — Filter')

// Batch-read JSONL cache — one agent call for the full file; per-bug lookup is pure JS.
// Supplements the priority:P* label check with decisions cached by triage-cache-write.sh
// in prior sessions (useful when the label write and the current enumerate run overlap).
const cacheContent = await agent(
  `Run: git rev-parse --show-toplevel
Then, if the file <root>/.claude/triage-cache.jsonl exists, read it and return a JSON object mapping each "id" value to its "priority" value. If the file does not exist or is empty, return {}.`,
  { label: 'read-triage-cache', phase: 'Filter', schema: { type: 'object', additionalProperties: { type: 'string' } } }
)
const cacheMap = cacheContent || {}

const untagged = isAll
  ? enumerated.bugs
  : enumerated.bugs.filter((b) => {
      if (hasPriorityLabel(b.labels || '')) return false  // priority:P* label in git-bug store
      if (cacheMap[b.id]) return false                    // cached decision from a prior session
      return true
    })
const alreadyLabeled = totalCount - untagged.length

if (alreadyLabeled > 0) {
  log(`Filter: ${alreadyLabeled} bug${alreadyLabeled === 1 ? '' : 's'} already have priority:P* labels — skipping.`)
}

if (untagged.length === 0) {
  const msg = isAll
    ? 'No open bugs found to classify.'
    : `All ${totalCount} bug${totalCount === 1 ? '' : 's'} already have priority labels.`
  log(`${msg} — returning immediately (no LLM calls).`)
  return {
    report: `## Bug Triage\n\n${msg}`,
    totalCount,
    newlyLabeled: 0,
  }
}

log(`${untagged.length} bug${untagged.length === 1 ? '' : 's'} to classify (${alreadyLabeled} already labeled, ${isAll ? 're-evaluating all' : 'untagged only'}).`)

if (untagged.length > 50) {
  log(`WARNING: ${untagged.length} bugs found — classification will consume substantial tokens. Proceeding.`)
}

// Phase 3: Classify (group then pipeline: classify + immediate JS format) — untagged bugs only.
phase('Mode 1 — Classify')

const untaggedCount = untagged.length
const grouped = await agent(
  `Group these ${untaggedCount} bugs by component into AT MOST ${MAX_GROUPS} groups. Use label prefixes and title keywords as heuristics. Assign each bug to exactly one group. Merge small or closely related components so the total does not exceed ${MAX_GROUPS}. Use "Uncategorized" as the catch-all for anything that does not fit elsewhere.

Bugs (id, labels, title):
${untagged.map(b => `${b.id}\t${b.labels || ''}\t${b.title}`).join('\n')}

Return groups with "component" name and "bugIds" array (IDs only). Total groups must be ≤ ${MAX_GROUPS}.`,
  { label: 'group', phase: 'Classify', schema: GROUP_SCHEMA }
)

if (grouped && grouped.groups.length === MAX_GROUPS) {
  log(`MAX_GROUPS cap reached (${MAX_GROUPS}): some components may be merged; increase MAX_GROUPS if fidelity suffers`)
}
if (!grouped || grouped.groups.length === 0) {
  log('Grouping failed — grouper returned no groups; skipping classification')
  return { report: '## Bug Triage\n\nGrouping failed.', totalCount }
}

const bugMap = {}
for (const bug of untagged) {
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
  (classified, group) => {
    if (!classified) { log(`classify-format:${group.component} — stage 1 returned null; skipping format`); return Promise.resolve(null) }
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

// Phase 4: Write Labels — for each classified bug, call plan-bug-set-priority.sh.
// Errors on individual bugs are logged and skipped without aborting the run.
phase('Mode 1 — Write Labels')

const formatted = pipelineResults.filter(Boolean)

// Collect all classified bugs across all groups for label writing.
const repoRoot = await agent(
  'Run the command: git rev-parse --show-toplevel\nReturn the single line of output as a plain string.',
  { label: 'get-repo-root', phase: 'Write Labels', schema: { type: 'object', properties: { path: { type: 'string' } }, required: ['path'] } }
)
const root = repoRoot ? repoRoot.path.trim() : ''

if (root) {
  let writeCount = 0
  let writeErrors = 0
  for (const group of formatted) {
    for (const bug of group.classified) {
      const setPriorityResult = await agent(
        `Run these two shell commands in sequence and report the combined outcome:
1. /opt/homebrew/bin/bash "${root}/.claude/scripts/plan-bug-set-priority.sh" "${bug.id}" "${bug.priority}"
2. /opt/homebrew/bin/bash "${root}/.claude/scripts/triage-cache-write.sh" "${bug.id}" "${bug.priority}"

If both exit with code 0, report: "ok". If either fails, report the error message from stderr. Do not retry.`,
        { label: `set-priority:${bug.id}`, phase: 'Write Labels' }
      )
      const outcome = setPriorityResult ? String(setPriorityResult).trim().toLowerCase() : ''
      if (outcome === 'ok' || outcome.startsWith('ok')) {
        writeCount++
      } else {
        log(`set-priority:${bug.id} — error (skipping): ${setPriorityResult}`)
        writeErrors++
      }
    }
  }
  log(`Write Labels: ${writeCount} label${writeCount === 1 ? '' : 's'} written, ${writeErrors} error${writeErrors === 1 ? '' : 's'} skipped.`)
} else {
  log('Write Labels: could not determine repo root — skipping label writes.')
}

// Phase 5: Synthesize — JS-only assembly, no LLM.
// Groups arrive pre-formatted from the pipeline; we only sort and concatenate.
phase('Mode 1 — Synthesize')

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

// Summary line preserves the **Total open:** anchor for format compatibility.
const summaryLine = `**Total open:** ${totalCount}  |  **Newly labeled:** ${untagged.length}  |  P0: ${totals.P0}  |  P1: ${totals.P1}  |  P2: ${totals.P2}  |  P3: ${totals.P3}`

// Get today's date. Use args.date if the caller passed it; otherwise a single tiny agent.
const dateStr = (args && args.date)
  ? { date: args.date }
  : await agent(
      'Return today\'s date in YYYY-MM-DD format.',
      { label: 'get-date', phase: 'Synthesize', schema: { type: 'object', properties: { date: { type: 'string' } }, required: ['date'] } }
    )
const today = dateStr?.date ?? '(date unknown)'

const reportBody = formatted.map((g) => g.table).join('\n')
const report = `## Bug Triage — ${today}\n\n${reportBody}\n---\n\n${summaryLine}`

return {
  report,
  totalCount,
  newlyLabeled: untagged.length,
  totals,
}
