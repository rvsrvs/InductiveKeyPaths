# Design — Skill Improvement (self-improving meta-tooling)

> **Status:** design (brainstorm output; not yet a plan)  
> **Date:** 2026-07-31  
> **Author:** brainstorm session (slot3)  
> **Approach:** B — dedicated `skill-improvement/*` backlog + structured envelope  
> **Release kind (proposed):** Wave 1 patch or minor; Wave 2 minor (locked at plan-create)  
> **Product name:** always **skill-improvement** (never abbreviated to “SI” in user-facing prose or labels)

---

## Problem

Meta-tooling work (plan implementation, reviews, scripting, workflows) does not compound.
Agents re-author **near-duplicate tiny scripts** and one-off workflows, burn tokens, and
re-trigger permission prompts even when a stable, approved executable already exists or
could be parameterized once. Review skills already *detect* scriptability, graphy-ness, and
SDO gaps, but findings usually die in chat. Workflow shape efficiency is opaque: there is no
durable log of improvement signals for a later drain engine.

The demand side of Discovery Optimization already shipped (`0.3.18`: executable headers,
`.claude/scripts/INDEX.md`, prefer-approved, SDO on `script-review` / `workflow-review`).
The **supply side** of
`docs/specs/2026-07-29-session-script-mining-design.md` (land mining, `do/*` backlog,
session-mode extract, promotion plans) was deferred. This design **generalizes and
supersedes that supply side** under the product name **skill-improvement**.

### Motivating pain class

During `plan-implement` / phase work, models invent small one-off shell snippets for the same
tasks repeatedly. Each variant is a new allow-list prompt and a new token spend. Capture must
retain those attempts so a later **skill-improvement drain plan** can cluster, promote, test,
and index them.

---

## Goal

A closed, gated loop:

1. **Capture** improvement signals at **land-time** and **review-time** (no continuous hooks).
2. **Queue** them as git-bug `kind:bug` items labeled `skill-improvement/*` with a versioned
   envelope in the body.
3. **Drain** only via a tested plan (`plan-create` → `plan-implement` → PR → maintainer merge),
   driven by `/skill-improve`.

Mutation of `.claude/` product code never happens at capture time. Autonomy later means
auto-authoring or auto-running drain plans — **not** auto-merge.

### Non-goals (v1 / Waves 1–2)

- Continuous `PostToolUse` / ndjson telemetry.
- Auto-merge or silent skill-body rewrite outside a plan.
- Dual-maintaining legacy `do/*` labels alongside `skill-improvement/*`.
- Product-skill validation-gated optimize (SkillOpt track:
  `docs/specs/2026-07-23-validation-gated-skill-optimize-design.md`) — remains separate.
- Full workflow runtime cost dashboards (token/step metrics) — transcript + review signals only.

### Future expansion (must not be forgotten)

| Expansion | Notes |
|---|---|
| **Swift `code-review` capture** | Eventually a first-class capture endpoint: map recurring code-review dimensions and findings into the same envelope + `skill-improvement/*` backlog (likely `review` / `shape` / `waste`, element often `standards` or `skill` for coding-standards). **Deferred** from Waves 1–2 (meta-tooling only) but **required** in the long-term product shape. |
| L1–L2 autonomy | Auto-`draft-plan` on threshold; unattended `plan-implement` of drain plans in a worktree; still no auto-merge unless a later explicit decision. |
| Workflow run metrics | If the harness exposes structured run costs, feed `shape` / `waste` signals. |
| SkillOpt unification | Optional later merge of product-skill optimize rewards into the same backlog with distinct signals — not assumed. |

---

## Locked decisions (brainstorm Q&A)

| # | Decision | Choice |
|---|---|---|
| D1 | Framing | Generalized **skill-improvement** system; session-script mining is one signal class |
| D2 | Authority | Detect + queue only; mutate only via tested plans → PR → maintainer merge |
| D3 | Capture points | **Land-time + review-time** dual capture; no continuous hooks |
| D4 | v1 skill families | **Meta-tooling only** (`plan-*`, `skill-*`, `script-*`, `workflow-*`, coding-standards touchpoints) |
| D5 | Backlog model | Approach **B**: `skill-improvement/*` labels + structured envelope (not extending `do/*`) |
| D6 | Naming | Product and labels use full **skill-improvement**; drain skill is `/skill-improve` |
| D7 | Rollout | **Two waves**: capture+backlog first; drain engine second |
| D8 | Swift code-review | Deferred capture endpoint; documented as future expansion |
| D9 | Supersession | Mining-design **supply side** / `do/*` replaced by this design; **demand side** remains |
| D10 | Author/review gate | **Every** `/skill-creator` and `/skill-review` invocation evaluates the target skill for **skill-improvement fit** (mandatory step, not optional); fit failures are fix-in-session where cheap, else filed via the capture library |

---

## Relationship to existing machinery

| Artifact | Relationship |
|---|---|
| DO demand side (`0.3.18`, INDEX, headers, prefer-approved) | **Keep** — discovery surface for promoted executables |
| Mining design supply side (`do/*`, land mining, session-mode) | **Superseded** by skill-improvement capture + drain (see supersession below) |
| `learning-capture` / `.claude/learnings.md` | **Orthogonal** human one-liners; drain may escalate a cluster into a learning/hard rule |
| `plan-stop-triage` | May **feed** skill-improvement when STOP is tooling-shaped (co-label or linked bug; open question) |
| `script-extract` / `workflow-promote` | Drain **reuses** them; Wave 2 adds **session-mode** front-end to `script-extract` |
| `skill-review` / `script-review` / `workflow-review` | **Capture endpoints** (file envelopes; still print human verdicts) |
| `skill-creator` + `skill-review` | **Mandatory skill-improvement fit evaluation** on every invocation (D10) — author-time prevention + review-time capture |
| SkillOpt / skill-optimize design | **Out of scope** for Waves 1–2 |

### Supersession map (legacy `do/*` → skill-improvement)

| Legacy (mining design) | skill-improvement |
|---|---|
| `do/candidate` | `skill-improvement/candidate` |
| `do/review` | `skill-improvement/review` |
| `do/script` / `do/workflow` / `do/skill` | `skill-improvement/script` / `workflow` / `skill` |
| `do/discovery-miss` | `skill-improvement/discovery-miss` |
| (new) | `skill-improvement/waste`, `shape`, `standards`, `high-churn` |

The mining design doc should be read as: demand side authoritative; supply side historical,
replaced by this spec.

---

## Architecture

```text
┌ CAPTURE (never mutates .claude/ product code) ─────────────────────────────┐
│  Land-time:  transcript + orphan .sh + one-off Workflow mining              │
│              + landed-delta DO re-audit                                       │
│  Review-time: skill-review / script-review / workflow-review (+ plan STOP)  │
│  Emit: skill-improvement:v1 envelope → git-bug under one flock              │
└──────────────────────────────────┬──────────────────────────────────────────┘
                                   ▼
┌ BACKLOG — kind:bug + skill-improvement/* + envelope body ───────────────────┐
│  Axes: signal × element (+ optional flags); dedup by signature              │
└──────────────────────────────────┬──────────────────────────────────────────┘
                                   ▼
┌ DRAIN — only place code mutates ────────────────────────────────────────────┐
│  /skill-improve → recurring plan template → transforms → test → close       │
│  PR → maintainer merge (no auto-merge)                                      │
└─────────────────────────────────────────────────────────────────────────────┘
```

---

## Label model

Composable labels on ordinary `kind:bug` issues. Each bug carries **one signal** + **one
element**, plus optional flags. Not part of `plan-labels.sh` plan-tracking grammar; a dedicated
emit/validate helper owns the vocabulary.

| Axis | Labels | Meaning |
|---|---|---|
| **Signal** | `skill-improvement/candidate` | New stable executable/procedure to promote |
| | `skill-improvement/review` | Existing element below discoverability/quality bar |
| | `skill-improvement/waste` | Repeated near-duplicate ad-hoc work (tiny scripts, re-prompts) |
| | `skill-improvement/shape` | Graphy / scriptability / route-discipline transform needed |
| **Element** | `skill-improvement/script` | Bash/mechanism executable |
| | `skill-improvement/workflow` | Named or one-off workflow |
| | `skill-improvement/skill` | Skill package / `SKILL.md` |
| | `skill-improvement/standards` | coding-standards / CLAUDE.md / AGENTS.md / policy |
| **Flags** | `skill-improvement/discovery-miss` | Duplicates an `INDEX.md` entry (fix DO, do not mint duplicate) |
| | `skill-improvement/high-churn` | Signature seen ≥ N times in capture window (default N set in plan) |

**Intake query:** all open bugs with any `skill-improvement/*` label.

**Priority:** optional `priority:high|med|low` (reuse existing triage labels) for sort.

---

## Envelope schema (`skill-improvement:v1`)

Fixed markdown fence in the bug body (no separate JSON store; project encoding is labels +
comments only).

```markdown
<!-- skill-improvement:v1 -->
signal: candidate|review|waste|shape
element: script|workflow|skill|standards
signature: <stable-hash-or-slug>
source: land|skill-review|script-review|workflow-review|plan-stop|manual
source_ref: <plan-label|skill-name|workflow-name|path>
evidence:
  - kind: transcript|fs|review-finding|handoff
    ref: <path-or-session-id-or-excerpt-hash>
index_match: <path-or-none>
suggested_transform: promote-script|improve-do|script-extract|workflow-promote|standards-edit|none
priority: high|med|low
<!-- /skill-improvement -->

## Summary
…

## Evidence
…
```

### Dedup / termination

1. Before file: search open bugs for the same `signature` (and/or element path for `review`).
2. If open match: **do not file** a new bug (v1 minimum; optional later: append evidence comment).
3. Drain plan closes bugs with a link to landed path / PR / version.
4. Landed-delta DO re-audit remains delta-scoped + open-bug dedup + optional last-audited marker.

---

## Capture endpoints

### Shared library

Mechanism home (names locked in plan), e.g.:

- `.claude/scripts/skill-improvement-capture.sh`
- `.claude/scripts/lib/skill-improvement-envelope.sh` (or co-located under a skill)

Responsibilities: emit/validate labels, build envelope, dedup, file under `with_store_lock`,
`--dry-run`. Review skills and land path call this library only — no ad-hoc `git bug` from prose.

### Land-time

**Where:** plan-final land path (`land-branch` / related) + manual  
`skill-improvement-capture.sh land [--since <marker>]`.

**Inputs:** session transcripts since last sweep marker; filesystem sweep for throwaway `.sh`;
plan landed-delta for DO re-audit.

**Detectors** (decision functions; bats + `route-verify`):

| Detector | Emits |
|---|---|
| Ad-hoc shell / one-liner clusters | `waste` or `candidate` + `script` |
| INDEX match | same + `discovery-miss` |
| One-off / inline Workflow not registered | `candidate` + `workflow` |
| Named workflow invocation only | nothing |
| Below-bar header/meta/description on landed delta | `review` + element |
| High repeat count | `high-churn`; bump priority |

**Rules:** detect+queue only; exact dups collapse in-sweep; **near-dup clustering** is the drain
plan’s job; no continuous hooks.

### Author/review gate — skill-improvement fit (D10)

**Invariant:** no skill is authored or reviewed without an explicit **skill-improvement fit**
pass. This is the prevention half of the loop (create well-shaped skills; review them for
capture-ready signals), complementary to land-time mining.

Repo skill names: **`skill-creator`** (create/update) and **`skill-review`** (audit). User-facing
`/skill-create` maps to `skill-creator`.

#### What “fit” means

A single criteria reference (owned by skill-improvement, cited by both skills), covering:

| Check | Pass means |
|---|---|
| **Mechanism vs judgment** | Repeatable steps live in `scripts/` (or a brew CLI); prose is not re-implementing mechanism |
| **Capture readiness** | If the skill is a meta-tooling review/orchestrator, it either *is* a capture endpoint or documents why not; if it produces transform recommendations, they map to `skill-improvement` signals |
| **Discovery** | WHEN-only `description:`; shared executables it relies on are INDEX-preferable (not ad-hoc one-liners baked into prose) |
| **Transform posture** | Graphy skills are candidate for `workflow-promote`; scriptable runs for `script-extract` — fit evaluation *states* the recommendation even when not transforming in-session |
| **No silent self-edit** | Skill does not claim to auto-rewrite itself outside the drain plan / PR gate |
| **Future code-review note** | N/A for most skills; product/Swift review skills note deferred capture until that expansion lands |

Fit is **not** “must emit bugs every run.” It is “structured so the skill-improvement system can
see and improve it,” plus filing when review finds actionable gaps.

#### `skill-creator` (every create/update)

After the existing Validate checklist (Step 5), **before finalising**:

1. Run the skill-improvement fit checklist against the draft skill.
2. Fix fit failures in-session when cheap (extract a stub script path, sharpen description,
   add a capture call-site note for review skills).
3. Record a one-line **Fit: pass | pass-with-notes | fail-fixed** in the creation report.
4. If a fit gap is real but out of scope for this edit, file via the capture library
   (`review`/`shape`/`candidate` + `skill`) rather than shipping silently unfit.

Wave 1 delivers the checklist as a reference (and ideally a small advisory script); wiring
into `skill-creator` prose is a Wave 1 acceptance item.

#### `skill-review` (every review — fast and deep)

**Always** includes a **Skill-improvement fit** dimension (fast single-agent pass *and* deep
workflow):

1. Apply the same fit criteria reference.
2. Emit the fit verdict in the recommendation table (always visible to the human).
3. **File** via capture library when the dimension finds actionable gaps:
   - Fast (commit gate): Must-fix fit gaps + transform recommendations (scriptability /
     graphy / SDO) — same noise bar as other dimensions.
   - Deep: may file Should-fix fit gaps that map cleanly to a signal.
4. Fit evaluation runs for **every** reviewed skill, not only meta-tooling families. Filing
   remains signal-mapped; product skills may get `review`/`shape` on the skill package itself
   without enabling Swift `code-review` capture (still deferred).

This elevates skill-review from “optional capture when we remember” to **mandatory fit
evaluation + disciplined filing**.

### Review-time capture (other endpoints)

| Review | Typical labels |
|---|---|
| `skill-review` | `shape`+`skill` or `review`+`skill` (after mandatory fit dimension) |
| `script-review` | `review`+`script` or `candidate`+`script` |
| `workflow-review` | `review`+`workflow` or `shape`+`workflow` |
| `plan-stop-triage` (tooling-shaped STOP) | feed or linked `waste`/`shape` |

**Discipline:** still print human verdicts; file via library; do not file findings fixed in-session;
fast `skill-review` (commit gate): **Must-fix + transform recommendations only**; deep mode may
file broader.

**Finding → signal map (v1):**

| Finding class | Signal | suggested_transform |
|---|---|---|
| SCRIPTABILITY / extract | `shape` | `script-extract` |
| Graphy / promote | `shape` | `workflow-promote` |
| SDO / weak description or header | `review` | `improve-do` |
| Skill-improvement fit failure (author/review) | `review` or `shape` | per check |
| Repeated ad-hoc pattern | `waste` | `promote-script` |
| Missing shared executable | `candidate` | `promote-script` |

### Not capture endpoints in Waves 1–2

- Every mid-plan phase commit  
- **Swift `code-review`** (deferred — see Future expansion)  
- `learning-capture` (stays human-driven)  
- Background mining without land/review  

---

## Drain: `/skill-improve` + recurring plan

### `/skill-improve` modes (Wave 2; status in Wave 1)

| Mode | Behavior |
|---|---|
| `status` (default) | Backlog summary by signal×element; discovery-miss count; heuristic “open drain plan?” |
| `draft-plan` | `plan-create` from skill-improvement template with intake snapshot (human reviews plan) |

Not in v1: unattended implement without a plan; auto-merge.

### Autonomy ladder (document; implement later)

| Level | Behavior |
|---|---|
| L0 (Waves 1–2) | Capture + manual status + human starts drain plan |
| L1 | Auto-suggest or auto-`draft-plan` on threshold |
| L2 | Unattended `plan-implement` on drain plans (still no auto-merge) |
| L3 | Narrow auto-merge (out of character today) |

### Recurring plan template phases

| Phase | Work | Mutates product code? |
|---|---|---|
| 0 Housekeeping | Preflight; INDEX green | no |
| 1 Intake | List open bugs; freeze batch manifest | no |
| 2 Cluster | Near-dup collapse; false-positive close | bugs only |
| 3 Transform | promote-script / improve-do / script-extract / workflow-promote / standards-edit | **yes** |
| 4 Verify | Matching reviews; bats; route-verify; INDEX `--check` | tests |
| 5 Close loop | Allow-list; INDEX regen; close bugs with links; advisory callsite notes | allow-list + INDEX + bugs |
| 6 Land | Standard land → merge-ready PR → maintainer merge | PR only |

### Transform routing

| Labels / envelope | Primary action |
|---|---|
| `candidate`/`waste` + `script`, not discovery-miss | Session-mode promote → parameterized script + header |
| + `discovery-miss` | Fix discoverability; do not mint duplicate if INDEX valid |
| `review` + element | Improve description / header / `meta` |
| `shape` + `skill` | `script-extract` or `workflow-promote` per decision-signals |
| `shape`/`candidate` + `workflow` | Higher judgment bar; may stay queued or `workflow-create` |
| `standards` | Bounded policy/docs edit + standards review |

### Session-mode `script-extract` (Wave 2)

Second front-end onto the shared tail: write parameterized bash-5 script → route by ownership →
`script-review`. Prose-mode unchanged. Absorbs the deferred mining-design session-mode.

---

## Rollout (2-wave)

### Wave 1 — Bootstrap capture + backlog

- Label vocabulary + envelope parse/validate  
- Capture library + flock discipline  
- Land-time mining (transcript + fs + discovery-miss + delta re-audit)  
- **Skill-improvement fit criteria reference** + wiring into **`skill-creator` and `skill-review`**
  (mandatory on every invocation; D10)  
- Review-time filing hooks (skill-review fit dimension; script/workflow-review as designed)  
- `/skill-improve status`  
- Tests: bats + route-verify for detectors; fit-checklist fixture for pass/fail cases  
- Docs: supersession of mining supply / `do/*`; **Future expansion: Swift code-review**  

**Standalone value:** backlog fills; new/edited skills are born fit-checked; humans can promote
manually from durable bugs.

### Wave 2 — Drain engine

- Recurring plan template  
- `/skill-improve draft-plan`  
- `script-extract` session-mode  
- Close-loop (allow-list, INDEX, bug close)  
- Dogfood: one real waste cluster → promoted script → bugs closed  

**Standalone value:** closed loop under PR gates.

### Dogfood

First implementation that reaches Wave 2 runs one real capture over recent sessions (including
tiny-script waste) and one drain promoting at least one parameterized script.

---

## Acceptance criteria (draft)

### Wave 1

1. Envelope round-trip: validate → file → parse recovers required fields *(bats)*.  
2. Dedup: second capture with same `signature` while open files zero new bugs *(bats)*.  
3. Land mining fixture: exact-dup commands → one bug; INDEX match → `discovery-miss`.  
4. Review fixture: scriptability → `shape`+`skill` + `script-extract` hint; weak header →
   `review`+`script`.  
5. Capture never mutates tracked `.claude` product files beyond git-bug refs.  
6. `/skill-improve status` lists open bugs by signal×element.  
7. Design + plan prose document **Swift code-review as deferred expansion**.  
8. **`skill-creator` SKILL.md** includes a mandatory skill-improvement fit step (checklist or
   script) before finalise; omission is a skill-review Must-fix on `skill-creator` itself.  
9. **`skill-review` criteria** include a Skill-improvement fit dimension applied in **both**
   fast and deep modes; fixture skill with a deliberate fit failure produces a table row and
   (when Must-fix) a filed envelope.  

### Wave 2

1. Near-dup cluster → one parameterized bash-5 script with header; `script-review` green; on
   INDEX after close.  
2. Source bugs closed with link to path/PR.  
3. Discovery-miss batch does not create a duplicate script when INDEX entry is valid.  
4. Template instantiable via `/skill-improve draft-plan` / `plan-create`.  

---

## Risks & mitigations

| Risk | Mitigation |
|---|---|
| Transcript location/format differs by harness (Claude vs Grok) | Abstract command-stream provider; fixture-first; graceful no-op if missing |
| Review filing noise | Fast mode Must-fix+transform only; signature dedup; high-churn threshold |
| git-bug contention | Single flock; prefer best-effort land capture + report (open question) |
| Namespace confusion with old `do/*` docs | Explicit supersession; no dual write |
| Scope creep into product Swift | Waves 1–2 meta-only; code-review named only as future expansion |

---

## External research (context)

Industry patterns for self-improving agent skills converge on **capture → score → propose →
gate → write-back**, not weight training:

- Per-skill `learnings.md` wrap-ups (cheap; weak for permission churn / script promotion).  
- Trajectory mining → skill synthesis (Hermes-style / Claude Code feature requests).  
- Validation-gated skill optimization (SkillOpt; matches this repo’s separate product-skill
  design).  
- Experience-replay skill libraries (academic; overkill here).  

**What transfers:** separate detect from promote; structured backlog; dedup; PR gates on mutation.  
**What does not:** silent self-edit; continuous tool telemetry as the primary detector.

---

## Open questions (plan-create, not design blockers)

1. Exact land hook: pre-PR on feature branch vs post-merge bot vs both.  
2. Sweep marker storage (`.git/` file vs bug comment vs ref); multi-worktree safety.  
3. Transcript discovery for non-Claude harnesses.  
4. Land capture **blocking** vs **best-effort** (recommend best-effort + report).  
5. Default `high-churn` N and status threshold K for “open a drain plan”.  
6. Allow-list file discipline (`settings.json` vs local) — inherit mining open question.  
7. `plan-stop-triage`: co-label in-place vs linked second bug.  

---

## Handoff

Terminal state of brainstorming: after maintainer review of this spec, invoke **`plan-create`**
for **Wave 1** (capture + backlog + `/skill-improve status`), with Wave 2 either as later phases
of the same plan (hard gate) or a follow-on plan that depends on Wave 1 landing.

Do not implement capture or drain until a plan exists and is reviewed.
