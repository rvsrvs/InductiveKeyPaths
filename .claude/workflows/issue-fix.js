export const meta = {
  name: 'issue-fix',
  description: 'Assess a single bug: close stale/not-applicable with rationale, or fix with tests + build verify + commit, then record the outcome. When NOT to use: invoke /plan-lifecycle:issue-review directly when you only need to inspect, annotate, or label a bug without attempting a fix.',
  whenToUse: 'When asked to fix or close a specific git-bug entry by ID. Also called by issue-fix-sweep for each bug in a serial sweep.',
  phases: [
    { title: 'Read',   detail: 'load full bug record via issue-review.sh --id' },
    { title: 'Assess', detail: 'classify as close-stale, close-notapplicable, or fix' },
    { title: 'Fix',    detail: 'implement minimal fix + write tests; build + run tests + commit' },
    { title: 'Record', detail: 'comment + close (fixed/dismissed) or comment only (failed, left open)' },
  ],
}

// ─── Schemas ─────────────────────────────────────────────────────────────────

const BUG_DETAIL_SCHEMA = {
  type: 'object',
  properties: {
    id:       { type: 'string' },
    title:    { type: 'string' },
    status:   { type: 'string' },
    labels:   { type: 'array', items: { type: 'string' } },
    body:     { type: 'string' },
    comments: { type: 'array', items: { type: 'string' } },
  },
  required: ['id', 'title', 'status'],
}

const ASSESS_SCHEMA = {
  type: 'object',
  properties: {
    action: { type: 'string', enum: ['close-stale', 'close-notapplicable', 'fix'] },
    reason: { type: 'string' },
  },
  required: ['action', 'reason'],
}

const IMPL_SCHEMA = {
  type: 'object',
  properties: {
    implemented:     { type: 'boolean' },
    filesChanged:    { type: 'array', items: { type: 'string' } },
    fixDescription:  { type: 'string' },
    testDescription: { type: 'string' },
    blocker:         { type: 'string' },
  },
  required: ['implemented', 'fixDescription'],
}

const VERIFY_SCHEMA = {
  type: 'object',
  properties: {
    buildPassed:   { type: 'boolean' },
    testsPassed:   { type: 'boolean' },
    committed:     { type: 'boolean' },
    commitSha:     { type: 'string' },
    failureDetail: { type: 'string' },
  },
  required: ['buildPassed', 'testsPassed', 'committed'],
}

// ─── Entry-point guard ────────────────────────────────────────────────────────

const bugId = args && args.bugId
if (!bugId) {
  log('ERROR: args.bugId is required')
  return { bugId: null, action: 'error', success: false, summary: 'No bugId provided in args' }
}

// ─── Phase 1: Read ────────────────────────────────────────────────────────────

phase('Read')

const bugDetail = await agent(
  'Run the following command and parse its output to return the full bug record:\n\n' +
  '/opt/homebrew/bin/bash "$(git rev-parse --show-toplevel)/.claude/skills/issue-review/scripts/issue-review.sh" \\\n' +
  '  --id ' + bugId + '\n\n' +
  'Return:\n' +
  '  id       — the bug ID string\n' +
  '  title    — the bug title\n' +
  '  status   — "open" or "closed"\n' +
  '  labels   — array of label strings (one per label)\n' +
  '  body     — the main description text\n' +
  '  comments — array of strings, one per comment\n\n' +
  'If the command fails or the bug is not found, return:\n' +
  '  { "id": "' + bugId + '", "title": "(not found)", "status": "error", "labels": [], "body": "", "comments": [] }',
  { label: 'read:' + bugId, phase: 'Read', schema: BUG_DETAIL_SCHEMA }
)

if (!bugDetail || bugDetail.status === 'error') {
  log('ERROR: could not read bug ' + bugId)
  return { bugId, action: 'error', success: false, summary: 'Could not read bug ' + bugId }
}

const labelsDisplay = (bugDetail.labels || []).join(', ') || 'none'
log('Read: "' + bugDetail.title + '" (' + bugDetail.status + ') — labels: ' + labelsDisplay)

// ─── Phase 2: Assess ──────────────────────────────────────────────────────────

phase('Assess')

const commentsSection = (bugDetail.comments || []).length > 0
  ? '\nPrior comments:\n' + bugDetail.comments.join('\n---\n')
  : ''

const assessment = await agent(
  'You are assessing a bug in the InductiveKeyPath Swift package — a library providing\n' +
  'inductive key paths and case paths for type-safe, composable traversal of Swift types.\n\n' +
  'Bug ' + bugId + ':\n' +
  '  Title:  ' + bugDetail.title + '\n' +
  '  Status: ' + bugDetail.status + '\n' +
  '  Labels: ' + labelsDisplay + '\n' +
  '  Body:\n' + (bugDetail.body || '(no body)') + commentsSection + '\n\n' +
  'Choose exactly one action:\n\n' +
  '  "close-stale"         — The referenced code, API, or condition no longer exists.\n' +
  '                          The bug is obsolete or was already resolved but never closed.\n\n' +
  '  "close-notapplicable" — A design decision renders it moot; it is a duplicate; it\n' +
  '                          describes intentional behaviour; it is a feature request; or\n' +
  '                          it is out of scope for this package.\n\n' +
  '  "fix"                 — A real, reproducible defect whose root cause is identifiable\n' +
  '                          in the current codebase and addressable without a new plan.\n\n' +
  'Return the chosen action and a clear one-paragraph reason.',
  { label: 'assess:' + bugId, phase: 'Assess', schema: ASSESS_SCHEMA }
)

if (!assessment) {
  log('ERROR: assessment returned null for ' + bugId)
  return { bugId, action: 'error', success: false, summary: 'Assessment agent returned null' }
}

log('Assess: ' + assessment.action + ' — ' + assessment.reason.slice(0, 100))

// ─── Close path ───────────────────────────────────────────────────────────────

if (assessment.action === 'close-stale' || assessment.action === 'close-notapplicable') {
  phase('Record')

  const closeLabel = assessment.action === 'close-stale' ? 'Stale' : 'Not applicable'
  // Sanitise reason: remove any embedded double-quotes so the shell argument is safe.
  const safeReason = assessment.reason.replace(/"/g, "'")
  const commentText = closeLabel + ' — automated assessment (issue-fix): ' + safeReason

  await agent(
    'Run these two commands in sequence. The one-mutation-per-call rule requires\n' +
    'separate calls for --comment and --close.\n\n' +
    'Step 1 — add a comment:\n' +
    '/opt/homebrew/bin/bash "$(git rev-parse --show-toplevel)/.claude/skills/issue-review/scripts/issue-review.sh" \\\n' +
    '  --id ' + bugId + ' \\\n' +
    '  --comment "' + commentText + '"\n\n' +
    'Step 2 — close the bug:\n' +
    '/opt/homebrew/bin/bash "$(git rev-parse --show-toplevel)/.claude/skills/issue-review/scripts/issue-review.sh" \\\n' +
    '  --id ' + bugId + ' \\\n' +
    '  --close\n\n' +
    'Wait for each to succeed before running the next. Report any error output.',
    { label: 'close:' + bugId, phase: 'Record' }
  )

  // Verify the close took effect. issue-review.sh requires plan-bug-enumerate.sh
  // (refs path) for post-close checks — git bug ls is stale on git-bug 0.10.1.
  const closeVerify1 = await agent(
    'Verify that bug ' + bugId + ' is now closed. Run:\n\n' +
    '/opt/homebrew/bin/bash "$(git rev-parse --show-toplevel)/.claude/scripts/plan-bug-enumerate.sh" \\\n' +
    '  --kind bug --status closed 2>/dev/null | grep -c "^' + bugId + '" || echo "0"\n\n' +
    'Return { closed: true } if the output is "1", { closed: false } if the output is "0".\n' +
    'If the enumerate script itself fails (non-zero exit or error on stderr), return { closed: false }.',
    {
      label: 'verify-close:' + bugId,
      phase: 'Record',
      schema: {
        type: 'object',
        properties: { closed: { type: 'boolean' } },
        required: ['closed'],
      },
    }
  )
  if (!closeVerify1 || !closeVerify1.closed) {
    log('WARNING: --close did not take effect for ' + bugId + ' — retrying once')
    await agent(
      'The previous --close command did not take effect. Run it again:\n\n' +
      '/opt/homebrew/bin/bash "$(git rev-parse --show-toplevel)/.claude/skills/issue-review/scripts/issue-review.sh" \\\n' +
      '  --id ' + bugId + ' --close\n\n' +
      'Report any error output.',
      { label: 'retry-close:' + bugId, phase: 'Record' }
    )
  }

  const action = assessment.action === 'close-stale' ? 'closed-stale' : 'closed-notapplicable'
  log('Closed ' + bugId + ' as ' + action)
  return { bugId, action, success: true, summary: assessment.reason }
}

// ─── Phase 3: Fix — implement ────────────────────────────────────────────────

phase('Fix')

const impl = await agent(
  'Implement a targeted fix for this bug in the InductiveKeyPath Swift package.\n\n' +
  'Bug ' + bugId + ': ' + bugDetail.title + '\n' +
  'Root cause (from assessment): ' + assessment.reason + '\n' +
  'Body: ' + (bugDetail.body || '(none)') + '\n\n' +
  'Follow these steps exactly:\n\n' +
  '1. LOCATE — Use XcodeGrep and XcodeRead (or XcodeGlob) to find the file(s) responsible\n' +
  '   for the defect. Read the relevant source and test files before making any changes.\n\n' +
  '2. FIX — Apply the minimal targeted change to address the root cause. Do not refactor,\n' +
  '   rename, or clean up unrelated code. Do not add features.\n\n' +
  '3. TEST — Write a new @Test function (import Testing — use the Swift Testing framework)\n' +
  '   that reproduces the bug on the unfixed code (note this in a comment) and passes\n' +
  '   after the fix. Place it in the most appropriate existing test file.\n' +
  '   If a unit test genuinely cannot be written (external state, pure build issue),\n' +
  '   explain why in the "blocker" field but still set implemented=true.\n\n' +
  'Return:\n' +
  '  implemented     — true if code edits were made; false if nothing could be changed\n' +
  '  filesChanged    — paths of edited files (relative to repo root)\n' +
  '  fixDescription  — what was changed and why it fixes the root cause (1-2 sentences)\n' +
  '  testDescription — what the new test covers (1 sentence), or why one could not be written\n' +
  '  blocker         — only when implemented=false: what prevented the fix',
  { label: 'implement:' + bugId, phase: 'Fix', schema: IMPL_SCHEMA }
)

if (!impl || !impl.implemented) {
  const blocker = (impl && impl.blocker)
    ? impl.blocker
    : 'Implementation agent returned null or made no changes'
  log('Fix blocked for ' + bugId + ': ' + blocker)

  phase('Record')
  const safeBlocker = blocker.replace(/"/g, "'")
  await agent(
    'Add a comment to bug ' + bugId + ' explaining the failed attempt. Do NOT close it.\n\n' +
    '/opt/homebrew/bin/bash "$(git rev-parse --show-toplevel)/.claude/skills/issue-review/scripts/issue-review.sh" \\\n' +
    '  --id ' + bugId + ' \\\n' +
    '  --comment "Automated fix attempt (issue-fix): implementation could not proceed. ' + safeBlocker + ' — left open for manual follow-up."',
    { label: 'comment-impl-failed:' + bugId, phase: 'Record' }
  )
  return { bugId, action: 'failed', success: false, summary: blocker }
}

const filesLabel = (impl.filesChanged || []).length + ' file(s)'
log('Implement: changed ' + filesLabel + ' — ' + impl.fixDescription.slice(0, 80))

// ─── Phase 3: Fix — verify + commit ──────────────────────────────────────────

const filesArg = JSON.stringify(impl.filesChanged || [])
const commitTitle = 'fix(' + bugId + '): ' + (bugDetail.title || 'fix').replace(/"/g, "'")
const commitBody = impl.fixDescription + (impl.testDescription ? ' ' + impl.testDescription : '')

const verify = await agent(
  'Verify the fix for bug ' + bugId + ' and commit it if build and tests pass.\n\n' +
  'Changed files: ' + (impl.filesChanged || []).join(', ') + '\n' +
  'Fix: ' + impl.fixDescription + '\n' +
  'Test: ' + (impl.testDescription || '(none written)') + '\n\n' +
  'Steps:\n\n' +
  '1. BUILD — Run BuildProject via the Xcode MCP tool. Zero warnings required (project\n' +
  '   treats warnings as errors). If it fails, collect ALL diagnostics, fix every issue\n' +
  '   in one pass, then rebuild once. If still failing, set buildPassed=false.\n\n' +
  '2. TEST — Run RunAllTests (or RunSomeTests for the affected suite). If tests fail,\n' +
  '   fix them in one repair pass, then re-run once. If still failing, set testsPassed=false.\n\n' +
  '3. COMMIT — Only if buildPassed=true AND testsPassed=true:\n' +
  '   Use the Skill tool to invoke the "git-commit" skill.\n' +
  '   Files to stage: ' + filesArg + '\n' +
  '   Title: "' + commitTitle + '"\n' +
  '   Body: "' + commitBody.replace(/"/g, "'") + '"\n\n' +
  'Return: buildPassed, testsPassed, committed (true only if git-commit succeeded),\n' +
  'commitSha (if available), failureDetail (non-empty only on failure).',
  { label: 'verify:' + bugId, phase: 'Fix', schema: VERIFY_SCHEMA }
)

// ─── Phase 4: Record ─────────────────────────────────────────────────────────

phase('Record')

const fixSucceeded = verify && verify.buildPassed && verify.testsPassed && verify.committed

if (fixSucceeded) {
  const parts = [
    'Fixed by automated issue-fix sweep.',
    impl.fixDescription,
    impl.testDescription ? 'Test: ' + impl.testDescription : '',
    verify.commitSha ? 'Commit: ' + verify.commitSha : '',
  ]
  const successComment = parts.filter(Boolean).join(' ').replace(/"/g, "'")

  await agent(
    'Run these two commands in sequence (one-mutation-per-call rule):\n\n' +
    'Step 1 — add a comment:\n' +
    '/opt/homebrew/bin/bash "$(git rev-parse --show-toplevel)/.claude/skills/issue-review/scripts/issue-review.sh" \\\n' +
    '  --id ' + bugId + ' \\\n' +
    '  --comment "' + successComment + '"\n\n' +
    'Step 2 — close the bug:\n' +
    '/opt/homebrew/bin/bash "$(git rev-parse --show-toplevel)/.claude/skills/issue-review/scripts/issue-review.sh" \\\n' +
    '  --id ' + bugId + ' \\\n' +
    '  --close\n\n' +
    'Wait for each to succeed.',
    { label: 'close-fixed:' + bugId, phase: 'Record' }
  )

  // Verify the close took effect (same refs-path check as the close-stale path above).
  const closeVerify2 = await agent(
    'Verify that bug ' + bugId + ' is now closed. Run:\n\n' +
    '/opt/homebrew/bin/bash "$(git rev-parse --show-toplevel)/.claude/scripts/plan-bug-enumerate.sh" \\\n' +
    '  --kind bug --status closed 2>/dev/null | grep -c "^' + bugId + '" || echo "0"\n\n' +
    'Return { closed: true } if the output is "1", { closed: false } if the output is "0".\n' +
    'If the enumerate script itself fails (non-zero exit or error on stderr), return { closed: false }.',
    {
      label: 'verify-close:' + bugId,
      phase: 'Record',
      schema: {
        type: 'object',
        properties: { closed: { type: 'boolean' } },
        required: ['closed'],
      },
    }
  )
  if (!closeVerify2 || !closeVerify2.closed) {
    log('WARNING: --close did not take effect for ' + bugId + ' — retrying once')
    await agent(
      'The previous --close command did not take effect. Run it again:\n\n' +
      '/opt/homebrew/bin/bash "$(git rev-parse --show-toplevel)/.claude/skills/issue-review/scripts/issue-review.sh" \\\n' +
      '  --id ' + bugId + ' --close\n\n' +
      'Report any error output.',
      { label: 'retry-close:' + bugId, phase: 'Record' }
    )
  }

  log('Fixed and closed ' + bugId)
  return { bugId, action: 'fixed', success: true, summary: impl.fixDescription }
}

// Fix failed — comment but leave open
const failureDetail = verify
  ? (verify.failureDetail || (!verify.buildPassed ? 'Build failed' : 'Tests failed'))
  : 'Verify agent returned null'

const safeFixDesc   = impl.fixDescription.replace(/"/g, "'")
const safeFailure   = failureDetail.replace(/"/g, "'")
const failedComment = 'Automated fix attempt (issue-fix): ' + safeFixDesc +
                      ' — blocked by: ' + safeFailure + '. Left open for manual follow-up.'

await agent(
  'Add a comment to bug ' + bugId + ' documenting the failed fix attempt. Do NOT close it.\n\n' +
  '/opt/homebrew/bin/bash "$(git rev-parse --show-toplevel)/.claude/skills/issue-review/scripts/issue-review.sh" \\\n' +
  '  --id ' + bugId + ' \\\n' +
  '  --comment "' + failedComment + '"',
  { label: 'comment-verify-failed:' + bugId, phase: 'Record' }
)

log('Fix failed for ' + bugId + ': ' + failureDetail)
return { bugId, action: 'failed', success: false, summary: failureDetail }
