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

- Continuous `PostToolUse` / ndjson telemetry **as the primary detector** (deliberate; see R8).
- Auto-merge or silent skill-body rewrite outside a plan.
- Dual-maintaining legacy `do/*` labels alongside `skill-improvement/*`.
- Product-skill validation-gated optimize (SkillOpt track:
  `docs/specs/2026-07-23-validation-gated-skill-optimize-design.md`) — remains separate as a
  *track*, but drain plans still run a lighter **evaluate-after-amend** (R5).
- Full workflow runtime cost dashboards (token/step metrics) — transcript + review + outcome
  fields only in Waves 1–2.
- Weight training / DSPy-style program optimization for meta-tooling skills.

### Future expansion (must not be forgotten)

| Expansion | Notes |
|---|---|
| **Swift `code-review` capture** | Eventually a first-class capture endpoint: map recurring code-review dimensions and findings into the same envelope + `skill-improvement/*` backlog (likely `review` / `shape` / `waste`, element often `standards` or `skill` for coding-standards). **Deferred** from Waves 1–2 (meta-tooling only) but **required** in the long-term product shape. |
| L1–L2 autonomy | Auto-`draft-plan` on threshold; unattended `plan-implement` of drain plans in a worktree; still no auto-merge unless a later explicit decision. Threshold **nudge** (R7) is the L0→L1 bridge. |
| Workflow run metrics | If the harness exposes structured run costs, feed `shape` / `waste` signals. |
| SkillOpt unification | Optional later merge of product-skill optimize rewards into the same backlog with distinct signals — not assumed. |
| **Continuous outcome hooks (R8)** | Optional later `PreToolUse`/`PostToolUse` skill outcome JSONL if land-time transcript mining proves blind; never replaces land/review capture as the only queue writer without a new design decision. |
| **Tooling-wiki research corpus** | Accumulated per-skill research pages become a queryable prior for later drains (`wiki-query` before re-researching the same skill). |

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
| D11 | Research-on-improve | Before transforming a skill (or skill-owned script/workflow cluster) in a drain plan, **web-research that particular skill’s problem space** for external patterns; **ingest** durable findings into the **Tooling** wiki via `wiki-ingest` (or the forest Tooling vault once federation lands). Applies to the bootstrap plan and every future skill-improvement drain plan |
| D12 | Prior-art account | Design permanently carries a prior-art map; adopted external ideas are R1–R8 (below). Continuous hooks stay non-primary detectors; outcome fields, success mining, evaluate-after-amend, feedback, and threshold nudges are in-scope |
| D13 | Standing skill bar | **Every skill is evaluated on four attributes: usability, discoverability, improvability, and token efficiency** — at **creation**, **review**, and **during use**. Design skills to hold that bar continuously. *Ceteris paribus* prefer concise, specific skills; the four attributes can trade off and judgment records the trade. |

---

## Standing skill bar (D13)

All project skills are designed and kept under **four** standing attributes:

| Attribute | Means |
|---|---|
| **Usability** | Solves a real, recurring job; mechanism vs judgment split correctly; agent can follow it to a good outcome |
| **Discoverability** | WHEN-only `description:` (SDO); agents find it when appropriate and not when not; shared executables it depends on are INDEX-preferable |
| **Improvability** | Capture-ready signals; extract/promote posture clear; no silent self-edit; gaps can enter the `skill-improvement/*` backlog |
| **Token efficiency** | Concise and specific: progressive disclosure, references over body bloat, scripts for repetition; load cost justified by the job |

**Preference (ceteris paribus):** prefer skills that are **concise and specific** *and* usable, discoverable, and improvable. Recognize that the four attributes **trade off** — e.g. more prose can raise usability for hard judgment at the cost of tokens; more capture hooks can raise improvability at the cost of ceremony. Create/review/drain must **name the trade**, not pretend all four max out at once.

**Evaluate at every lifecycle point:**

| When | Who / what | Bar |
|---|---|---|
| **Creation** | `skill-creator` | Draft fails finalise until all **four** attributes are assessed (fit checklist includes all four; note any tradeoffs) |
| **Review** | `skill-review` (fast and deep) | Mandatory dimension: all four attributes; file envelopes on actionable gaps |
| **During use** | Land capture, plan-stop, feedback, outcomes | Runtime evidence (waste, discovery-miss, stop, user-bad, token bloat) updates the backlog so the bar can be restored via drain |

The skill-improvement system exists to **keep this bar**, not only to promote scripts. New skills are born on the bar; old skills are returned to it.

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
| `wiki-query` / `wiki-ingest` / Tooling wiki | **D11 research corpus** — local prior then web research; durable notes in Tooling; plan-create must schedule Phase 2.5 |
| SkillOpt / skill-optimize design | **Separate product-skill track**; meta-tooling uses lighter evaluate-after-amend (R5) |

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
source: land|skill-review|script-review|workflow-review|plan-stop|manual|feedback
source_ref: <plan-label|skill-name|workflow-name|path>
outcome: success|stop|review-fail|user-bad|unknown
evidence:
  - kind: transcript|fs|review-finding|handoff|user-feedback
    ref: <path-or-session-id-or-excerpt-hash>
index_match: <path-or-none>
suggested_transform: promote-script|improve-do|script-extract|workflow-promote|standards-edit|none
priority: high|med|low
research_wiki: <Tooling wiki page path or none>
<!-- /skill-improvement -->

## Summary
…

## Evidence
…
```

| Field | Rules |
|---|---|
| `signature` | Stable id for dedup: hash of normalized command skeleton / element path / finding key. Same signature + open bug → **do not file again** (v1 minimum: skip-if-open). |
| `source` | Where capture ran; required. Includes `feedback` for human ratings (R6). |
| `outcome` | **R2.** Known result when available (`success`, `stop`, `review-fail`, `user-bad`); else `unknown`. Enables observe-beyond-artifacts without continuous hooks. |
| `suggested_transform` | Advisory only; drain plan may override with justification. |
| `priority` | May mirror `priority:high\|med\|low` labels for sort. |
| `research_wiki` | Filled by drain after D11 ingest; empty at capture. |

### Dedup / termination

1. Before file: search open bugs for the same `signature` (and/or element path for `review`).
2. If open match: **do not file** a new bug (v1 minimum; optional later: append evidence comment).
3. Drain plan closes bugs with a link to landed path / PR / version (and `research_wiki` when set).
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
| **Success-pattern mining (R3)** — same skeleton appeared in a **green** phase / successful path ≥ N times | `candidate` + `script` (or `workflow`), `outcome: success` — not only failures |
| INDEX match | same + `discovery-miss` |
| One-off / inline Workflow not registered | `candidate` + `workflow` |
| Named workflow invocation only | nothing |
| Below-bar header/meta/description on landed delta | `review` + element |
| High repeat count | `high-churn`; bump priority |
| plan-stop / review-fail when tooling-shaped | envelope with `outcome: stop` or `review-fail` |

**Rules:** detect+queue only; exact dups collapse in-sweep; **near-dup clustering** is the drain
plan’s job; no continuous hooks as primary detector. Mine **success and failure** (ExpeL lesson).

### Author/review gate — skill-improvement fit (D10)

**Invariant:** no skill is authored or reviewed without an explicit **skill-improvement fit**
pass. This is the prevention half of the loop (create well-shaped skills; review them for
capture-ready signals), complementary to land-time mining.

Repo skill names: **`skill-creator`** (create/update) and **`skill-review`** (audit). User-facing
`/skill-create` maps to `skill-creator`.

#### What “fit” means

Fit is the operational check for the **standing skill bar (D13)** — usability, discoverability,
improvability, **token efficiency** — at create and review. A single criteria reference (owned by
skill-improvement, cited by both skills) covers:

| Check | Bar attribute | Pass means |
|---|---|---|
| **Mechanism vs judgment** | Usability | Repeatable steps live in `scripts/` (or a brew CLI); prose is not re-implementing mechanism |
| **Job clarity / non-vacuity** | Usability | Skill has a crisp recurring job; not a one-off note disguised as a skill |
| **Discovery (SDO + INDEX)** | Discoverability | WHEN-only `description:`; shared executables it relies on are INDEX-preferable |
| **Capture readiness** | Improvability | Meta review/orchestrators are capture endpoints or document why not; transform recommendations map to `skill-improvement` signals |
| **Transform posture** | Improvability | Graphy → `workflow-promote`; scriptable runs → `script-extract` — stated even when not transforming in-session |
| **No silent self-edit** | Improvability | Does not claim to auto-rewrite itself outside the drain plan / PR gate |
| **Concision / progressive disclosure** | Token efficiency | Body lean; detail in `references/`; no redundant examples when the interface is clear; scripts for repeated mechanism |
| **Specificity over sprawl** | Token efficiency | One job per skill where possible; avoid kitchen-sink skills that load unused context |
| **Future code-review note** | Improvability | Product/Swift review skills note deferred capture until that expansion lands |

Fit is **not** “must emit bugs every run.” It is “on the D13 bar (with named tradeoffs where needed),
and structured so gaps can re-enter the backlog,” plus filing when review finds actionable gaps.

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
| `status` (default) | Backlog summary by signal×element; discovery-miss count; outcome mix; heuristic “open drain plan?”; **threshold nudge copy** when days/bugs since last drain exceed K (R7) |
| `draft-plan` | `plan-create` from skill-improvement template with intake snapshot (human reviews plan) |
| `feedback` (Wave 2+) | Human rating path: `/skill-improve feedback <skill> good\|bad [notes]` → envelope `source: feedback`, `outcome: user-bad` or success note (R6) |

Not in v1: unattended implement without a plan; auto-merge.

### Autonomy ladder (document; implement later)

| Level | Behavior |
|---|---|
| L0 (Waves 1–2) | Capture + manual status + human starts drain plan; status prints threshold nudge (R7) |
| L1 | Auto-suggest or auto-`draft-plan` on threshold (SessionStart or status only — no auto-merge) |
| L2 | Unattended `plan-implement` on drain plans (still no auto-merge) |
| L3 | Narrow auto-merge (out of character today) |

### Recurring plan template phases

| Phase | Work | Mutates product code? |
|---|---|---|
| 0 Housekeeping | Preflight; INDEX green | no |
| 1 Intake | List open bugs; freeze batch manifest | no |
| 2 Cluster | Near-dup collapse; success+failure merge; false-positive close; **reflection** summary per cluster (ExpeL/Generative-Agents-style) | bugs only |
| **2.5 Research (D11)** | For each cluster that touches a **skill** (or skill-owned element): (1) `wiki-query` Tooling wiki for prior research on that skill; (2) **web research** scoped to *that skill’s problem* (not generic “agents”); (3) **`wiki-ingest`** durable notes into **Tooling** (namespace or federated Tooling vault); (4) stamp `research_wiki` on batch bugs / plan notes; (5) adopt only ideas that pass project gates (PR, bash-5, no silent self-edit) | wiki + bug fields only |
| 3 Transform | **R4:** note pre-image (git path@rev or explicit backup note) before edit; then promote-script / improve-do / script-extract / workflow-promote / standards-edit | **yes** |
| 4 Verify + **Evaluate (R5)** | Matching reviews; bats; route-verify; INDEX `--check`; **plus** evaluate-after-amend: re-run skill-improvement fit / SDO on touched skills; for discovery-miss clusters assert prefer-approved path exists; for skill prose, require fit pass (or explicit waiver). Fail → fix or rollback to pre-image — “tests green” alone is not enough for skill body edits | tests + fit |
| 5 Close loop | Allow-list; INDEX regen; close bugs with links + `research_wiki`; advisory callsite notes | allow-list + INDEX + bugs |
| 6 Land | Standard land → merge-ready PR → maintainer merge | PR only |

Phase **2.5 is mandatory** whenever the batch includes `element: skill` or a transform that edits a
`SKILL.md`. For pure shared-script clusters with no skill owner, web research is **Should**
(search for existing CLIs/patterns) but Tooling-wiki ingest is still required if non-trivial
external pattern is adopted.

### Research-on-improve (D11) — detailed contract

**When:** every skill-improvement **drain** (Wave 2 template) and the **bootstrap implementation
plan** when it first touches a real skill (dogfood). Future drain plans copy this phase verbatim
from the template — it is not a one-off.

**Per skill (or skill-owned cluster):**

1. **Local first** — `wiki-query` (Tooling) for existing pages on this skill / problem class.  
2. **Web research** — targeted queries (skill name + task class + “best practices”, known papers,
   Claude/Cursor skill patterns, library docs). Not a generic self-improvement survey each time.  
3. **Ingest** — `wiki-ingest` into **Tooling** wiki (today: project `wiki/` Tooling namespace; after
   federation: Tooling vault). Page type per `wiki-standards` (typically `Content` / research note
   with sources, date, and “implications for InductiveKeyPath skill X”).  
4. **Apply with gate** — external ideas become transforms only if they respect D2 (PR-gated),
   scripting policy, and fit criteria. NIH is avoided by **search + record**; adoption stays
   judgment + plan.  
5. **Trace** — envelope `research_wiki` + drain plan phase notes link the wiki page and the bugs
   closed.

**Bootstrap plan obligation:** the Wave 1/2 implementation plan itself must run D11 when improving
`skill-creator`, `skill-review`, capture helpers, or any dogfood skill — research is part of
*implementing skill-improvement*, not only later drains.

### Transform routing

| Labels / envelope | Primary action |
|---|---|
| `candidate`/`waste` + `script`, not discovery-miss | Session-mode promote → parameterized script + header |
| + `discovery-miss` | Fix discoverability; do not mint duplicate if INDEX valid |
| `review` + element | Improve description / header / `meta` |
| `shape` + `skill` | `script-extract` or `workflow-promote` per decision-signals |
| `shape`/`candidate` + `workflow` | Higher judgment bar; may stay queued or `workflow-create` |
| `standards` | Bounded policy/docs edit + standards review |
| `source: feedback` + `user-bad` | Prioritize in intake; research+transform that skill |

### Session-mode `script-extract` (Wave 2)

Second front-end onto the shared tail: write parameterized bash-5 script → route by ownership →
`script-review`. Prose-mode unchanged. Absorbs the deferred mining-design session-mode.

---

## Rollout (2-wave)

### Wave 1 — Bootstrap capture + backlog

- Label vocabulary + envelope parse/validate (including `outcome`, `source: feedback` reserved)  
- Capture library + flock discipline  
- Land-time mining (transcript + fs + discovery-miss + delta re-audit + **success-pattern mining R3**)  
- Outcome population from plan-stop / phase-green where available (**R2**)  
- **Skill-improvement fit criteria reference** + wiring into **`skill-creator` and `skill-review`**
  (mandatory on every invocation; D10)  
- Review-time filing hooks (skill-review fit dimension; script/workflow-review as designed)  
- `/skill-improve status` with backlog summary + **threshold nudge text (R7)**  
- Tests: bats + route-verify for detectors; fit-checklist fixture for pass/fail cases  
- Docs: supersession of mining supply / `do/*`; prior-art section live; **Future expansion:
  Swift code-review**; seed Tooling wiki page for “Skill improvement system” research summary
  from this design’s prior-art map (**D11 bootstrap**)  

**Standalone value:** backlog fills; new/edited skills are born fit-checked; humans can promote
manually from durable bugs; Tooling wiki starts accumulating research.

### Wave 2 — Drain engine

- Recurring plan template including **Phase 2.5 Research (D11)** and **Evaluate (R5)**  
- Pre-image note before amend (**R4**)  
- `/skill-improve draft-plan` + optional `feedback` (**R6**)  
- `script-extract` session-mode  
- Close-loop (allow-list, INDEX, bug close, `research_wiki` stamp)  
- Dogfood: one real waste **or success** cluster → promoted script → bugs closed; research
  ingested for any skill touched  

**Standalone value:** closed loop under PR gates with anti-NIH research + post-change evaluation.

### Dogfood

First implementation that reaches Wave 2 runs one real capture over recent sessions (including
tiny-script waste **and** a success pattern if available) and one drain promoting at least one
parameterized script, with Phase 2.5 research ingested into Tooling wiki.

---

## Acceptance criteria (draft)

### Wave 1

1. Envelope round-trip: validate → file → parse recovers required fields including `outcome`
   *(bats)*.  
2. Dedup: second capture with same `signature` while open files zero new bugs *(bats)*.  
3. Land mining fixture: exact-dup commands → one bug; INDEX match → `discovery-miss`;
   **success-pattern** fixture files `candidate` with `outcome: success` (R3).  
4. Review fixture: scriptability → `shape`+`skill` + `script-extract` hint; weak header →
   `review`+`script`.  
5. Capture never mutates tracked `.claude` product files beyond git-bug refs.  
6. `/skill-improve status` lists open bugs by signal×element and emits **threshold nudge** when
   over K (R7).  
7. Design + plan prose document **Swift code-review as deferred expansion**.  
8. **`skill-creator` SKILL.md** includes a mandatory skill-improvement fit step (checklist or
   script) before finalise; omission is a skill-review Must-fix on `skill-creator` itself.  
9. **`skill-review` criteria** include a Skill-improvement fit dimension applied in **both**
   fast and deep modes; fixture skill with a deliberate fit failure produces a table row and
   (when Must-fix) a filed envelope.  
10. Bootstrap **Tooling wiki** page exists summarizing the prior-art map (D11 seed); linked from
    the plan or `/skill-improve` references.  

### Wave 2

1. Near-dup cluster → one parameterized bash-5 script with header; `script-review` green; on
   INDEX after close.  
2. Source bugs closed with link to path/PR and `research_wiki` when a skill was researched.  
3. Discovery-miss batch does not create a duplicate script when INDEX entry is valid.  
4. Template instantiable via `/skill-improve draft-plan` / `plan-create`.  
5. **Phase 2.5:** for a skill-touching batch, `wiki-query` then web research then `wiki-ingest`
   into Tooling; drain notes cite the page (D11).  
6. **Evaluate (R5):** after a skill-body edit, fit/SDO re-check passes or change is rolled back;
   pre-image noted (R4).  
7. Optional `feedback` mode files `source: feedback` envelope (R6).  

---

## Risks & mitigations

| Risk | Mitigation |
|---|---|
| Transcript location/format differs by harness (Claude vs Grok) | Abstract command-stream provider; fixture-first; graceful no-op if missing |
| Review filing noise | Fast mode Must-fix+transform only; signature dedup; high-churn threshold |
| git-bug contention | Single flock; prefer best-effort land capture + report (open question) |
| Namespace confusion with old `do/*` docs | Explicit supersession; no dual write |
| Scope creep into product Swift | Waves 1–2 meta-only; code-review named only as future expansion |
| NIH on per-skill fixes | Mandatory Phase 2.5 research + Tooling wiki ingest (D11) |
| “Improved” skill that actually regressed | Evaluate-after-amend + pre-image (R4/R5) |
| Research bloat / duplicate wiki pages | `wiki-query` first; ingest only durable non-duplicate notes |
| Wiki federation in flight | Contract says Tooling namespace *or* federated Tooling vault; path resolved at implement time |

---

## Prior art & external research (accounted for)

Industry and academic patterns for self-improving agents converge on
**capture → score → propose → gate → write-back**, not weight training. This section is the
anti-NIH record for plan authors: what we take, what we defer, what we reject.

### Landscape map

| Approach | Core idea | Our disposition |
|---|---|---|
| **unisone self-improving-skills** (Claude hooks: OBSERVE → INSPECT → AMEND → EVALUATE) | Invocation + outcome logs, user feedback, audit, versioned amend, pre/post metrics, rollback, SessionStart audit nudge | **Adopt selectively as R2, R4–R7.** Reject continuous hooks as *primary* detector (R8 deferred). |
| **MindStudio `learnings.md` wrap-up** | Read history → act → short write-back | **Orthogonal** via `learning-capture`; not the fix for script/permission churn |
| **ExpeL** (experiential learning) | Mine success *and* failure → NL insights → recall at inference | **Adopt R3** success mining; cluster reflection in Phase 2; recall ≈ INDEX + wiki-query + skill load |
| **Voyager** skill library | Skills as code; retrieve by description; add only when verified | **Aligned** with INDEX/SDO/PR-gated promote |
| **SkillOpt** / repo skill-optimize design | Bounded edit; held-out score must improve | **Separate track** for objective-reward product skills; meta-tooling uses lighter **R5 evaluate** |
| **SAGE / skill-library RL** | Reuse skills → fewer tokens/steps | **Spirit only** (prefer-approved); no RL |
| **Hermes-style multi-layer memory** | Episodic + procedural + user model + always-on | Procedural = skills/scripts; episodic queue = git-bug; **user model out of scope** |
| **Generative Agents reflection** | Periodic synthesis of memories | **Phase 2 cluster reflection** |
| **Claude `fewer-permission-prompts`** | Allow-list from transcripts | **Insufficient alone** (no abstract/dedupe/index) — already called out |
| **Anthropic progressive disclosure + evals** | WHEN descriptions; eval harnesses | **Aligned** with SDO + fit (D10) |
| **DSPy / GEPA / weight training** | Optimize programs with metrics | **Rejected** for meta-tooling in Waves 1–2 |

### Adopted external ideas (R1–R8)

| ID | Idea | Wave | Spec locus |
|---|---|---|---|
| **R1** | Permanent prior-art section (this section) | Spec (now) | Here |
| **R2** | Envelope `outcome` field | Wave 1 | Envelope schema; land/stop capture |
| **R3** | Success-pattern mining (not only waste/failure) | Wave 1 | Land detectors |
| **R4** | Pre-image / backup note before amend | Wave 2 | Drain Phase 3 |
| **R5** | Evaluate-after-amend (fit/SDO/prefer path; rollback if worse) | Wave 2 | Drain Phase 4 |
| **R6** | Human feedback source (`source: feedback`) | Wave 2 | `/skill-improve feedback` |
| **R7** | Threshold nudge to drain (status / later SessionStart) | Wave 1 status text; L1 hook later | `/skill-improve status` |
| **R8** | Continuous outcome JSONL hooks | Future only | Future expansion table |

### Per-skill research obligation (ties to D11)

Generic prior art is not enough when improving **a named skill**. Drain Phase 2.5 requires
skill-scoped web research + Tooling wiki ingest so each improvement plan compounds a
**research corpus**, not only code. Bootstrap implementation of skill-improvement itself seeds
and uses that corpus.

**What transfers overall:** separate detect from promote; structured backlog; dedup; PR gates;
observe outcomes; evaluate changes; research before reinventing.

**What does not:** silent self-edit; continuous telemetry as the only capture path; auto-merge;
treating allow-list growth as “skill improvement.”

---

## Open questions (plan-create, not design blockers)

1. Exact land hook: pre-PR on feature branch vs post-merge bot vs both.  
2. Sweep marker storage (`.git/` file vs bug comment vs ref); multi-worktree safety.  
3. Transcript discovery for non-Claude harnesses.  
4. Land capture **blocking** vs **best-effort** (recommend best-effort + report).  
5. Default `high-churn` N and status threshold K for “open a drain plan” (R7).  
6. Allow-list file discipline (`settings.json` vs local) — inherit mining open question.  
7. `plan-stop-triage`: co-label in-place vs linked second bug.  
8. Tooling wiki path pre- vs post-federation (`wiki/Tooling/…` vs remote Tooling vault).  
9. Whether Phase 2.5 web research has a minimum source count or time-box (recommend time-box +
   “wiki-query hit may shorten web pass”).  

---

## Handoff

Terminal state of brainstorming: after maintainer review of this spec, invoke **`plan-create`**
for **Wave 1** (capture + backlog + fit gate + `/skill-improve status` + prior-art/wiki seed),
with Wave 2 either as later phases of the same plan (hard gate) or a follow-on plan that
depends on Wave 1 landing. The plan **must** carry D11 research phases and R1–R7 acceptance
items so implementers do not drop anti-NIH work.

Do not implement capture or drain until a plan exists and is reviewed.
