# Plan 3.4 — Anthropic Context-Engineering Rightsizing for the Skill / CLAUDE.md / Plan Tooling

> **Release:** patch
> **Landed:** 0.3.4
> **Version target:** assigned at land (release: patch) — expected `0.3.4` on top of `0.3.3`
> **Depends on:** `0.3.3` (Plan 3.3 implemented and tagged) — **hard dependency**. Plan 3.4
> touches three of the same surfaces Plan 3.3 edits (`context-review`, the `coding-standards`
> reference series, and the CLAUDE.md Repeatable-process principle), so it must land on top of a
> tagged `0.3.3` to avoid conflicting edits. Phase 0 re-confirms the tag as a guard.

---

## Overview

This is a tooling/meta plan: it modifies the `.claude/` skill, workflow, and configuration
infrastructure only — it touches no Swift and no library API. It imports the transferable ideas
from Anthropic's *"The new rules of context engineering for Claude 5-generation models"*
(claude.com/blog), reframing that guidance for this project's existing context-efficiency
machinery (`context-review`, `skill-creator`/`skill-review`, `plan-create`/`plan-review`). The
recommendations were derived and confirmed in the session that produced this plan. The source is
external (a blog post, not in the repo tree), so its transferable claims are ingested into the
project wiki (Obsidian vault / GitHub wiki) as the provenance artifact — every recommendation
below traces to an auditable source note (Phase 0). Provenance is filed as a git-bug, mirroring
Plan 3.3's handling of its external paper.

The paper names six paradigm shifts. This project already implements three of them — **progressive
disclosure** (`context-review` SDO audit, ToolSearch deferred tools, the `scout` pattern),
**repetition→simplicity** (`context-review` Agent A flags CLAUDE.md restating skill bodies), and
**manual→auto-memory** (the auto-memory `MEMORY.md` loop is live). Plan 3.4 therefore imports only
the **three unlanded deltas**:

1. **Rules → Judgment** — the paper's sharpest idea. Guide with principles, not exhaustive
   prohibitions — *but only for stylistic/procedural guidance*. This project has genuinely
   load-bearing invariants (zero-warnings, worktree discipline, `Package.swift`-approval,
   `Evolution.md` migration hard-errors) that must **never** be softened to "judgment." The delta
   is a new `context-review` audit dimension that *classifies* each standing rule rather than
   blanket-relaxing it.
2. **Simple specs → rich (code-based) references** — prefer executable acceptance criteria
   (`law-verify` properties, snapshot suites, example functions in `Vision.md`) over prose that
   restates a testable property. An unusually strong fit for a project whose whole thesis is
   "specs expressed in Swift's type system."
3. **Examples → interface design** — reward expressive, self-documenting skill descriptions and
   tool interfaces over embedded usage examples that must be maintained in lockstep.

The through-line is the paper's core claim — *newer models are over-constrained; unhobble them by
trusting judgment where judgment is safe, and by making interfaces expressive rather than
exhaustively documented* — bounded by this project's non-negotiable correctness invariants.

### Delivered vs. deferred

| | Plan 3.3 state (tooling) | Plan 3.4 end state |
|---|---|---|
| Progressive disclosure | SDO audit, ToolSearch, scout pattern | **unchanged** (already landed) |
| Repetition→simplicity | `context-review` Agent A | **unchanged** (already landed) |
| Auto-memory | live memory loop + Agent E hygiene | **unchanged** (already landed) |
| Rules→judgment | not audited | + `context-review` rule-classification dimension (load-bearing / soften / delete) with a protected-invariants allowlist |
| Rightsizing verdict (`/doctor` analog) | drift audit only | + per-finding token/line-delta estimate + "80%-cut" stress-test mode, counts computed by a bash script |
| Rich references in plans | prose specs | + code-based-reference convention in `plan-create`/`plan-template` + a `plan-review` dimension |
| Interface-over-examples | SDO (WHEN-only) only | + `skill-creator`/`skill-review` prefer-interface signal; a library-API interface-design note |
| Swift library | shipped 0.3.3 chain unchanged | **unchanged** |

> The canonical Lens/Prism/Traversal rows of the plan-template Delivered-vs-deferred table are
> intentionally absent: this is a meta/tooling plan with no optic-API deliverables, so the rows
> track tooling capabilities instead. The Decision Log (D1–D6) likewise stands in for a titled
> "Architectural Notes" section, per the plan-create convention for tooling plans.

### Unchanged behaviors

Explicit regression contract — must be identical after this plan:

- All `Sources/`, `Package.swift`, and every `.swift` file — byte-for-byte unchanged; the package
  still builds with zero warnings.
- Every existing skill's `description:` still fires on the same triggers (no trigger removed or
  narrowed).
- `context-review`'s existing five agents (A–E) and its Step 9 verdict still run and produce their
  current findings; the new capabilities are **additive** (a sixth agent + an optional rightsizing
  mode), never a replacement.
- The four workflow scripts (`plan-implement.js`, `plan-review.js`, `skill-review.js`,
  `wiki-audit.js`) still run and produce their existing verdicts.
- Every existing bats suite still passes; `enforce-worktree-branch.sh` and all git/PR skills are
  unchanged.
- **No standing rule is auto-edited.** The rule-classification and rightsizing outputs are an
  advisory report; a human decides what to cut. CLAUDE.md, `coding-standards`, `Evolution.md`, and
  every skill body are unchanged except the additive edits this plan itself makes (the new
  reference doc + a one-line CLAUDE.md pointer).

---

## Non-Goals

- No Swift library changes — no edits to `Sources/`, `Package.swift`, or any `.swift` file.
- Does not implement Plan 3.3's route-discipline phases (route-verify, decision signals,
  fail-closed loops); that plan is a separate track and a hard dependency, not a subject.
- **Does not soften, delete, or relax any correctness or safety invariant.** The Rules→Judgment
  work *classifies and reports*; the protected-invariants allowlist (Phase 1) is off-limits to any
  "soften" recommendation.
- Does not auto-apply any cut. `context-review` remains report-only (`allowed-tools: [Agent]`, no
  Write); rightsizing produces a proposal a human executes in a later, separate change.
- Does not build a standalone `/doctor` slash command or binary — the rightsizing capability lands
  inside `context-review`, this project's existing `/doctor` analog.
- Does not add any non-bash scripting (bash-only mandate, Plan 3.3 Global Constraint). The
  token/line-delta counter is a bash script.
- Does not retire or merge any existing skill, and does not ban examples outright — interface-over-
  examples is a *preference signal*, not a prohibition (D5).

---

## Risks & Mitigations

| Risk | Likelihood | Mitigation |
|---|---|---|
| Rule-classification recommends softening a genuinely load-bearing invariant | Med (High impact) | Fixed protected-invariants allowlist in Phase 1; Agent F is forbidden from proposing "soften/delete" for any allowlisted rule; output is advisory, a human applies; `/context-review` self-run in Phase 6 dogfoods it. |
| `context-review` grows slow/heavy with a sixth agent | Low | Agent F embeds its own criteria (no new inline reads before dispatch); it runs in the existing parallel fan-out, adding no barrier. Scout pattern preserved. |
| Token/line-delta counts imply false precision | Med | Counts are wc-based **estimates**, labeled as such, advisory-only, never a blocking gate (mirrors `skill-signals.sh` advisory precedent). |
| Merge conflict with Plan 3.3 (shared surfaces: `context-review`, coding-standards refs, CLAUDE.md principle) | Med | Hard-depend on `0.3.3` landing first; 3.4 adds reference `18` (3.3 adds `17`), adds Agent F (3.3 edits no `context-review` agent), and adds a *distinct* one-line CLAUDE.md pointer. Phase 0 confirms the tag. |
| Rich-reference convention read as a hard gate that blocks prose-only phases | Low | Convention is advisory (D4): prefer code-based criteria *where a testable property exists*; prose remains valid where no executable form fits. |
| CLAUDE.md edit bloats standing context | Med | Net growth ≤ 2 lines (one sharpening + one link); full vocabulary lives in `references/context/01-ContextEngineering.md`; `/context-review` gate (Phase 6) blocks on Must-fix. |

---

## Global Constraints

- **All scripting code is bash** — the token/line-delta counter and any mechanism script are bash
  `.sh` files (shellcheck-clean, `shfmt`-formatted). No Python/Node/Ruby for mechanism (Plan 3.3).
- **bats** suites for every new or changed script pass.
- **Skill/markdown changes** pass `markdown-review`; skill `description:` fields stay WHEN-only,
  third person, ≤ 500 chars (verified by `/context-review` in Phase 6).
- **Repeatable-process principle** — every deterministic step (token/line counting) lives in a
  script, never in skill or agent prose.
- **No Swift changes** — do not edit `Sources/`, `Package.swift`, or any `.swift` file.
- **Advisory, never auto-edit** — no phase of this plan writes to CLAUDE.md, `coding-standards`,
  `Evolution.md`, or a skill body *as a rightsizing action*; the plan's own additive edits (the new
  reference + the CLAUDE.md pointer) are the sole writes.
- **Worktree discipline** — `enforce-worktree-branch.sh --preflight --rebase` before any work;
  resolve `.claude/` paths via `git rev-parse --show-toplevel`; stay on the assigned worktree branch.
- **Code-review gate for bash/markdown-only phases** — every phase touches only bash and markdown,
  so `/script-review` (on changed scripts) plus `/markdown-review` (on changed markdown) is the
  intentional code-review gate; the absence of a Swift `/code-review` line is by design.

---

## Phases at a Glance

| # | Title | Delivers |
|---|---|---|
| 0 | Housekeeping & provenance | Clean ledger, `0.3.3` tag guard, wiki provenance ingest, gate acknowledgement |
| 1 | Principle & vocabulary lock | `18-ContextEngineering.md` + protected-invariants allowlist + one-line CLAUDE.md pointer |
| 2 | Rules→Judgment audit dimension | New `context-review` Agent F (rule classification) bounded by the allowlist |
| 3 | Rightsizing verdict (`/doctor` analog) | Token/line-delta bash script + bats; optional "80%-cut" stress-test mode in `context-review` |
| 4 | Interface-over-examples | `skill-creator`/`skill-review` prefer-interface signal + library-API interface note |
| 5 | Rich (code-based) references in plans | `plan-create`/`plan-template` convention + `plan-review` dimension |
| 6 | Exports, Docs, CHANGELOG | PROJECT.md, `skill-graph` refresh, `/context-review` self-run, CHANGELOG |
| 7 | Commit & Tag | `0.3.4` release commit + land-time tag (release: patch) |

---

## Decision Log

| ID | Decision | Context | Options considered | Outcome |
|---|---|---|---|---|
| D1 | Rules→Judgment ships as a `context-review` dimension, not a new skill | The `/doctor` analog already exists; a rule audit belongs with the other context-efficiency checks | (a) new `rule-audit` skill; (b) extend `context-review` | Extend `context-review` (Agent F) — one rightsizing home |
| D2 | Rule classification is a fixed 3-way taxonomy with a protected allowlist | Blanket "trust judgment" would endanger load-bearing invariants | (a) binary keep/cut; (b) 3-way + protected list | `load-bearing` / `soften-to-principle` / `delete-as-obvious`; allowlist is off-limits to soften/delete |
| D3 | Token/line-delta counts live in a bash script | Repeatable-process principle: deterministic counting is mechanism, not judgment | (a) agent estimates inline; (b) bash script | Bash `context-size.sh`, wc-based, advisory |
| D4 | Rich-reference convention is advisory, not a blocking gate | Prose is the only option for some criteria | (a) hard gate requiring executable spec; (b) advisory preference | Advisory: prefer code-based criteria where a testable property exists |
| D5 | Interface-over-examples is a prefer-interface signal, not an example ban | Some examples earn their tokens; SDO already covers WHEN | (a) ban embedded examples; (b) prefer-interface signal | Advisory "should-fix" signal in `skill-review`; examples allowed where they add non-redundant value |
| D6 | Canonical vocabulary lives in `18-ContextEngineering.md`; CLAUDE.md gets a one-line pointer | CLAUDE.md must stay a lean map | (a) inline in CLAUDE.md; (b) new reference doc | New `references/context/01-ContextEngineering.md`; CLAUDE.md holds one link (mirrors Plan 3.3 D2) |

### D1 — Rules→Judgment ships as a `context-review` dimension

The paper's "unhobble via judgment" idea has a natural home: `context-review` is already this
project's `/doctor` analog (it audits CLAUDE.md bloat, SDO, memory hygiene). A separate `rule-audit`
skill would blur that WHEN trigger and split the rightsizing story across two skills. Instead, add a
sixth parallel agent (**Agent F**) whose job is to classify standing rules. It mirrors the existing
Agent A–E pattern: embeds its own criteria, edits nothing, returns `Priority | Check | Item |
Location` rows plus a per-rule classification.

### D2 — 3-way taxonomy with a protected-invariants allowlist

The whole risk of "trust judgment" is that a model relaxes a rule that was load-bearing. Agent F
classifies every standing rule as exactly one of:

- **load-bearing** — keep verbatim (correctness, safety, or reproducibility depends on it);
- **soften-to-principle** — a prescriptive rule that could become a principle ("write code that
  reads like the surrounding code");
- **delete-as-obvious** — a rule the model would follow without being told.

A fixed **protected-invariants allowlist** (Phase 1) enumerates rules Agent F may *only* classify
`load-bearing`: the zero-warnings mandate, `Package.swift`-dependency-approval, session/worktree
branch discipline + the worktree→branch table, worktree path discipline, `Evolution.md` migration
hard-errors, and the bash-only scripting mandate. Proposing `soften`/`delete` for any allowlisted
rule is itself a Must-fix finding against the audit.

### D3 — Token/line-delta counts live in a bash script

Rightsizing needs a size estimate per finding ("removing this saves ~N lines / ~M tokens"). That is
deterministic mechanism, so per the Repeatable-process principle it lives in `context-size.sh`
(wc-based line + rough token estimate), not in agent prose. The script is advisory: it prints
estimates the verdict quotes; it never blocks.

### D4 — Rich-reference convention is advisory

The paper prefers specs-as-code (test suites, HTML artifacts, example functions) over prose. In
`plan-create` this becomes: when a phase's acceptance criterion *is* a testable property, express it
as a reference to `law-verify`, a snapshot suite, or a `Vision.md` example function rather than
restating it in prose. Where no executable form fits, prose stays valid — hence advisory, not a gate.

### D5 — Interface-over-examples is a preference signal, not a ban

SDO already forces descriptions to be WHEN-only. The paper's further point is that *expressive
interfaces* (enumerated parameters, clear field names, structural hints) guide better than usage
examples. In `skill-review` this is a "should-fix" signal: flag a skill body carrying example blocks
that a clearer interface/description would replace. Examples that convey non-redundant structure are
kept. A parallel note lands for library-API design (`coding-standards`), where the same principle
applies to public signatures and macro-generated interfaces.

### D6 — Vocabulary in `18-ContextEngineering.md`

`coding-standards/references/` holds numbered topic docs (`01`…`16`; Plan 3.3 adds `17`). The
paper-derived vocabulary — *load-bearing rule*, *soften-to-principle*, *rightsizing / 80%-cut*,
*rich reference*, *interface-over-examples* — lands in `18-ContextEngineering.md`, which every other
phase cites. CLAUDE.md gains only a one-line pointer (net growth ≤ 2 lines).

---

## Phase 0 — Housekeeping & provenance

### Goal

Confirm a clean ledger, enforce the `0.3.3` hard dependency, ingest the source blog post into the
wiki as the provenance artifact, and record the bash/markdown code-review gate before any edits.

### Prerequisites

Plan 3.3 Phase (Commit & Tag) complete `[x]`; current max tag `0.3.3`.

### Steps

1. Run `git status` — confirm the working tree is clean except this plan file.
2. Run `git tag --list '0.3.*'` — confirm `0.3.3` is tagged. This is a **hard dependency**: if
   `0.3.3` is absent at implementation time, **HALT** and coordinate rather than tagging `0.3.4`
   against a missing base.
3. Ingest the source into the wiki via `/wiki-ingest`, capturing the transferable claims of
   *"The new rules of context engineering for Claude 5-generation models"*
   (`https://claude.com/blog/the-new-rules-of-context-engineering-for-claude-5-generation-models`)
   as a source note, so every recommendation in Phases 1–5 traces to an auditable provenance page.
4. File a git-bug recording the external-citation provenance (mirroring Plan 3.3's `51366d1`
   pattern), noting it is accepted-and-deferred, not a blocker — the wiki ingest satisfies it.
5. List open git-bug issues (`git bug bug status:open`) — confirm no *new* conflicting bug against
   the three recommendation areas (rules-audit, rich references, interface-over-examples).
6. Note in the phase ledger that all Plan 3.4 phases use `/script-review` + `/markdown-review` as
   their code-review gate (no Swift).

### Checklist

- [x] Working tree clean (except `plans/Plan3.4.md`)
- [x] `0.3.3` tag confirmed present (hard dependency); HALT-and-coordinate if absent
- [x] Source blog post ingested into the wiki as a provenance note
- [x] Provenance git-bug filed; acknowledged as accepted-and-deferred
- [x] No new conflicting bug against the three recommendation areas
- [x] Ledger notes the bash/markdown gate for this plan

---

## Phase 1 — Principle & vocabulary lock

### Goal

Lock the paper-derived vocabulary, define the protected-invariants allowlist, and add a single
CLAUDE.md pointer so every later phase cites one canonical source (D6).

### Interfaces

- **Consumes:** `CLAUDE.md` §Repeatable-process principle; `coding-standards` references
  (`05-ScriptDevelopment.md`, and `17-WorkflowRouteDiscipline.md` from Plan 3.3); `context-review`
  Background section.
- **Produces:** `coding-standards/references/context/01-ContextEngineering.md` (canonical vocabulary + the
  3-way rule taxonomy + the **protected-invariants allowlist**); a one-line CLAUDE.md pointer;
  cross-links to `17`.

### Prerequisites

Phase 0 checklist all `[x]`.

### Steps

1. Create `coding-standards/references/context/01-ContextEngineering.md` defining each vocabulary term
   (load-bearing rule, soften-to-principle, delete-as-obvious, rightsizing / 80%-cut, rich
   reference, interface-over-examples) with a one-paragraph rationale and a short example. Keep it
   self-contained so later phases link rather than restate.
2. In the same reference, enumerate the **protected-invariants allowlist** — rules that may only
   ever be classified `load-bearing`:

   ```markdown
   Protected invariants (never "soften"/"delete"): zero-warnings mandate;
   Package.swift-dependency-approval; session/worktree branch discipline + worktree→branch table;
   worktree path discipline; Evolution.md migration hard-errors; bash-only scripting mandate.
   ```

3. Add a one-line pointer to the CLAUDE.md Repeatable-process principle (or the "Working
   guidelines" section), keeping net growth ≤ 2 lines:

   ```markdown
   > Rightsizing (rules→judgment, interface-over-examples, rich references) is bounded by the
   > protected invariants. See `coding-standards` → `references/context/01-ContextEngineering.md`.
   ```

4. Cross-link `18-ContextEngineering.md` ↔ `17-WorkflowRouteDiscipline.md` (both are
   rightsizing/discipline references derived from external sources).

### Checklist

- [x] `18-ContextEngineering.md` created; all six terms defined with examples
- [x] Protected-invariants allowlist enumerated in the reference
- [x] CLAUDE.md pointer ≤ 1 sentence + 1 link; map does not grow beyond ~2 lines
- [x] `17` ↔ `18` cross-links present
- [x] `markdown-review` run on all changed markdown; findings fixed

---

## Phase 2 — Rules→Judgment audit dimension

### Goal

Add a sixth `context-review` agent that classifies standing rules as `load-bearing` /
`soften-to-principle` / `delete-as-obvious`, bounded by the protected-invariants allowlist (D1, D2).

### Interfaces

- **Consumes:** `context-review/SKILL.md` (Dispatch + Verdict-synthesis sections);
  `18-ContextEngineering.md`; `CLAUDE.md`, `coding-standards`, `Evolution.md`, skill bodies (read by
  the agent, never edited).
- **Produces:** a new **Agent F — Rule classification** in `context-review`'s Dispatch section; an
  updated Verdict-synthesis step that folds Agent F's rows in.

### Prerequisites

Phase 1 checklist all `[x]`.

### Steps

1. Add **Agent F** to `context-review`'s parallel dispatch. Its embedded prompt instructs it to
   read `CLAUDE.md`, `coding-standards` (incl. `Evolution.md` prohibitions), and skill bodies, and
   classify each standing rule using the D2 taxonomy. It edits nothing and returns
   `Priority | Check | Item | Location` rows plus a `Classification` column.
2. Encode the guardrail: any rule on the protected-invariants allowlist may only be classified
   `load-bearing`; proposing `soften`/`delete` for one is itself a **Must-fix** finding. Embed the
   allowlist verbatim (or cite `18` and inline the list) so the agent needs no separate read.
3. Update the Verdict-synthesis / Step 9 section to merge Agent F's findings and report a
   `soften-to-principle` / `delete-as-obvious` candidate list — advisory, no auto-edit.
4. Confirm the addition is additive: Agents A–E and the existing verdict are unchanged; Agent F
   runs in the same fan-out with no new barrier and no pre-dispatch inline reads (Scout pattern
   preserved).

### Checklist

- [x] Agent F added to `context-review` Dispatch; embeds its own criteria and the allowlist
- [x] Protected-invariants guardrail encoded (soften/delete of an allowlisted rule = Must-fix)
- [x] Verdict-synthesis merges Agent F rows; output advisory, edits nothing
- [x] Agents A–E and the existing verdict unchanged (additive only)
- [x] `markdown-review` run on the changed skill; findings fixed

---

## Phase 3 — Rightsizing verdict (`/doctor` analog)

### Goal

Give `context-review` a rightsizing capability: a bash script that estimates the line/token cost of
each removable item, and an optional "80%-cut" stress-test mode (D3), mirroring the paper's headline
result (80% of Claude Code's system prompt removed with no regression).

### Interfaces

- **Consumes:** `context-review/SKILL.md`; `18-ContextEngineering.md`.
- **Produces:** `context-review/scripts/context-size.sh` (wc-based line + rough token estimate over
  a file or section) + a `tests/` bats suite; an optional rightsizing mode documented in
  `context-review` that quotes the script's estimates and poses the 80%-cut question.

### Prerequisites

Phase 2 checklist all `[x]`.

### Steps

1. Add `context-review/scripts/context-size.sh`: given a file (and optionally a line range), print
   an advisory line count and a rough token estimate (e.g. chars ÷ 4). Exit 0 always; never blocks.

   ```bash
   # advisory only
   context_size CLAUDE.md          # -> "CLAUDE.md: 128 lines, ~1400 tokens (est.)"
   context_size skills/foo/SKILL.md 1 40
   ```

2. Add a `tests/` bats suite proving the counter on a checked-in fixture (line count exact; token
   estimate within a documented tolerance).
3. Document an optional **rightsizing mode** in `context-review`'s verdict section: for each
   `soften-to-principle` / `delete-as-obvious` candidate (from Agent F), quote `context-size.sh`'s
   estimated saving, and end the verdict with the stress-test prompt — *"if forced to cut 80% of
   standing context, what goes first?"* — a ranked candidate list, never an auto-applied cut.
4. Keep counts labeled **estimates**; the mode is advisory and additive to Step 9.

### Checklist

- [x] `context-size.sh` added; advisory-only (exit 0), never blocking
- [x] bats covers exact line count + tolerance-bounded token estimate; suite passes
- [x] Rightsizing mode documented; quotes estimates + poses the 80%-cut question
- [x] Output is a ranked candidate list, no auto-edit
- [x] `shellcheck` clean; `shfmt` applied
- [x] `script-review` on the changed script; `markdown-review` on the changed skill; findings fixed

---

## Phase 4 — Interface-over-examples

### Goal

Reward expressive interfaces over embedded usage examples in skills (D5), and record the same
principle for library-API design.

### Interfaces

- **Consumes:** `skill-creator` and `skill-review` SKILL bodies; `18-ContextEngineering.md`;
  `coding-standards` references (`06-TypeSafety.md` or `01-QuickReference.md`).
- **Produces:** a prefer-interface authoring note in `skill-creator`; a matching "should-fix"
  review signal in `skill-review`; a one-paragraph library-API interface-design note in
  `coding-standards`.

### Prerequisites

Phase 3 checklist all `[x]`.

### Steps

1. Add to `skill-creator`'s authoring guidance: prefer an expressive `description:` and clear
   parameter/field naming over embedded usage-example blocks; keep an example only when it conveys
   non-redundant structure (D5). Cite `18`.
2. Add a `skill-review` **should-fix** signal: flag a skill body carrying example blocks that a
   clearer interface/description would replace. Advisory, mirroring existing skill-review signals.
3. Add a one-paragraph note to a `coding-standards` reference: the interface-over-examples principle
   applies to public API too — enumerated cases, precise field/parameter names, and macro-generated
   signatures should be self-guiding, reducing the need for usage examples in doc comments.

### Checklist

- [x] `skill-creator` gains the prefer-interface authoring note, citing `18`
- [x] `skill-review` gains the interface-over-examples should-fix signal (advisory)
- [x] `coding-standards` gains the library-API interface-design note
- [x] `markdown-review` run on all changed markdown; findings fixed

---

## Phase 5 — Rich (code-based) references in plans

### Goal

Make plans prefer executable acceptance criteria over prose that restates a testable property (D4).

### Interfaces

- **Consumes:** `plan-create/SKILL.md` (Group D — Correctness and testing);
  `plan-create/references/plan-template.md`; `plan-review` SKILL body (or workflow rubric);
  `18-ContextEngineering.md`.
- **Produces:** a rich-reference convention in `plan-create` (Group D + Step 4 guidance) and the
  plan-template phase structure; a matching `plan-review` review dimension.

### Prerequisites

Phase 4 checklist all `[x]`.

### Steps

1. Add to `plan-create` Group D and Step 4: when a phase's acceptance criterion *is* a testable
   property, express it as a reference to `law-verify`, a snapshot suite, or a `Vision.md` example
   function, rather than restating it in prose. Cite `18`; keep it advisory (D4).
2. Add an optional **"Verified by"** line to the plan-template phase-checklist guidance — naming the
   executable reference (law/snapshot/example function) that stands in for a prose criterion where
   one exists.
3. Add a `plan-review` dimension: flag a phase whose acceptance criterion prose restates a property
   already checkable by `law-verify`/a snapshot/an example, recommending the code-based reference
   instead. Advisory, not a blocking gate.

### Checklist

- [x] `plan-create` Group D + Step 4 document the rich-reference convention (advisory)
- [x] `plan-template` gains the optional "Verified by" reference line
- [x] `plan-review` gains the prose-restates-testable-property dimension
- [x] `markdown-review` run on all changed markdown; findings fixed

---

## Phase 6 — Exports, Docs, CHANGELOG

### Goal

Finalise documentation, refresh the skill graph, dogfood the new rightsizing pass, and record the
CHANGELOG entry.

### Prerequisites

Phase 5 checklist all `[x]`.

### Steps

1. Update `.claude/PROJECT.md` skill-configuration table with any changed skill roles
   (`context-review` gains Agent F + rightsizing mode; `skill-creator`/`skill-review`,
   `plan-create`/`plan-review` gain new dimensions).
2. Regenerate the skill dependency graph via `/skill-graph` (new `context-review → context-size.sh`
   and reference-citation edges).
3. Run `/context-review` — **dogfood the new capabilities**: Agent F classifies this project's own
   rules, and the rightsizing mode produces its candidate list. Resolve all Must-fix items
   (including any accidental soften/delete of a protected invariant) before proceeding.
   - CLAUDE.md must remain a lean map (no net growth beyond ~2 lines; no duplicated skill procedures).
   - All skill `description:` fields must be WHEN-only, third person, ≤ 500 chars.
4. Add a CHANGELOG entry per phase completed in this plan.
5. Update the Evolution series progress table in CHANGELOG.md.

### Checklist

- [x] `.claude/PROJECT.md` reflects the updated skill roles
- [x] `/skill-graph` regenerated; new node/edges present
- [x] `/context-review` run (dogfooded); all Must-fix items resolved; no protected invariant softened
- [x] Stale skill references removed from CLAUDE.md
- [x] CHANGELOG entries added for all phases
- [x] Evolution table updated
- [x] All new public symbols have doc comments — **N/A** (no Swift; plan adds no public symbols)
- [x] New skills created (invoked `skill-creator`); CLAUDE.md updated if needed — **N/A** (D1 extends the existing `context-review` skill rather than creating a new one)
- [x] CLAUDE.md overview-table reference docs updated — **N/A** (no API or reference-doc change beyond the pointer)
- [x] `markdown-review` run on all changed markdown; findings fixed

---

## Phase 7 — Commit & Tag

### Goal

Create the release commit; the concrete `0.3.4` tag is computed at land from the declared release
kind (`patch`) on top of the current max tag `0.3.3` (Plan 3.2 land-time versioning).

### Prerequisites

Phase 6 checklist all `[x]`.

### Steps

1. `git status` — confirm the working tree is clean.
2. Stage any files not yet committed.
3. Commit with message:

   ```text
   Plan 3.4 · Phase 7 — Commit & Tag

   Import Anthropic's context-engineering guidance into the context-efficiency tooling:
   a context-review rule-classification dimension bounded by a protected-invariants
   allowlist, a rightsizing (/doctor-analog) verdict with a bash size estimator, an
   interface-over-examples signal in skill-creator/skill-review, and a rich (code-based)
   reference convention in plan-create/plan-review. No Swift changes.

   Co-Authored-By: Claude Opus 4.8 <noreply@anthropic.com>
   ```

4. The land-time tagger assigns the concrete version from the declared release kind (`patch`),
   producing `0.3.4` on top of `0.3.3`, tagged on the master merge commit (per `gh-pr-merge`).

### Checklist

- [x] Working tree clean
- [x] Commit created with correct message format
- [x] Release kind (`patch`) recorded; land-time tag computes to `0.3.4`
- [ ] `git describe --tags HEAD` == `0.3.4` after land

---

## Open Questions

- **OQ1 — Ordering vs. Plan 3.3.** Plan 3.4 hard-depends on `0.3.3` because both edit
  `context-review`, the `coding-standards` reference series, and the CLAUDE.md Repeatable-process
  principle. Resolved: 3.4 lands strictly after 3.3 (Phase 0 guards the tag). If the two are ever
  developed concurrently, reconcile the shared surfaces before Phase 1.
- **OQ2 — Rule-classification blast radius.** Agent F reads `Evolution.md` and every skill body,
  which is a larger read surface than Agents A–E. Open sub-question: should Agent F be scoped to
  CLAUDE.md + `coding-standards` only (the densest standing context), deferring skill-body rules to
  a second pass? Resolve in Phase 2 based on fan-out cost.
- **OQ3 — Token-estimate fidelity.** `context-size.sh` uses a chars÷4 heuristic. Open sub-question:
  is a rougher line-only count sufficient for the advisory verdict, avoiding false precision? Revisit
  if the token estimate proves misleading in the Phase 6 dogfood run.

---

## Implementation History

- `01e1547` Plan 3.4 — register reviewed plan (plan-review passed)
- `e29fdaa` Plan 3.4 · Phase 0 — Housekeeping & provenance
- `dcc7ee2` Plan 3.4 · Phase 1 — Principle & vocabulary lock
- `25fa628` Plan 3.4 · Phase 2 — Rules→Judgment audit dimension
- `119dc22` Plan 3.4 · Phase 3 — Rightsizing verdict (/doctor analog)
- `ae7941d` Plan 3.4 · Phase 4 — Interface-over-examples
- `9cc3bd8` Plan 3.4 · Phase 5 — Rich (code-based) references in plans
- `5f46f2d` Plan 3.4 · Phase 6 — Exports, Docs, CHANGELOG
- `76567fd` Plan 3.4 · Phase 7 — Commit & Tag
- `73309a4` plans/INDEX.md: mark Plan 3.4 complete
