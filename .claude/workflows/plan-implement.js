export const meta = {
  name: 'plan-implement',
  description: 'Run all remaining phases of a plan unattended with per-phase review gate',
  whenToUse: 'When a PlanN.md plan has remaining phases to implement end-to-end and unattended serial execution with per-phase review gates is required. Invoke via /plan-lifecycle:plan-implement; do not call directly.',
  phases: [
    { title: 'Discover', detail: 'read plan-file checklist + phase list to find remaining phases' },
    { title: 'Implement', detail: 'phase-implement subagent for each phase' },
    { title: 'Review', detail: 'file-type review gates (script-review/workflow-review) + phase-review subagent' },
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

const FILE_TYPE_REVIEW_SCHEMA = {
  type: 'object',
  properties: {
    verdict: { type: 'string', enum: ['PASS', 'FAIL'] },
    reason: { type: 'string' },
  },
  required: ['verdict'],
}

const GATE_SCHEMA = {
  type: 'object',
  properties: {
    passed: { type: 'boolean' },
    output: { type: 'string' },
  },
  required: ['passed', 'output'],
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

// stopWithTriage — build a STOPPED return and, on a GENUINE stop, auto-triage the
// stop-cause into a prioritized, de-duplicated kind:bug (Plan
// 2026-07-29-plan-dag-hardening-self-triage, Phase 4, D3). Every STOP path routes
// through here so triage fires exactly once per genuine STOP — and NEVER on clean
// completion (the COMPLETE return below does not call this). The deterministic
// mechanism (priority mapping, signature, de-dup, filing) lives in the
// plan-stop-triage.sh script under the shared store lock (D1); this helper only
// supplies the stop-cause class (the first finding's category) and the captured
// handoff, honouring "mechanism in scripts, judgment in agents".
async function stopWithTriage(phaseId, findings, handoff, stopCode) {
  const stopClass = (findings && findings[0] && findings[0].category) || 'completeness'
  const codeFlag = stopCode ? ` --code '${stopCode}'` : ''
  if (stopCode) log(`STOP_CODE=${stopCode}`)
  log(`Phase ${phaseId}: STOP (${stopClass}) — auto-triaging…`)
  // Fire-and-record: the triage agent writes the handoff to a temp file and runs
  // the mechanism script, which prints FILED=<id> (new bug) or DEDUP=<id> (an open
  // bug with this stop-cause signature already exists — no second bug is filed).
  const triage = await agent(
    `Auto-triage this plan-implement STOP into a prioritized, de-duplicated bug.\n` +
    `Run the deterministic mechanism script and report its single-line output verbatim:\n` +
    `REPO="$(git rev-parse --show-toplevel)"\n` +
    `HF="$(mktemp)"\n` +
    `cat > "$HF" <<'PLAN_IMPLEMENT_HANDOFF_EOF'\n` +
    `${handoff}\n` +
    `PLAN_IMPLEMENT_HANDOFF_EOF\n` +
    `/opt/homebrew/bin/bash "$REPO/.claude/scripts/plan-stop-triage.sh" --plan '${args.plan}' --phase '${phaseId}' --class '${stopClass}'${codeFlag} --handoff-file "$HF"\n` +
    `rm -f "$HF"\n` +
    `The script files exactly one kind:bug on a new stop-cause (prints FILED=<id>) or none on a duplicate signature (prints DEDUP=<id>). Report the FILED=/DEDUP= line. Do not file any bug yourself.`,
    { label: `triage:${phaseId}`, phase: 'Review' }
  )
  return {
    status: 'STOPPED',
    phase: phaseId,
    // The phase agent's final handoff message — surfaced, not dropped (d9d2614)
    // and consumed by the triage above (5eddbb1).
    handoff,
    triage: triage != null ? String(triage) : '(triage agent returned no output)',
    findings: findings ?? [],
  }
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
  `REPO="$(git rev-parse --show-toplevel)"; /opt/homebrew/bin/bash "$REPO/.claude/scripts/parse-plan-id.sh" '${args.plan}'\n` +
  `It prints two lines: PLAN=<id> then PLAN_FILE=<filename>. Return the value after PLAN_FILE= as planFile ` +
  `(the bare filename, no plans/ prefix). If the script prints nothing (the resolver rejected the label), return planFile: "".`,
  { schema: PLAN_FILE_SCHEMA, label: 'resolve-plan-file', phase: 'Discover' }
)
if (!resolved || !resolved.planFile) {
  log(`plan-implement DISCOVER_ERROR: plan label '${args.plan}' did not resolve to a file — halting`)
  return { status: 'DISCOVER_ERROR', plan: args.plan }
}
const planFile = resolved.planFile

// Read the completion trace and the plan file in parallel (barrier justified —
// both results needed before the loop can start).
//
// The completion trace is the plan file's own per-phase checklist, NOT the
// retired `.claude/progress/<slug>.md` ledger (that path was retired in the
// 0.3.9 git-bug CRDT-DAG cutover; see the phase-ledger skill — "Do not create,
// read, or write it"). For a SOURCE=file plan the committed checklist marks are
// the durable per-plan resume trace; for a SOURCE=gitbug plan the projected
// plan file reflects the phase-status labels, so the same read works in both
// modes. Reading git log for "Phase N" would be unsafe here — every prior plan
// also has "Phase 1"/"Phase 2" commits, so an unscoped log scan would wrongly
// mark this plan's phases complete. The plan file is per-plan and unambiguous.
const [ledger, planData] = await parallel([
  () => agent(
    `Read plans/${planFile} at the repo root.\n` +
    `A phase is COMPLETE when EVERY item under its "### Checklist" is marked "[x]" (none left as "[ ]", "[~]", or "[!]").\n` +
    `Return the ordinals of all complete phases as completedPhases. Extract the ordinal from each "## Phase N" header — for example "## Phase 0 — Housekeeping" → "0", "## Phase 2.1 — ..." → "2.1".\n` +
    `This is the SOURCE=file resume trace: a phase's checklist marks are committed together with that phase, so committed "[x]" marks are the durable record of completion (the retired .claude/progress ledger is no longer used).\n` +
    `If no phase is fully checked, return completedPhases: [].`,
    { schema: LEDGER_SCHEMA, label: 'ledger', phase: 'Discover' }
  ).then(r => { log('ledger resolved'); return r }),
  () => agent(
    `Read plans/${planFile} at the repo root.\n` +
    `Return the ordered list of ALL phases (including Exports and Commit & Tag).\n` +
    `For each phase, provide its id, title, and isFinal: true only for the last phase (Commit & Tag).\n` +
    `The id must be exactly the ordinal from the "## Phase N:" header — for example "## Phase 1:" → id "1", "## Phase 2.1:" → id "2.1". Never prepend the plan number or use "/" separators.`,
    { schema: PHASES_SCHEMA, label: 'parse-plan', phase: 'Discover' }
  ).then(r => { log('parse-plan resolved'); return r }),
])

if (!ledger || !planData) {
  log(`plan-implement DISCOVER_ERROR: ledger or plan data could not be read for '${args.plan}' — halting`)
  return { status: 'DISCOVER_ERROR', plan: args.plan }
}

// Agents sometimes return plan-qualified IDs like "2.12/1" instead of bare
// ordinals like "1". Strip any "plan/" prefix so ledger and plan IDs compare
// on equal footing, regardless of how the agent chose to format them.
// Also strip the "phase-" prefix emitted by date-slug plans whose headers use
// the form "## Phase `phase-N`" — normalizes "phase-0" → "0" so both the
// ledger agent and the phases agent produce matching ordinals, and the
// commit-verify check looks for "Phase 0" rather than "Phase phase-0".
// "2.12/1" → "1", "phase-0" → "0", "2.1" → "2.1"
const normalizeId = id => {
  if (!id) return ''
  if (id.includes('/')) id = id.split('/').pop()
  const m = id.match(/^phase-(.+)$/)
  return m ? m[1] : id
}
const completedSet = new Set(ledger.completedPhases.map(normalizeId))
const phases = planData.phases.map(p => ({ ...p, id: normalizeId(p.id) }))

let remaining = phases
  .filter(p => !completedSet.has(p.id))

if (args.endPhase) {
  // cmpId("1.2", "1.10") < 0; cmpId("2", "1") > 0; cmpId("1.1", "1.1") === 0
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

  // Pre-dispatch the Phase Scout so the impl agent receives the brief directly
  // in its prompt and cannot confuse scout-return with task-completion (bug ec53f19:
  // impl agent was returning the scout brief as its own final output, treating
  // scout dispatch as phase completion with no implementation work done).
  const scout = await agent(
    `You are a Phase Scout. Read the project orientation documents and return a compact phase brief.\n` +
    `Follow the spec exactly at: .claude/skills/phase-implement/references/scout-brief-spec.md\n` +
    `The plan file is: plans/${planFile}\n` +
    `Substitute PLAN=${args.plan}, PHASE=${p.id}, Plan[PLAN].md=plans/${planFile} throughout the spec.\n` +
    `Return ONLY the structured brief text — no preamble, no commentary.`,
    { label: `scout:${p.id}`, phase: 'Implement' }
  )
  const scoutBrief = scout != null
    ? String(scout)
    : (() => {
        log(`Phase ${p.id}: scout returned no output — using fallback brief`)
        return `(scout returned no output — read plans/${planFile} directly for Phase ${p.id} steps and checklist)`
      })()

  const impl = await agent(
    `Read and follow .claude/skills/phase-implement/SKILL.md exactly, with these exceptions:\n` +
    `- Skip Step 4 (Phase Scout): the brief is already provided below — use it directly.\n` +
    `  THE BRIEF IS YOUR INPUT, NOT YOUR OUTPUT. Do not return the brief text. After reading it,\n` +
    `  proceed immediately to the RESUME CHECK and then to implementation. Returning the brief\n` +
    `  as your final response is always wrong — the workflow verifies a commit, not a brief.\n` +
    `- Skip Step 6 (Surface ambiguities): this is an unattended run. Proceed with the most conservative reasonable interpretation of anything unspecified or ambiguous, and note any such assumption in the commit message body.\n` +
    `- Skip Step 14 (Land the branch): do not push, create a PR, or merge — the orchestrating workflow handles that.\n` +
    `\n` +
    `PHASE SCOUT BRIEF (Step 4 already dispatched — do NOT dispatch another scout):\n` +
    `--- BEGIN BRIEF ---\n` +
    `${scoutBrief}\n` +
    `--- END BRIEF ---\n` +
    `\n` +
    `RESUME CHECK — before you start, look for partial work a prior failed attempt at THIS phase left stashed. Run:\n` +
    `  git stash list\n` +
    `Look for a line containing 'plan-implement WIP: Phase ${p.id} (${args.plan})'. If a matching stash exists, do NOT blindly start over. Inspect it first with 'git stash show -p <ref>' (the <ref> is the 'stash@{N}' at the start of the matching line) and compare it against Phase ${p.id}'s Steps in the plan. Then decide:\n` +
    `- If the stashed work is a sound, on-scope start: apply it with 'git stash apply <ref>' and continue building from there.\n` +
    `- If it is wrong, incomplete in a misleading way, or diverges from the plan: discard it and start fresh.\n` +
    `Either way, state in the commit body which stash you found, whether you applied or discarded it, and why. If no matching stash exists, proceed normally.\n` +
    `\n` +
    `IMPORTANT: You MUST complete through Step 13 (Commit) before returning. The workflow verifies your commit and ledger entry immediately after you return. Do not return early — if a build or review step fails, fix it and continue.\n` +
    `CRITICAL FAILURE MODE — do not return a gate result as final output: if your last action was running /swift:code-review, /meta:workflow-review, /core:script-review, /knowledge:markdown-review, SwiftProjectRules, swiftlint, shfmt, markdownlint, or ANY lint/format/review check and it returned PASS, Ready, or clean, you have NOT finished the phase. Gate pass ≠ phase complete. /meta:workflow-review returning "Ready" is especially dangerous — it is a pre-flight gate inside the git-commit skill, not the commit itself. You must continue to Steps 11 (mark every checklist item [x]), 12 (update CHANGELOG.md), and 13 (git commit via the git-commit skill). Returning a "passed", "clean", "Ready", or "no violations" gate report as your final text without having committed is always an error.\n` +
    `\n` +
    `Plan: ${args.plan}  Phase: ${p.id}`,
    { label: `impl:${p.id}` }
  )
  if (!impl) {
    log(`Phase ${p.id}: implement agent returned no result — stopping`)
    return await stopWithTriage(p.id, [{ category: 'completeness', severity: 'blocking', description: 'implement agent returned no result (agent crash or timeout)', file: `plans/${planFile}`, evidence: 'impl agent returned null' }], '(no handoff — implement agent returned null)', 'impl')
  }

  // Capture the phase agent's final handoff message (the free-form return text
  // of the impl agent — it has no schema, so its whole return IS the handoff).
  // Every STOP below carries it so the stop-cause is never dropped (d9d2614);
  // Phase 4 self-triage consumes this same field.
  const handoff = String(impl)

  // ── Auto-commit recovery ──────────────────────────────────────────────
  // The impl agent sometimes exits after a review-pass without committing
  // (documented failure mode: returns gate result as final text). This
  // deterministic step fires before the commit-gate, commits any staged or
  // dirty-tracked state on behalf of the phase, so the gate always sees a
  // commit rather than stopping the whole workflow.
  await agent(
    `Run the following command and report its full stdout:\n` +
    `REPO="$(git rev-parse --show-toplevel)"\n` +
    `/opt/homebrew/bin/bash "$REPO/.claude/scripts/phase-commit-recovery.sh" '${args.plan}' '${p.id}'\n` +
    `Report RECOVERY=SKIPPED (no action needed) or RECOVERY=COMMITTED (auto-committed dirty state).`,
    { label: `commit-recovery:${p.id}`, phase: 'Review' }
  )

  phase('Review')

  // ── File-type review gates (c504053) ──────────────────────────────────
  // Mirror git-commit Steps 6 and 8: if the phase commit touched
  // .claude/scripts/*.sh or .claude/workflows/*.js, run the corresponding
  // reviews before phase-review. Fires even when the impl agent skipped
  // them — the workflow is the backstop.
  const ftReview = await agent(
    `Determine whether the latest commit (HEAD) touched any files matching:\n` +
    `  a) .claude/scripts/*.sh or .claude/skills/*/scripts/*.sh\n` +
    `  b) .claude/workflows/*.js\n` +
    `Run: git show --name-only HEAD --format=''\n` +
    `For each category present:\n` +
    `  a) Invoke /core:script-review --no-index-check on the .sh files\n` +
    `  b) Invoke /meta:workflow-review --no-parity-check on the .js files\n` +
    `The --no-index-check and --no-parity-check flags suppress global ecosystem checks\n` +
    `(build-executable-index.sh --check and check-workflow-parity.sh) — these are\n` +
    `pre-commit responsibilities, not per-phase ones. Per-file checks still run.\n` +
    `If no files match either category, return verdict=PASS, reason="no script or workflow files in commit".\n` +
    `Return verdict=PASS if all reviews pass (or no relevant files). Return verdict=FAIL with reason listing each blocking finding if any review has Must-fix findings.`,
    { schema: FILE_TYPE_REVIEW_SCHEMA, label: `file-type-review:${p.id}`, phase: 'Review' }
  )
  if (ftReview && ftReview.verdict === 'FAIL') {
    log(`Phase ${p.id}: file-type-review FAIL — ${ftReview.reason}`)
    return await stopWithTriage(p.id, [{
      category: 'completeness',
      severity: 'blocking',
      description: `script-review or workflow-review failed for Phase ${p.id}: ${ftReview.reason ?? 'see findings'}`,
      file: `plans/${planFile}`,
      evidence: ftReview.reason ?? 'file-type-review returned FAIL',
    }], handoff, 'verify')
  }

  // ── Deterministic completeness gates (Phase 3 of 2026-08-09-phase-review-deterministic-gates) ──
  // Gate 1: phase-commit-gate.sh — did a Phase N commit land on this branch?
  const commitGate = await agent(
    `Run the following command exactly and report the exit code and raw stdout:\n` +
    `REPO="$(git rev-parse --show-toplevel)"\n` +
    `/opt/homebrew/bin/bash "$REPO/.claude/scripts/phase-commit-gate.sh" '${args.plan}' '${p.id}'\n` +
    `Return passed=true if the script exits 0; passed=false if it exits 1 or any other non-zero code.\n` +
    `Return the full stdout of the script as output (KEY=value lines, e.g. "COMMIT=MISSING" or "COMMIT=<sha>\\nCLEAN=yes").`,
    { schema: GATE_SCHEMA, label: `commit-gate:${p.id}`, phase: 'Review' }
  )
  if (!commitGate || !commitGate.passed) {
    const gateOutput = commitGate?.output ?? 'COMMIT=MISSING (gate agent returned no output)'
    log(`Phase ${p.id}: commit-gate FAIL — ${gateOutput}`)
    return await stopWithTriage(p.id, [{
      category: 'completeness',
      severity: 'blocking',
      description: `phase-commit-gate: no commit for Phase ${p.id} of plan '${args.plan}' found on this branch. ${gateOutput}`,
      file: `plans/${planFile}`,
      evidence: gateOutput,
    }], handoff, 'accept')
  }

  // Gate 2: phase-checklist-gate.sh — are all checklist items complete?
  const checklistGate = await agent(
    `Run the following command exactly and report the exit code and raw stdout:\n` +
    `REPO="$(git rev-parse --show-toplevel)"\n` +
    `/opt/homebrew/bin/bash "$REPO/.claude/scripts/phase-checklist-gate.sh" "$REPO/plans/${planFile}" '${p.id}'\n` +
    `Return passed=true if the script exits 0; passed=false if it exits 1 or any other non-zero code.\n` +
    `Return the full stdout of the script as output (e.g. "COMPLETE=yes" or "COMPLETE=no\\nINCOMPLETE_ITEM=- [ ] ...").`,
    { schema: GATE_SCHEMA, label: `checklist-gate:${p.id}`, phase: 'Review' }
  )
  if (!checklistGate || !checklistGate.passed) {
    const gateOutput = checklistGate?.output ?? 'COMPLETE=no (gate agent returned no output)'
    log(`Phase ${p.id}: checklist-gate FAIL — ${gateOutput}`)
    return await stopWithTriage(p.id, [{
      category: 'completeness',
      severity: 'blocking',
      description: `phase-checklist-gate: Phase ${p.id} checklist has incomplete items. ${gateOutput}`,
      file: `plans/${planFile}`,
      evidence: gateOutput,
    }], handoff, 'accept')
  }

  const review = await agent(
    `Read and follow .claude/skills/phase-review/SKILL.md exactly.\n` +
    `Plan: ${args.plan}  Phase: ${p.id}`,
    { schema: REVIEW_SCHEMA, label: `review:${p.id}` }
  )
  if (!review || review.verdict !== 'PASS') {
    const blocking = (review?.findings ?? []).filter((f) => f.severity === 'blocking').length
    log(`Phase ${p.id}: review ${review ? `FAIL — ${blocking} blocking finding${blocking === 1 ? '' : 's'}` : 'agent returned no result'}`)
    return await stopWithTriage(p.id, review?.findings ?? [], handoff, 'verify')
  }

  log(`Phase ${p.id} delivered — ${p.title}`)
}

const lastPhase = remaining[remaining.length - 1]
// Post-completion audit (optional): /opt/homebrew/bin/bash "$REPO/.claude/scripts/session-subagent-audit.sh" --since-minutes 90 --sidechains
return {
  status: 'COMPLETE',
  completedPhases: remaining.map(p => p.id),
  isFinalPhase: lastPhase.isFinal,
}
