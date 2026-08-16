export const meta = {
  name: 'plan-review',
  description: 'Deep plan review — fan six evaluation dimensions out in parallel, adversarially verify each Must-fix, then synthesize a verdict',
  whenToUse: 'When a plan file needs a go/no-go verdict before implementation begins — invoked by /plan-lifecycle:plan-review and by plan-implement at the start of Phase 1.',
  phases: [
    { title: 'Review', detail: 'one agent per evaluation dimension (structure, gates, code, interfaces, traceability, pre-landed), in parallel' },
    { title: 'Verify', detail: 'adversarially refute each Must-fix finding against actual repo state' },
    { title: 'Synthesize', detail: 'dedupe findings, drop refuted Must-fixes, assign a verdict' },
  ],
}

const FINDINGS_SCHEMA = {
  type: 'object',
  properties: {
    findings: {
      type: 'array',
      items: {
        type: 'object',
        properties: {
          priority: { type: 'string', enum: ['Must fix', 'Should fix', 'Informational'] },
          item: { type: 'string' },
          location: { type: 'string' },
        },
        required: ['priority', 'item', 'location'],
      },
    },
  },
  required: ['findings'],
}

const VERIFY_SCHEMA = {
  type: 'object',
  properties: {
    refuted: { type: 'boolean' },
    reason: { type: 'string' },
    revisedPriority: { type: 'string', enum: ['Must fix', 'Should fix', 'Informational', 'drop'] },
  },
  required: ['refuted', 'reason', 'revisedPriority'],
}

const SYNTH_SCHEMA = {
  type: 'object',
  properties: {
    verdict: {
      type: 'string',
      enum: ['Ready to implement', 'Needs fixes before implementation', 'Needs revision'],
    },
    findings: {
      type: 'array',
      items: {
        type: 'object',
        properties: {
          priority: { type: 'string', enum: ['Must fix', 'Should fix', 'Informational'] },
          item: { type: 'string' },
          location: { type: 'string' },
        },
        required: ['priority', 'item', 'location'],
      },
    },
    designConcerns: {
      type: 'array',
      items: {
        type: 'object',
        properties: {
          item: { type: 'string' },
          rationale: { type: 'string' },
          owner: { type: 'string' },
          resolutionPath: { type: 'string' },
          deferHorizon: { type: 'string', enum: ['next-session', 'next-plan', 'next-minor', 'next-major', 'open', ''] },
        },
        required: ['item', 'rationale', 'owner', 'resolutionPath', 'deferHorizon'],
      },
    },
  },
  required: ['verdict', 'findings', 'designConcerns'],
}

const MAX_REVIEW_TURNS = 15  // per-dimension review agent turn cap — bounds API retry stall (aecd3af)
const MAX_VERIFY_TURNS = 10  // per-finding verify agent turn cap — bounds API retry stall (aecd3af)

const planFile = args.planFile
const plan = args.plan

if (!planFile) {
  log('plan-review: planFile argument is absent — cannot locate plan; returning DISCOVER_ERROR')
  return { status: 'DISCOVER_ERROR', verdict: 'Needs revision', findings: [], designConcerns: [], plan }
}

// Every dimension agent is told to verify repository-state claims with real tools before
// flagging — the single most common source of false Must-fix findings. Fanning out many
// parallel dimension/verify agents that each bare-invoke `git bug` deadlocks the store: git-bug
// 0.10.1's read path blocks forever under concurrent unserialized access (no bounded retry can
// rescue a call that never returns), which is exactly why bare `git bug` from agents is
// policy-forbidden (.claude/scripts/references/gitbug-store-access-inventory.md). Route every
// git-bug lookup through the shared lock instead.
const VERIFY_PREAMBLE =
  `If any finding depends on repository state — a bug exists, a file/symbol is defined, a ` +
  `command succeeds — confirm it with the actual tool (Read, Grep) before flagging it. Do not assume; verify.\n` +
  `NEVER bare-invoke \`git bug\` — concurrent unserialized git-bug reads deadlock the shared store ` +
  `(this hangs the whole review). If you need to run a bare \`git bug <subcommand>\` yourself, wrap ONLY that ` +
  `command in the shared store lock:\n` +
  '  source "$(git rev-parse --show-toplevel)/.claude/scripts/lib/gitbug-store-lock.sh" && ' +
  'with_store_lock git bug <subcommand> …\n' +
  `To resolve a plan's git-bug identity/state, call .claude/scripts/plan-resolve.sh DIRECTLY and UNWRAPPED — ` +
  `e.g. \`/opt/homebrew/bin/bash .claude/scripts/plan-resolve.sh <plan-id>\`. This script and its siblings ` +
  `(plan-bug-enumerate.sh, plan-project.sh) already acquire the store lock internally. NEVER wrap one of ` +
  `these helper scripts in \`with_store_lock\` yourself — nesting a second with_store_lock around a script ` +
  `that already takes the lock is a self-deadlock (the outer lock never releases because it is waiting on ` +
  `the inner call, which is waiting on the outer lock) and does not resolve on its own; it will stall this ` +
  `dimension for the rest of its turn budget. with_store_lock is for a bare \`git bug\` subcommand ONLY, ` +
  `never for a script.\n\n`

const DIMENSIONS = [
  {
    key: 'structure',
    title: 'Structure + Rule consistency',
    prompt:
      `You are an independent plan reviewer. Assume nothing about conformance until verified. Do not edit any files.\n\n` +
      `Run \`git rev-parse --show-toplevel\` for ROOT. Read:\n` +
      `1. <ROOT>/.claude/skills/plan-create/SKILL.md — project-specific naming rules and conventions\n` +
      `2. <ROOT>/.claude/skills/plan-create/references/plan-template.md — exact required section structure\n` +
      `3. <ROOT>/README.md — the versioning scheme (PROJECT.md was absorbed into README.md)\n` +
      `4. ${planFile}\n\n` +
      `Check every required section below against the target plan. Mark each Present | Missing | Deviation (with note):\n` +
      `Version target (Release: header); Overview paragraph; Delivered vs. deferred table (domain-specific rows); ` +
      `Phases at a Glance table; Global Constraints; Architectural Notes (>=1 section); Phase 0 Housekeeping (conditional — only if the prior plan left trailing changes); ` +
      `each phase has Goal / Interfaces / Prerequisites / Steps / Checklist; second-to-last phase titled "Exports, Docs, CHANGELOG"; ` +
      `last phase titled "Commit & Tag"; annotated tag version matches the versioning scheme in README.md.\n` +
      `Also flag any naming or convention violations per the plan-create skill.\n\n` +
      `SCOPE BOUND: plan files under plans/ are generated projections rendered by plan-project.sh from the ` +
      `git-bug store, not hand-authored markdown — judge "Present" by whether the required CONTENT appears ` +
      `in reading order, not by whether a literal "## "-style heading precedes it. Do not open plan-project.sh, ` +
      `do not read other sibling plan files to infer the renderer's header convention, and do not fetch the ` +
      `plan's raw git-bug comment JSON to check for headers — none of that is necessary to judge content presence ` +
      `and it is out of scope for this dimension. If a section's content is present but you are unsure whether a ` +
      `missing heading is a genuine authoring gap or an artifact of the projection, rate it Should fix (never Must ` +
      `fix) and say so in one sentence; do not spend further tool calls resolving the ambiguity.`,
  },
  {
    key: 'gates',
    title: 'Phase gates + Exports phase',
    prompt:
      `You are an independent plan reviewer. Assume nothing about conformance until verified. Do not edit any files.\n\n` +
      `Run \`git rev-parse --show-toplevel\` for ROOT. Read:\n` +
      `1. <ROOT>/.claude/skills/plan-create/references/phase-gate.md — project-specific tool names for each gate category\n` +
      `2. ${planFile}\n\n` +
      `For every code-writing phase, verify the checklist has one item from EACH of the five gate categories ` +
      `(1 fast diagnostics, 2 full build, 3 format, 4 lint, 5 code-review), using the exact tool names from phase-gate.md. ` +
      `Phases touching only docs/markdown omit categories 1-2 but must include 3-5. Phase 0 (Housekeeping) is exempt entirely. ` +
      `Flag every phase missing any gate category.\n` +
      `Then verify the "Exports, Docs, CHANGELOG" phase checklist includes ALL of: all new public symbols have doc comments; ` +
      `key reference documents in CLAUDE.md's overview table updated to reflect current API; new skills created (skill-creator) with CLAUDE.md updated if needed; ` +
      `/meta:context-review run with all Must-fix items resolved; stale skill references removed from CLAUDE.md; ` +
      `CHANGELOG entries verified for all prior phases with missing entries added; any overall-progress tables in CHANGELOG.md updated; format/lint/code-review gate items. ` +
      `An item legitimately N/A for this plan (e.g. no Swift symbols) is acceptable if the plan says so — note it rather than flag it Must fix.`,
  },
  {
    key: 'code',
    title: 'Code examples',
    prompt:
      `You are an independent plan reviewer. Assume nothing about code quality until verified. Do not edit any files.\n\n` +
      `Run \`git rev-parse --show-toplevel\` for ROOT. Read:\n` +
      `1. <ROOT>/.claude/skills/coding-standards/SKILL.md — prohibited patterns and naming rules\n` +
      `2. ${planFile}\n\n` +
      `Apply to EVERY code block in the Architectural Notes and Steps sections: ` +
      `temporal comments (flag any comment referencing a phase/task/plan/issue number — those belong in prose, not code); ` +
      `compilability stubs (flag structural issues that would prevent compilation and suggest a compilable stub); ` +
      `identifier validity (flag identifiers using characters illegal in the target language and suggest an alternative); ` +
      `naming conventions (flag violations of the project naming rules); ` +
      `prohibited constructs (flag anything banned by coding-standards).`,
  },
  {
    key: 'interfaces',
    title: 'Interface consistency + Placeholder scan + Rich references',
    prompt:
      `You are an independent plan reviewer. Assume nothing about completeness until verified. Do not edit any files.\n\n` +
      `Read ${planFile}.\n\n` +
      `Placeholder scan — flag any step containing: "TBD", "TODO", "implement later", "fill in details"; ` +
      `"add appropriate error handling"/"add validation"/"handle edge cases" without showing code; ` +
      `"write tests for the above" without actual test code; "similar to Phase N" without repeating the code; ` +
      `or a reference to any type, protocol, function, or operator not defined in any phase of this plan (or already existing in the codebase — verify existence before flagging). Mark placeholder violations Must fix.\n` +
      `Interface consistency — for every phase with an Interfaces block: verify each "Consumes" entry names something produced by an earlier phase's "Produces" (or a verified pre-existing artifact); verify each "Produces" entry is created in that phase's Steps, not left to a future phase; flag any name mismatch. Mark interface mismatches Must fix.\n` +
      `Rich (code-based) references (advisory, Plan 3.4 D4) — flag any phase whose acceptance-criterion prose restates a property already checkable by an executable artifact (a \`law-verify\` case, a snapshot suite, or a \`Vision.md\` example function), recommending the code-based reference (the checklist's "Verified by" line) instead of the prose restatement. Mark these Should fix, never Must fix: the convention is a preference, not a gate, and prose stays valid where no executable form fits (see \`coding-standards\` -> \`references/context/01-ContextEngineering.md\` §18.5).`,
  },
  {
    key: 'traceability',
    title: 'Traceability',
    prompt:
      `You are an independent plan reviewer checking ONLY for a traceability section. Do not edit any files.\n\n` +
      `Read ${planFile}.\n\n` +
      `Check whether the plan includes a "Traceability" section (or inline table) that maps each stated goal / ` +
      `requirement to: (a) the phase(s) that address it, (b) at least one key task per phase, ` +
      `(c) how completion will be verified.\n` +
      `If the section is present and populated with at least one non-placeholder row: return an empty findings array (PASS).\n` +
      `If the section is absent, empty, or contains only placeholder rows (e.g. "..." or "<!-- ... -->"): ` +
      `return ONE Informational finding: {priority: "Informational", item: "Traceability section absent or not yet populated — add a ## Traceability table mapping each goal to phase(s), key tasks, and verification method", location: "Plan overview"}.\n` +
      `This dimension NEVER produces Must fix or Should fix findings. It is informational only.`,
  },
  {
    key: 'prelanded',
    title: 'Pre-landed deliverables',
    prompt:
      `You are an independent plan reviewer checking for pre-landed deliverables. Do not edit any files.\n\n` +
      `Run \`git rev-parse --show-toplevel\` for ROOT. Read:\n` +
      `1. ${planFile} — extract the proposed deliverables from the "Delivered vs. deferred" table and the Phases at a Glance table.\n` +
      `2. <ROOT>/plans/INDEX.md — read the full index of plans.\n\n` +
      `Cross-check each proposed deliverable against plans/INDEX.md. For every row whose status column is "complete" (a landed plan), read that plan file and check whether an equivalent deliverable was already shipped.\n` +
      `If an equivalent deliverable was landed in a prior complete plan: flag it as pre-landed (Must fix) and recommend removing it from scope or explicitly noting it as a targeted extension of the prior deliverable.\n` +
      `If no pre-landed deliverables are found: return an empty findings array (PASS).\n` +
      `Return findings as objects of {priority, item, location}. Pre-landed deliverables are Must fix; do not flag any other issues in this dimension.`,
  },
]

// Review: one agent per dimension. Barrier before the verify stage so identical Must-fix
// findings across dimensions are deduped once, not verified twice.
phase('Review')
log(`Reviewing plan ${plan} across ${DIMENSIONS.length} dimensions…`)
const reviews = await parallel(
  DIMENSIONS.map((d) => () =>
    agent(
      d.prompt +
        `\n\n${VERIFY_PREAMBLE}` +
        `Return findings as objects of {priority, item, location} (priority one of "Must fix", "Should fix", "Informational"); ` +
        `return an empty array if this dimension is clean.`,
      { schema: FINDINGS_SCHEMA, label: `review:${d.key}`, phase: 'Review', maxTurns: MAX_REVIEW_TURNS }
    ).then((r) => {
      if (!r) { log(`review:${d.key} (${d.title}) — no result`); return r }
      const must = r.findings.filter((f) => f.priority === 'Must fix').length
      const should = r.findings.filter((f) => f.priority === 'Should fix').length
      const info = r.findings.filter((f) => f.priority === 'Informational').length
      const parts = []
      if (must)   parts.push(`${must} Must fix`)
      if (should) parts.push(`${should} Should fix`)
      if (info)   parts.push(`${info} Informational`)
      log(`review:${d.key} (${d.title}) — ${parts.length ? parts.join(', ') : 'clean'}`)
      return r
    })
  )
)

const liveReviews = reviews.filter(Boolean)
log(`Review phase complete: ${liveReviews.length}/${DIMENSIONS.length} dimension agents returned results`)
if (liveReviews.length === 0) {
  log('All dimension agents returned null — returning AGENT_ERROR to avoid silent 0-byte output (aecd3af)')
  return { status: 'AGENT_ERROR', verdict: 'Needs revision', findings: [], designConcerns: [], plan, planFile }
}
const allFindings = liveReviews.flatMap((r) => r.findings)

// Dedupe Must-fix findings by (item + location) before the expensive verify pass.
const keyOf = (f) => `${f.item} ${f.location}`.toLowerCase()
const mustFix = []
const seenMust = new Set()
for (const f of allFindings) {
  if (f.priority !== 'Must fix') continue
  const k = keyOf(f)
  if (seenMust.has(k)) continue
  seenMust.add(k)
  mustFix.push(f)
}

// Verify: adversarially try to REFUTE each Must-fix against actual repo state. A Must-fix
// that survives stays; a refuted one is downgraded or dropped by the synthesizer.
phase('Verify')
const MAX_VERIFY_AGENTS = 12  // defensive cap — prevents stall on large finding sets (aecd3af)
if (mustFix.length > MAX_VERIFY_AGENTS) {
  log(`plan-review: ${mustFix.length} Must-fix findings; capping verify pass to first ${MAX_VERIFY_AGENTS} — re-run to verify remainder`)
}
const cappedMustFix = mustFix.slice(0, MAX_VERIFY_AGENTS)
log(`Adversarially verifying ${cappedMustFix.length} Must-fix finding${cappedMustFix.length === 1 ? '' : 's'}…`)
const verdicts = await parallel(
  cappedMustFix.map((f) => () =>
    agent(
      `You are adversarially verifying ONE "Must fix" finding from a plan review. Your default posture is skepticism: ` +
        `try to REFUTE it. Do not edit any files.\n\n` +
        `Run \`git rev-parse --show-toplevel\` for ROOT. The plan file is ${planFile}.\n\n` +
        `Finding: ${f.item}\nLocation: ${f.location}\n\n` +
        `${VERIFY_PREAMBLE}` +
        `Read the cited location in the plan and confirm every repository-state claim with the actual tool. ` +
        `Decide: is this finding real and correctly rated Must fix? Set refuted=true if it is false, already satisfied, or based on a mistaken assumption. ` +
        `Set revisedPriority to the correct priority ("Must fix" if it stands; "Should fix"/"Informational" if it is real but over-rated; "drop" if it is a false positive). ` +
        `Give a one-sentence reason grounded in what you verified.`,
      { schema: VERIFY_SCHEMA, label: `verify:${f.location}`.slice(0, 60), phase: 'Verify', maxTurns: MAX_VERIFY_TURNS }
    ).then((v) => {
      if (!v) { log(`verify: no result for "${f.item.slice(0, 60)}"`); return { finding: f, verdict: v } }
      const tag = v.refuted ? `REFUTED → ${v.revisedPriority}` : 'confirmed Must fix'
      log(`verify: ${tag} — "${f.item.slice(0, 70)}"`)
      return { finding: f, verdict: v }
    })
  )
)

// Apply the verify verdicts: refuted Must-fixes are re-priced (or dropped); everything else
// carries through untouched.
const verifyByKey = new Map()
for (const vr of verdicts.filter(Boolean)) verifyByKey.set(keyOf(vr.finding), vr.verdict)

const adjusted = []
for (const f of allFindings) {
  if (f.priority !== 'Must fix') {
    adjusted.push(f)
    continue
  }
  const v = verifyByKey.get(keyOf(f))
  if (!v || !v.refuted) {
    adjusted.push(f)
  } else if (v.revisedPriority !== 'drop') {
    adjusted.push({ ...f, priority: v.revisedPriority })
  }
  // refuted + drop → omitted entirely
}

// Synthesize: dedupe across dimensions, separate future-planning design concerns, verdict.
phase('Synthesize')
log(`Synthesizing ${adjusted.length} adjusted finding${adjusted.length === 1 ? '' : 's'}…`)
const synth = await agent(
  `You are synthesizing a plan review from per-dimension findings, already adjusted by an adversarial verify pass (JSON):\n` +
    `${JSON.stringify(adjusted, null, 2)}\n\n` +
    `Deduplicate findings that describe the same issue across dimensions (keep the highest-priority instance). Assign a verdict:\n` +
    `- "Needs revision" — structural problems that require plan-level redesign.\n` +
    `- "Needs fixes before implementation" — at least one Must fix OR Should fix remains, but no redesign is warranted.\n` +
    `- "Ready to implement" — NO Must-fix AND NO Should-fix findings remain (Informational findings do not block; a plan is ready only when every actionable finding is resolved).\n` +
    `Separately, extract any finding that is a structural concern which CANNOT be fixed by editing the current plan ` +
    `(a gap in the overall plan sequence, a design decision that will complicate future plans) into designConcerns ` +
    `as {item, rationale, owner, resolutionPath, deferHorizon} — these are observations for future planning, not Must-fix items for this plan; remove them from findings.\n` +
    `For each design concern, also supply:\n` +
    `- owner: who is responsible (person, role, or plan slug); empty string if genuinely unknown\n` +
    `- resolutionPath: how this gets fixed (prose, e.g. "file a follow-on plan for X"); empty string if unknown\n` +
    `- deferHorizon: one of next-session|next-plan|next-minor|next-major|open|'' (empty if unknown)\n` +
    `If any of these cannot be determined from the plan context, leave them as empty strings — the ` +
    `workflow will promote that concern to a Must-fix finding requiring author clarification.\n` +
    `Return {verdict, findings, designConcerns}, where findings is the consolidated recommendation table as {priority, item, location} objects.`,
  { schema: SYNTH_SCHEMA, label: 'synthesize' }
)

if (!synth) {
  log('plan-review: synthesize agent returned null — falling back to adjusted findings with heuristic verdict')
  const hasBlocking = adjusted.some((f) => f.priority === 'Must fix' || f.priority === 'Should fix')
  return {
    status: 'COMPLETE',
    verdict: hasBlocking ? 'Needs fixes before implementation' : 'Ready to implement',
    findings: adjusted,
    designConcerns: [],
    plan,
    planFile,
  }
}

// Actionability gate: promote any design concern with an empty owner, resolutionPath,
// or deferHorizon to a Must-fix finding. The synthesis agent sets these to empty strings
// when the plan context does not supply them, and the plan cannot proceed until the
// author resolves them.
const resolvedConcerns = []
const promotedFindings = [...synth.findings]
let promoted = false
for (const concern of synth.designConcerns) {
  if (concern.owner === '' || concern.resolutionPath === '' || concern.deferHorizon === '') {
    promotedFindings.push({
      priority: 'Must fix',
      item: `Design concern "${concern.item}" cannot be actionably filed — supply owner, resolution path, and defer horizon before this plan can proceed.`,
      location: 'plan-review: actionability gate',
    })
    promoted = true
  } else {
    resolvedConcerns.push(concern)
  }
}
const finalVerdict = promoted && synth.verdict === 'Ready to implement'
  ? 'Needs fixes before implementation'
  : synth.verdict

return {
  status: 'COMPLETE',
  verdict: finalVerdict,
  findings: promotedFindings,
  designConcerns: resolvedConcerns,
  plan,
  planFile,
}
