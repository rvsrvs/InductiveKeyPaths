export const meta = {
  name: 'plan-implement',
  description: 'Run all remaining phases of a plan unattended with per-phase review gate',
  phases: [
    { title: 'Discover', detail: 'read ledger and plan file to find remaining phases' },
    { title: 'Implement', detail: 'phase-implement subagent for each phase' },
    { title: 'Review', detail: 'phase-review subagent verifies each commit' },
  ],
}

const LEDGER_SCHEMA = {
  type: 'object',
  properties: {
    completedPhases: { type: 'array', items: { type: 'string' } },
  },
  required: ['completedPhases'],
}

const PLAN_FILE_SCHEMA = {
  type: 'object',
  properties: {
    planFile: { type: 'string' },
  },
  required: ['planFile'],
}

const PHASES_SCHEMA = {
  type: 'object',
  properties: {
    phases: {
      type: 'array',
      items: {
        type: 'object',
        properties: {
          id: { type: 'string' },
          title: { type: 'string' },
          isFinal: { type: 'boolean' },
        },
        required: ['id', 'title', 'isFinal'],
      },
    },
  },
  required: ['phases'],
}

const COMMIT_VERIFY_SCHEMA = {
  type: 'object',
  properties: {
    committed: { type: 'boolean' },
    commitMessage: { type: 'string' },
    reason: { type: 'string' },
  },
  required: ['committed'],
}

const REVIEW_SCHEMA = {
  type: 'object',
  properties: {
    verdict: { type: 'string', enum: ['PASS', 'FAIL'] },
    findings: {
      type: 'array',
      items: {
        type: 'object',
        properties: {
          category: {
            type: 'string',
            enum: ['scope', 'completeness', 'test-validity', 'test-failure'],
          },
          severity: { type: 'string', enum: ['blocking', 'warning'] },
          description: { type: 'string' },
          file: { type: 'string' },
          evidence: { type: 'string' },
        },
        required: ['category', 'severity', 'description'],
      },
    },
  },
  required: ['verdict', 'findings'],
}

// Discover: resolve the plan file name once, then read ledger and plan file.
phase('Discover')

// Resolve the plan's file stem through the canonical dual-form resolver
// (parse-plan-id.sh): Dewey label N → PlanN.md, date-slug label → <slug>.md
// (Plan 3.8). Never hardcode a "Plan" prefix — it is invalid for date-slug
// plans and would point every ledger/plan-file read at a nonexistent path,
// silently resetting progress on resume. A label that fails to resolve fails
// loudly here as DISCOVER_ERROR rather than being masked downstream.
const resolved = await agent(
  `Run this exactly and report ONLY the raw stdout, nothing else:\n` +
  `REPO="$(git rev-parse --show-toplevel)"; bash "$REPO/.claude/scripts/parse-plan-id.sh" '${args.plan}' | sed -n 's/^PLAN_FILE=//p'\n` +
  `Return the single filename it prints as planFile. If it prints nothing (the resolver rejected the label), return planFile: "".`,
  { schema: PLAN_FILE_SCHEMA, label: 'resolve-plan-file', phase: 'Discover' }
)
if (!resolved || !resolved.planFile) {
  return { status: 'DISCOVER_ERROR', plan: args.plan }
}
const planFile = resolved.planFile

// Read ledger and plan file in parallel (barrier justified — both results
// needed before the loop can start).
const [ledger, planData] = await parallel([
  () => agent(
    `Run: cat "$(git rev-parse --show-toplevel)/.claude/progress/${planFile}" 2>/dev/null || echo "[]"\n` +
    `Parse the output as a list of completed phase IDs.\n` +
    `Each line beginning with "Phase " records a completed phase. Extract just the ordinal after "Phase " and before ":" or any other character — for example "Phase 1: ..." → "1", "Phase 2.1: ..." → "2.1".\n` +
    `Return those ordinals as completedPhases. If the file is absent or empty, return completedPhases: [].`,
    { schema: LEDGER_SCHEMA, label: 'ledger', phase: 'Discover' }
  ),
  () => agent(
    `Read plans/${planFile} at the repo root.\n` +
    `Return the ordered list of ALL phases (including Exports and Commit & Tag).\n` +
    `For each phase, provide its id, title, and isFinal: true only for the last phase (Commit & Tag).\n` +
    `The id must be exactly the ordinal from the "## Phase N:" header — for example "## Phase 1:" → id "1", "## Phase 2.1:" → id "2.1". Never prepend the plan number or use "/" separators.`,
    { schema: PHASES_SCHEMA, label: 'parse-plan', phase: 'Discover' }
  ),
])

if (!ledger || !planData) {
  return { status: 'DISCOVER_ERROR', plan: args.plan }
}

// Agents sometimes return plan-qualified IDs like "2.12/1" instead of bare
// ordinals like "1". Strip any "plan/" prefix so ledger and plan IDs compare
// on equal footing, regardless of how the agent chose to format them.
const normalizeId = id => (id && id.includes('/')) ? id.split('/').pop() : (id || '')
const completedSet = new Set(ledger.completedPhases.map(normalizeId))
const phases = planData.phases.map(p => ({ ...p, id: normalizeId(p.id) }))

let remaining = phases
  .filter(p => !completedSet.has(p.id))

if (args.endPhase) {
  // Numeric-aware Dewey-decimal comparison to handle IDs like "1.10" vs "1.2".
  const cmpId = (a, b) => {
    const as = a.split('.').map(Number)
    const bs = b.split('.').map(Number)
    for (let i = 0; i < Math.max(as.length, bs.length); i++) {
      const diff = (as[i] ?? 0) - (bs[i] ?? 0)
      if (diff !== 0) return diff
    }
    return 0
  }
  remaining = remaining.filter(p => cmpId(p.id, args.endPhase) <= 0)
}

if (remaining.length === 0) {
  log('All phases already complete per ledger.')
  return { status: 'COMPLETE', completedPhases: [], isFinalPhase: false }
}

log(`Running ${remaining.length} phase(s): ${remaining.map(p => p.id).join(', ')}`)

// Serial loop — each phase must commit before the next begins.
for (const p of remaining) {
  phase('Implement')
  const impl = await agent(
    `Read and follow .claude/skills/phase-implement/SKILL.md exactly, with these two exceptions:\n` +
    `- Skip Step 6 (Surface ambiguities): this is an unattended run. Proceed with the most conservative reasonable interpretation of anything unspecified or ambiguous, and note any such assumption in the commit message body.\n` +
    `- Skip Step 14 (Land the branch): do not push, create a PR, or merge — the orchestrating workflow handles that.\n` +
    `\n` +
    `RESUME CHECK — before you start, look for partial work a prior failed attempt at THIS phase left stashed. Run:\n` +
    `  git stash list | grep -F 'plan-implement WIP: Phase ${p.id} (${args.plan})'\n` +
    `If a matching stash exists, do NOT blindly start over. Inspect it first with 'git stash show -p <ref>' (the <ref> is the 'stash@{N}' at the start of the matching line) and compare it against Phase ${p.id}'s Steps in the plan. Then decide:\n` +
    `- If the stashed work is a sound, on-scope start: apply it with 'git stash apply <ref>' and continue building from there.\n` +
    `- If it is wrong, incomplete in a misleading way, or diverges from the plan: discard it and start fresh.\n` +
    `Either way, state in the commit body which stash you found, whether you applied or discarded it, and why. If no matching stash exists, proceed normally.\n` +
    `\n` +
    `IMPORTANT: You MUST complete through Step 13 (Commit) before returning. The workflow verifies your commit and ledger entry immediately after you return. Do not return early — if a build or review step fails, fix it and continue. Returning without a commit is always an error.\n` +
    `\n` +
    `Plan: ${args.plan}  Phase: ${p.id}`,
    { label: `impl:${p.id}` }
  )
  if (!impl) {
    return { status: 'AGENT_ERROR', phase: p.id, stage: 'implement' }
  }

  // Verify commit actually landed before handing off to review.
  // If the implement agent reported success but forgot to commit, review
  // would examine the previous phase's diff and block on every check.
  phase('Review')
  const verify = await agent(
    `Run these commands and report the raw output:\n` +
    `1. cat "$(git rev-parse --show-toplevel)/.claude/progress/${planFile}" 2>/dev/null\n` +
    `2. git log --oneline -1\n` +
    `3. git status --porcelain\n` +
    `Return committed=true only when ALL hold:\n` +
    `- The ledger file contains a line that includes "Phase ${p.id}"\n` +
    `- The git log line includes "Phase ${p.id}"\n` +
    `- git status --porcelain shows no untracked or modified files, EXCEPT a modification to ".claude/progress/${planFile}" is acceptable (phase-ledger writes it after the commit; it is committed separately)\n` +
    `Return the commit message in commitMessage. If committed=false, explain why in reason. ` +
    `If git status shows unexpected untracked or modified files (other than the ledger), include their paths in reason.`,
    { schema: COMMIT_VERIFY_SCHEMA, label: `commit-verify:${p.id}`, phase: 'Review' }
  )
  if (!verify || !verify.committed) {
    // The impl agent left the working tree dirty. Stash it (including untracked
    // files) so a retry or the next phase does not fail the clean-tree pre-flight
    // check, WITHOUT destroying the partial work — the user can inspect or recover
    // it via `git stash`. Never `git clean -fd` here: it deletes untracked files
    // unrecoverably, discarding an entire phase's worth of agent output.
    const stashMsg = `plan-implement WIP: Phase ${p.id} (${args.plan})`
    const cleanup = await agent(
      `Run the following and report the output verbatim:\n` +
      `1. git status --porcelain\n` +
      `2. git stash push -u -m "${stashMsg}"\n` +
      `3. git stash list | head -1\n` +
      `4. git status --porcelain\n` +
      `The stash preserves all uncommitted work (tracked + untracked) and leaves the tree clean. ` +
      `If step 2 reports "No local changes to save", there was nothing to preserve — report that. ` +
      `Do not commit anything and do not run git clean.`,
      { label: `stash:${p.id}`, phase: 'Review' }
    )
    return {
      status: 'STOPPED',
      phase: p.id,
      findings: [{
        category: 'completeness',
        severity: 'blocking',
        description: `phase-implement agent completed but no commit or ledger entry was found for Phase ${p.id}. The partial work has been STASHED (not deleted) — inspect it with \`git stash show -p stash@{0}\` and recover with \`git stash apply\`. Reason: ${verify?.reason ?? 'ledger/commit check failed'}.`,
        file: `.claude/progress/${planFile}`,
        evidence: `${verify?.reason ?? 'ledger check returned committed=false'}\n\nStash: ${stashMsg}\n${cleanup ?? '(cleanup agent returned no output)'}`,
      }],
    }
  }

  const review = await agent(
    `Read and follow .claude/skills/phase-review/SKILL.md exactly.\n` +
    `Plan: ${args.plan}  Phase: ${p.id}`,
    { schema: REVIEW_SCHEMA, label: `review:${p.id}` }
  )
  if (!review || review.verdict !== 'PASS') {
    return {
      status: 'STOPPED',
      phase: p.id,
      findings: review?.findings ?? [],
    }
  }

  log(`Phase ${p.id} PASS — ${p.title}`)
}

const lastPhase = remaining[remaining.length - 1]
return {
  status: 'COMPLETE',
  completedPhases: remaining.map(p => p.id),
  isFinalPhase: lastPhase.isFinal,
}
