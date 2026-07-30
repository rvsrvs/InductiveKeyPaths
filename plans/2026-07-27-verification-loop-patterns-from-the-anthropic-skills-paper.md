# Plan 3.5 — Verification-Loop Patterns from the Anthropic Skills Paper

> **Release:** patch
> **Landed:** 0.3.5
> **Version target:** assigned at land (release: patch) — expected `0.3.5` on top of `0.3.4`
> **Depends on:** `0.3.4` (Plan 3.4 implemented and tagged) — **hard dependency**. Plan 3.5
> touches several of the same surfaces Plan 3.4 edits (`skill-creator`, `skill-review`, the
> `coding-standards` reference series, and the CLAUDE.md Repeatable-process principle), so it must
> land on top of a tagged `0.3.4` to avoid conflicting edits. Phase 0 re-confirms the tag as a guard.

---

## Overview

This is a tooling/meta plan: it modifies the `.claude/` skill and configuration infrastructure
only — it touches no Swift and no library API. It imports the transferable ideas from Anthropic's
*"Building verification loops in Claude Code with skills"* (claude.com/blog), reframing that
guidance for this project's existing verification machinery (`phase-implement`, `verify`,
`code-review`, `git-commit`'s lint gate, `gh-pr-review`, and the two detect→transform→audit
chains). The recommendations were derived and confirmed in the session that produced this plan.
The source is external (a blog post, not in the repo tree), so its transferable claims are ingested
into the project wiki (Obsidian vault / GitHub wiki) as the provenance artifact — every
recommendation below traces to an auditable source note (Phase 0). Provenance is filed as a
git-bug, mirroring Plan 3.3 and 3.4.

The paper's contribution is a **vocabulary for where a verification loop should live** (Standalone /
Embedded / Chained / PR-wide) plus an **escalation signal** for when a repeated manual check has
earned a permanent home. This project already *practices* every one of those patterns —
`law-verify` (standalone), `git-commit`'s lint gate (embedded), `phase-implement → code-review →
git-commit → phase-review` (chained), and `gh-pr-review` gating CI + `/verify` (PR-wide). What is
missing is the **named vocabulary and the deliberate placement decision**. Plan 3.5 therefore
imports five bounded deltas:

1. **Deployment-pattern taxonomy** — name the four patterns in a new
   `coding-standards/references/context/02-VerificationLoops.md`, each anchored to one concrete existing
   project example, so "where should this check fire?" becomes a deliberate choice (rec #2).
2. **Escalation ladder extended to verification loops** — today `learning-capture` escalates a
   recurring correction only to a *prose* hard-rule. The paper adds a missing rung: a recurrence can
   also earn a home as an *automated check*. Extend `learning-capture` + CLAUDE.md so the existing
   recurrence signal branches by judgment — deterministic → `/script-extract`, judgment → a
   verification skill placed via the ref-19 taxonomy (rec #1).
3. **Verification-trigger reliability** — the paper's #1 anti-pattern is an embedded check that never
   fires because the skill's flow or description never reaches it. Add an advisory `skill-review`
   finding that checks exactly this (rec #3).
4. **PR-wide decision framework (document-and-decide)** — record *when* an always-invariant check
   should escalate from standalone to a PR-wide gate, and record the verdict for this project's two
   candidate invariant checks (`law-verify`, `vision-consistency-review`). No `gh-pr-review` behavior
   changes this plan (rec #4).
5. **Loop-creation checklist in `skill-creator`** — fold the paper's five-step loop-creation checklist
   and the "try built-in `/verify` before writing a new skill" anti-proliferation nudge into
   `skill-creator` (rec #5).

Because this plan is editing the `coding-standards` reference series anyway, it also resolves a
pre-existing **numbering drift** and runs a **consistency review** while it is in there:

- **Numbering drift (housekeeping).** The trailer references `14-References`, `15-Appendices`, and
  `16-RevisionHistory` are stranded *before* the topic content added later (`17-WorkflowRouteDiscipline`,
  `18-ContextEngineering`). Trailers belong last. Plan 3.5 moves the three trailers to `97`/`98`/`99`
  so the new `19-VerificationLoops` sits at the end of the topic block and the trailers follow it
  (D6). The high numbers leave a wide gap — topic references can grow up to `96` before colliding —
  so the trailers never need rearranging again as new topics are appended. Topic numbers and the
  pre-existing `10`/`11` gaps are left untouched — this is a minimal trailers-last move, not a full
  renumber.
- **Consistency review.** After all reference edits, a structural **and** content consistency pass
  runs across the whole reference series: the `coding-standards/SKILL.md` index, every `references/`
  cross-link, and every `§`-section reference must resolve, and the topic references are audited for
  cross-document contradictions, overlaps, and stale guidance (D7).

The through-line is the paper's core claim — *encode the checks you keep running by hand so Claude
closes its own feedback loops* — bounded by this project's existing route-discipline and
context-engineering invariants (refs 17 and 18).

### Delivered vs. deferred

| | Plan 3.4 state (tooling) | Plan 3.5 end state |
|---|---|---|
| Route discipline (17) / context engineering (18) | landed | **unchanged** (cited, not edited) |
| Verification loops as a named concept | practiced, unnamed | + `19-VerificationLoops.md` taxonomy (Standalone / Embedded / Chained / PR-wide) with one project example each |
| `learning-capture` escalation | recurrence → prose hard-rule only | + a second rung: recurrence → verification loop, routed by judgment (deterministic → `/script-extract`, judgment → verification skill) |
| `skill-review` dimensions | SDO, body, graphy-ness, scriptability, interface-over-examples | + advisory **verification-trigger reliability** finding |
| PR-wide invariant checks | manual/standalone (`law-verify`, `vision-consistency-review`) | + a recorded decision framework + verdict; behavior **unchanged** (document-and-decide) |
| `skill-creator` process | 6-step create + interface-over-examples note | + five-step loop-creation checklist + `/verify`-first nudge |
| Reference numbering | trailers (`14/15/16`) stranded before topics `17/18` | trailers moved to high slots (`97/98/99`, permanent last); topic numbers + `10/11` gaps unchanged; `19` = VerificationLoops |
| Reference consistency | ad hoc | + structural + content consistency pass across all references |
| Swift library | shipped 0.3.4 chain unchanged | **unchanged** |

> The canonical Lens/Prism/Traversal rows of the plan-template Delivered-vs-deferred table are
> intentionally absent: this is a meta/tooling plan with no optic-API deliverables, so the rows
> track tooling capabilities instead. The Decision Log (D1–D7) likewise stands in for a titled
> "Architectural Notes" section, per the plan-create convention for tooling plans.

### Unchanged behaviors

Explicit regression contract — must be identical after this plan:

- All `Sources/`, `Package.swift`, and every `.swift` file — byte-for-byte unchanged; the package
  still builds with zero warnings.
- Every existing skill's `description:` still fires on the same triggers (no trigger removed or
  narrowed).
- **`gh-pr-review` behavior is unchanged.** The PR-wide recommendation is document-and-decide only
  (D2); no gate is added, and `/verify --effort low` remains its verification step.
- `learning-capture`'s existing capture path and recurrence (exit-2) signal still run and produce
  their current behavior; the new escalation rung is **additive prose guidance**, not a new script
  and not a change to the capture mechanism.
- `skill-review`'s existing dimensions and its fast/deep modes still run; the verification-trigger
  finding is **additive and advisory**, never a new blocking gate.
- **No topic reference is renumbered and no `10/11` gap is closed** — only the three trailer files
  move (`14/15/16 → 97/98/99`), and their content is byte-identical except the number in the
  filename. `17-WorkflowRouteDiscipline` and `18-ContextEngineering` keep their numbers; the plan
  only *adds* their (and `19`'s) missing entries to the `SKILL.md` index — an additive index repair,
  not a renumber or content change.
- `skill-signals.sh`, `enforce-worktree-branch.sh`, all four workflow scripts, every existing bats
  suite, and all git/PR skills are unchanged.
- **No standing rule is auto-edited and no verification check is auto-wired.** Every output of this
  plan is advisory; the plan's own additive edits (the new reference doc, the trailer renames + the
  `SKILL.md` index repair — adding the previously-unindexed `17`/`18`/`19` topic entries and renaming
  the trailer entries, the `learning-capture`/CLAUDE.md rungs, the `skill-creator`/`skill-review`
  notes, and any cross-reference fixes the consistency review surfaces) are the sole writes.

---

## Non-Goals

- No Swift library changes — no edits to `Sources/`, `Package.swift`, or any `.swift` file.
- **Does not wire `law-verify` or `vision-consistency-review` into `gh-pr-review` or into any CI.**
  Recommendation #4 is document-and-decide: it produces a framework and a recorded verdict, not a
  gate change (D2).
- **Does not create `.github/workflows/` or any GitHub Actions pipeline.** The project has never had
  Actions CI; introducing it is explicitly out of scope.
- **Does not close the `10`/`11` numbering gaps (or the `14/15/16` slots vacated by the trailer
  move), and does not renumber any topic reference.** Only the three trailers move (D6); a full
  gap-closing renumber is out of scope.
- Does not rewrite the *content* of any topic reference except to fix a cross-reference, dangling
  link, or `§`-section number surfaced by the Phase 6 consistency review. A substantive content
  contradiction that needs a larger rewrite is logged as a git-bug (`/log-bug`), not fixed in-plan.
- Does not add a classifier script for the escalation ladder. Routing a recurrence to
  deterministic-vs-judgment is itself judgment and stays prose guidance (D3); no new mechanism script.
- Does not make the verification-trigger reliability finding a blocking gate — it is an advisory
  should-fix signal (D5).
- Does not ban embedded examples, retire any skill, or change any skill's WHEN trigger.
- Does not add any non-bash scripting (bash-only mandate, Plan 3.3 Global Constraint).

---

## Risks & Mitigations

| Risk | Likelihood | Mitigation |
|---|---|---|
| Taxonomy misapplied because it is abstract | Med | `19-VerificationLoops.md` anchors each of the four patterns to exactly one concrete existing project example (law-verify · git-commit lint gate · phase-implement chain · gh-pr-review); no pattern is defined by prose alone. |
| Escalation-routing heuristic sends a deterministic rule to a verification skill (or vice versa) | Med | Routing stays judgment-guidance with worked examples, not an auto-classifier (D3); the existing recurrence signal is unchanged, so a mis-route is a reversible authoring choice, not an automated action. |
| PR-wide "document-and-decide" verdict is read as an instruction to wire the gates now | Low | D2 and the Non-Goals state explicitly that `gh-pr-review` is unchanged; ref 19 records the escalation *trigger condition*, not a change. |
| Verification-trigger finding produces false positives on skills with no embedded check | Low | The finding only applies to skills that *contain* an embedded verification step; skills with none are out of its scope, mirroring the conditional structure of existing `skill-review` signals. |
| Trailer renumber leaves a dangling citer | Low | Only two files cite the trailers (`coding-standards/SKILL.md` index + this plan); Phase 1 re-runs a comprehensive `git grep` for `1[456]-(References\|Appendices\|RevisionHistory)` before and after, and Phase 6 verifies zero dangling `references/` links repo-wide. Targets `97/98/99` are unused (no collision). |
| Consistency review surfaces a contradiction bigger than patch scope | Med | Phase 6 fixes only numbering/link/`§`-ref consistency and trivial stale references in-plan; a substantive cross-document contradiction is logged as a git-bug and deferred, keeping the patch bounded. |
| Merge conflict with Plan 3.4 (shared surfaces: `skill-creator`, `skill-review`, coding-standards refs, CLAUDE.md principle) | Med | Hard-depend on `0.3.4` landing first; 3.5 adds reference `19` (3.4 adds `18`), moves only trailers (3.4 touched none), adds a *distinct* CLAUDE.md rung, and appends to `skill-review` criteria rather than rewriting Plan 3.4's edits. Phase 0 confirms the tag. |
| CLAUDE.md edit bloats standing context | Med | Net growth ≤ 2 lines (one escalation-rung clause + one link); full vocabulary lives in `references/context/02-VerificationLoops.md`; `/context-review` gate (Phase 7) blocks on Must-fix. |

---

## Global Constraints

- **All scripting code is bash** — this plan adds no new mechanism script (D3); the trailer renumber
  is a one-shot `git mv` + index edit (three files, targets unused, no collision), not a permanent
  script. If any script is touched it stays bash `.sh` (shellcheck-clean, `shfmt`-formatted). No
  Python/Node/Ruby.
- **bats** suites for any changed script pass (expected N/A — no script changes planned).
- **Skill/markdown changes** pass `markdown-review`; skill `description:` fields stay WHEN-only,
  third person, ≤ 500 chars (verified by `/context-review` in Phase 7).
- **Repeatable-process principle** — no deterministic step is added to skill prose; the escalation
  ladder's *routing decision* is judgment and stays prose (D3), while the deterministic *destination*
  (`/script-extract`) already exists.
- **No Swift changes** — do not edit `Sources/`, `Package.swift`, or any `.swift` file.
- **Advisory, never auto-edit / never auto-wire** — no phase writes a verification gate into
  `gh-pr-review` or CI; the plan's own additive edits are the sole writes.
- **Worktree discipline** — `enforce-worktree-branch.sh --preflight --rebase` before any work;
  resolve `.claude/` paths via `git rev-parse --show-toplevel`; stay on the assigned worktree branch.
- **Code-review gate for bash/markdown-only phases** — every phase touches only markdown (and no
  bash is planned), so `/markdown-review` (plus `/script-review` if any script is touched) is the
  intentional code-review gate; the absence of a Swift `/code-review` line is by design.

---

## Phases at a Glance

| # | Title | Delivers |
|---|---|---|
| 0 | Housekeeping & provenance | Clean ledger, `0.3.4` tag guard, wiki provenance ingest, gate acknowledgement |
| 1 | Reference renumbering (trailers last) | `14/15/16 → 97/98/99` trailer move + `coding-standards/SKILL.md` index fix + uniform citer rewrite (D6) |
| 2 | Taxonomy & PR-wide framework | `19-VerificationLoops.md` (four patterns + one example each) + PR-wide decision framework + recorded verdict + one-line CLAUDE.md pointer (recs #2, #4) |
| 3 | Escalation ladder → verification loops | `learning-capture` + CLAUDE.md gain the second escalation rung, routed by judgment (rec #1) |
| 4 | Loop-creation checklist | `skill-creator` gains the five-step loop checklist + `/verify`-first nudge + taxonomy placement lens (recs #2 lens, #5) |
| 5 | Verification-trigger reliability | `skill-review` `criteria.md` gains the advisory embedded-check-reachability finding (rec #3) |
| 6 | Coding-standards consistency review | Structural + content pass across all references: index/links/`§`-refs resolve; contradiction/overlap/stale audit (D7) |
| 7 | Exports, Docs, CHANGELOG | PROJECT.md, `skill-graph` refresh, `/context-review` self-run, CHANGELOG |
| 8 | Commit & Tag | `0.3.5` release commit + land-time tag (release: patch) |

---

## Decision Log

| ID | Decision | Context | Options considered | Outcome |
|---|---|---|---|---|
| D1 | Release kind is `patch` | Tooling-only change, no API surface; matches the 0.3.3/0.3.4 tooling-plan precedent | (a) minor; (b) patch | `patch` — no library deliverable |
| D2 | PR-wide rec is document-and-decide, not wire-in | No CI infra exists; `gh-pr-review` already calls `/verify`; the paper cautions against premature PR-wide gates | (a) wire `law-verify`/`vision-consistency-review` into `gh-pr-review`; (b) add GitHub Actions; (c) document framework + record verdict | (c) — record the escalation trigger, change no behavior |
| D3 | Escalation routing is judgment (prose), not a classifier script | Classifying a recurrence as deterministic vs. judgment is itself judgment | (a) bash classifier emitting the route; (b) prose guidance reusing the exit-2 signal | (b) — respects the Repeatable-process principle (only deterministic steps become scripts) |
| D4 | Taxonomy lives in a new `19-VerificationLoops.md`, not folded into `18` | Refs 17 and 18 are each derived from one external source; mixing papers blurs provenance | (a) extend `18-ContextEngineering.md`; (b) new ref `19` | (b) — one source paper per reference, mirroring 17/18 |
| D5 | Verification-trigger reliability is an advisory should-fix finding, not a blocking gate | Mirrors existing `skill-review` signals (graphy-ness, scriptability, interface-over-examples), all advisory | (a) blocking gate; (b) advisory should-fix finding | (b) — advisory, reported not enforced |
| D6 | Move only the three trailers to high slots (`14/15/16 → 97/98/99`); leave topic numbers + `10/11` gaps | Trailers (References/Appendices/RevisionHistory) belong last; a full gap-closing renumber would churn ~30 files + every `§17.x`/`§18.x` cross-ref | (a) full contiguous renumber; (b) move trailers to `20/21/22`; (c) move trailers to high slots `97/98/99` | (c) — minimal blast radius; trailers pinned permanently last (topics can grow to `96` without displacing them, so never rearranged again); `19` stays contiguous with `17/18`; all citers rewritten uniformly |
| D7 | Consistency review is structural **and** content | The user asked that "all coding standards are internally consistent" | (a) structural only (links/index/`§`-refs); (b) structural + content contradiction audit | (b) — fan-out audit of the topic references for contradictions/overlaps/stale guidance, plus structural resolution |

### D1 — Release kind is `patch`

Plan 3.5 modifies `.claude/` tooling only: a new `coding-standards` reference, a trailer renumber,
additive prose in `learning-capture`/`skill-creator`/`skill-review`, and a one-line CLAUDE.md
pointer. No public Swift symbol, macro, or `Package.swift` line changes. That is a `patch` under the
land-time semantic-versioning model (Plan 3.2), matching the 0.3.3 and 0.3.4 tooling-plan precedent.
The concrete `0.3.5` tag is computed at land from the current max tag `0.3.4` plus the patch bump.

### D2 — PR-wide recommendation is document-and-decide

The original recommendation #4 was to *evaluate* escalating always-invariant checks (`law-verify`,
`vision-consistency-review`) from manual/standalone to PR-wide gates. The scout confirmed there is
no `.github/workflows/` directory and that `gh-pr-review` is the project's PR gate, already invoking
`/verify --effort low`. Given (a) no existing CI infrastructure, (b) the paper's own caution against
PR-wide gates before a chain is solid, and (c) that both checks need Swift build context already
partially exercised by phase-level `/verify`, the verdict is:

> **Keep `law-verify` and `vision-consistency-review` at their current standalone/chained placement**
> (invoked within `phase-implement`'s verification, not as a blocking PR-wide gate). Record the
> escalation *trigger*: if a law or vision-consistency regression ever lands past a phase gate
> undetected, escalate that specific check to a PR-wide gate at that time.

Ref 19 carries this framework and verdict; `gh-pr-review` is not edited. This keeps recommendation #4
concrete and auditable without introducing CI the project has never carried.

### D3 — Escalation routing stays judgment (prose)

`learning-capture` today escalates a recurrence (script exit 2) to a prose hard-rule. The new rung
adds a second possible destination — a verification loop — and the choice between prose rule,
deterministic script (`/script-extract`), and judgment verification skill is itself a judgment. Per
the Repeatable-process principle, only steps that execute *identically every time* become scripts;
a routing judgment does not qualify. The rung is therefore prose guidance that reuses the existing
recurrence signal and points at the already-deterministic destination (`/script-extract`) for the
deterministic branch. No classifier script is added.

### D4 — Taxonomy in a new reference `19`

`coding-standards/references/` holds numbered topic docs (`01`…; Plan 3.3 adds `17`; Plan 3.4 adds
`18`). Both 17 and 18 are single-external-source references with wiki provenance notes. Following
that pattern, the verification-loop vocabulary — *Standalone / Embedded / Chained / PR-wide*,
*escalation signal*, *verification-trigger reliability* — lands in a new `19-VerificationLoops.md`,
cross-linked to 17 and 18, positioned as the last topic reference (the trailers, moved to `97/98/99`
in Phase 1, follow it). Folding it into 18 would mix two source papers in one reference and blur
provenance. CLAUDE.md gains only a one-line pointer (net growth ≤ 2 lines).

### D5 — Verification-trigger reliability is advisory

The paper's headline anti-pattern is an embedded verification step that never fires because the
skill's description or earlier instructions never pull it in. In `skill-review` this becomes a
should-fix finding: for a skill that *contains* an embedded verification step, check that the
skill's control flow reaches it and its description/body surfaces it. It mirrors the existing
advisory signals (graphy-ness → `workflow-promote`, scriptability → `script-extract`,
interface-over-examples) — reported in the verdict, never a blocking gate.

### D6 — Move only the three trailers

The reference series drifted: `14-References`, `15-Appendices`, and `16-RevisionHistory` are trailer
documents that belong last, but Plan 3.3/3.4 appended topic content (`17`, `18`) after them, and
`10`/`11` are pre-existing gaps from an earlier renumber. A full contiguous renumber (closing the
gaps, packing topics `01`–`14`) would touch ~30 files plus every in-file `§17.x`/`§18.x`
cross-reference — a large, error-prone churn for a patch. Instead, move only the three trailers to
the high slots `97`/`98`/`99`, leaving all topic numbers and the `10`/`11` gaps as they are. The
high numbers are deliberate: they leave a wide gap (topics can grow to `96`) so a future topic
reference is simply appended after `19` without ever displacing the trailers again — this is a
one-time move, not a recurring rearrangement. It restores the trailers-last convention, lets the
new `19-VerificationLoops` sit at the end of the topic block, and touches only two citers (the
`coding-standards/SKILL.md` index and this plan). All citers of a moved trailer are rewritten
uniformly (no archival carve-out); a `git grep` confirms none exist in the historical plans (they
cite only `17`/`18`, which do not move).

### D7 — Consistency review is structural and content

The user asked that "all coding standards are internally consistent." Phase 6 therefore runs a
two-part pass. **Structural:** the `coding-standards/SKILL.md` index lists every reference in order —
including the topic-reference section Phase 1 adds for the previously-unindexed `17`/`18`/`19`, with
the trailers last — every `references/NN-…` cross-link resolves, and every `§`-section reference
resolves (no dangling links after the trailer move). **Content:** the topic references are audited
in a fan-out for cross-document contradictions, overlapping guidance, and stale advice. Structural
fixes and trivial stale-reference fixes are applied in-plan; a substantive contradiction is logged as
a git-bug and deferred to keep the patch bounded.

---

## Phase 0 — Housekeeping & provenance

### Goal

Confirm a clean ledger, enforce the `0.3.4` hard dependency, ingest the source blog post into the
wiki as the provenance artifact, and record the bash/markdown code-review gate before any edits.

### Interfaces

- **Consumes:** git working tree; `git tag` list; the source blog URL; open git-bug list.
- **Produces:** a wiki provenance note; a provenance git-bug; a phase-ledger note recording the gate.

### Prerequisites

Plan 3.4 Phase (Commit & Tag) complete `[x]`; current max tag `0.3.4`.

### Steps

1. Run `git status` — confirm the working tree is clean except this plan file.
2. Run `git tag --list '0.3.*'` — confirm `0.3.4` is tagged. This is a **hard dependency**: if
   `0.3.4` is absent at implementation time, **HALT** and coordinate rather than tagging `0.3.5`
   against a missing base.
3. Ingest the source into the wiki via `/wiki-ingest`, capturing the transferable claims of
   *"Building verification loops in Claude Code with skills"*
   (`https://claude.com/blog/building-verification-loops-in-claude-code-with-skills`) as a source
   note, so every recommendation in Phases 2–5 traces to an auditable provenance page.
4. File a git-bug recording the external-citation provenance (mirroring Plan 3.3/3.4), noting it is
   accepted-and-deferred, not a blocker — the wiki ingest satisfies it.
5. List open git-bug issues (`git bug bug status:open`) — confirm no *new* conflicting bug against
   the recommendation areas (taxonomy, escalation ladder, verification-trigger, PR-wide framework,
   reference numbering).
6. Note in the phase ledger that all Plan 3.5 phases use `/markdown-review` (plus `/script-review`
   only if a script is touched) as their code-review gate (no Swift).

### Checklist

- [x] Working tree clean (except `plans/Plan3.5.md`)
- [x] `0.3.4` tag confirmed present (hard dependency); HALT-and-coordinate if absent
- [x] Source blog post ingested into the wiki as a provenance note
- [x] Provenance git-bug filed; acknowledged as accepted-and-deferred
- [x] No new conflicting bug against the recommendation areas
- [x] Ledger notes the bash/markdown gate for this plan

---

## Phase 1 — Reference renumbering (trailers last)

### Goal

Restore the trailers-last convention by moving the three trailer references to the end of the series,
so the new `19-VerificationLoops` (Phase 2) sits at the end of the topic block and the trailers
follow it (D6).

### Interfaces

- **Consumes:** `coding-standards/references/14-References.md`, `15-Appendices.md`,
  `16-RevisionHistory.md`; `coding-standards/SKILL.md` (the reference index — note its current
  state: the index has **no topic-reference section**, it runs from the macro-reference lists
  straight to an `### Appendices` block naming only `14/15/16`; refs `17-WorkflowRouteDiscipline`
  and `18-ContextEngineering` were added by Plans 3.3/3.4 as *files only* and appear nowhere in the
  index or its prose); a repo-wide `git grep` for trailer citers.
- **Produces:** `coding-standards/references/governance/02-References.md`, `98-Appendices.md`,
  `99-RevisionHistory.md`; an updated `coding-standards/SKILL.md` index that (a) adds a
  topic-reference section listing the previously-unindexed `17` and `18` (with a slot reserved for
  `19`, added in Phase 2) and (b) lists the trailers last, in order (`97/98/99`); every rewritten
  citer.

### Prerequisites

Phase 0 checklist all `[x]`.

### Steps

1. Run `git grep -nE '1[456]-(References|Appendices|RevisionHistory)'` across `.claude`, `CLAUDE.md`,
   and `plans` — enumerate every citer. (Established at plan time: only `coding-standards/SKILL.md`
   and this plan; the historical plans cite `17`/`18` only.)
2. `git mv` the three trailers to their new numbers: `14-References.md → 97-References.md`,
   `15-Appendices.md → 98-Appendices.md`, `16-RevisionHistory.md → 99-RevisionHistory.md`. Targets
   `97/98/99` are unused, so no temp-rename step is needed.
3. Repair the `coding-standards/SKILL.md` index in two parts (the index currently jumps from the
   macro-reference lists to an `### Appendices` block of `14/15/16` — refs `17`/`18` are not indexed
   at all):
   a. **Add the missing topic-reference section.** Insert a topic-reference list (before the
      trailer/Appendices block) that registers the previously-unindexed `17-WorkflowRouteDiscipline`
      and `18-ContextEngineering`, leaving `19-VerificationLoops` as the reserved final topic entry
      (added in Phase 2). This closes the pre-existing index gap so Phase 6's "every reference in
      order" criterion is achievable.
   b. **Fix the trailer block.** Rewrite the three `### Appendices` lines that named `14/15/16` to
      the new `97/98/99` numbers, keeping the trailers listed **last** and in order.
4. Rewrite every remaining citer of a moved trailer uniformly to its new number (no archival
   carve-out) — in practice this plan's own Consumes lines and any stragglers the grep surfaces.
5. Re-run the Step 1 `git grep` — confirm **zero** remaining references to `14/15/16-` trailer paths
   anywhere in `.claude`, `CLAUDE.md`, or `plans`.

### Checklist

- [x] All trailer citers enumerated via `git grep` before the move
- [x] `14/15/16 → 97/98/99` performed with `git mv` (history preserved); no collision
- [x] `coding-standards/SKILL.md` index gains a topic-reference section registering the previously-unindexed `17`/`18`; `19` slot reserved
- [x] `coding-standards/SKILL.md` index lists trailers last, in order (`97/98/99`)
- [x] Every trailer citer rewritten uniformly to the new number
- [x] Post-move `git grep` shows zero dangling `14/15/16-` trailer references
- [x] `markdown-review` run on all changed markdown; findings fixed

> **Template deviation (markdown/tooling-only phase).** The Swift gate items the plan-template
> Phase-1+ checklist mandates — `BuildProject` zero-warnings, `XcodeRefreshCodeIssuesInFile`,
> `swiftformat`/`swiftlint`, `/code-review` — are intentionally absent: this phase touches only
> markdown. `/markdown-review` (plus `/script-review` if a script is touched) is the code-review
> gate here (Global Constraints).

---

## Phase 2 — Taxonomy & PR-wide framework

### Goal

Lock the deployment-pattern vocabulary in a new reference, record the PR-wide decision framework and
verdict (D2), and add a single CLAUDE.md pointer so every later phase cites one canonical source
(recs #2, #4).

### Interfaces

- **Consumes:** `coding-standards/references/workflow/01-WorkflowRouteDiscipline.md` and
  `18-ContextEngineering.md` (for cross-link + numbering pattern); the `coding-standards/SKILL.md`
  reference index (as updated in Phase 1); `gh-pr-review/SKILL.md` (read-only, to describe current
  PR-gate behavior accurately); CLAUDE.md §Repeatable-process principle.
- **Produces:** `coding-standards/references/context/02-VerificationLoops.md` (four patterns + one project
  example each + the PR-wide decision framework + the recorded `law-verify`/`vision-consistency-review`
  verdict); a one-line CLAUDE.md pointer; cross-links to `17` and `18`; the `SKILL.md` index entry
  for `19` (before the `97/98/99` trailers).

### Prerequisites

Phase 1 checklist all `[x]`.

### Steps

1. Create `coding-standards/references/context/02-VerificationLoops.md` with a Purpose section, a provenance
   note (Anthropic blog, ingested wiki page from Phase 0), and a Table of Contents, mirroring the
   structure of refs 17 and 18.
2. Define the four deployment patterns, each anchored to exactly one concrete existing project
   example so no pattern is prose-only:

   | Pattern | When it fits | Project example |
   |---|---|---|
   | Standalone | Cross-cutting, optional checks invoked deliberately | `law-verify` |
   | Embedded | A single workflow's standard check that must always run | `git-commit`'s lint gate |
   | Chained | One skill hands off to the next at completion | `phase-implement → code-review → git-commit → phase-review` |
   | PR-wide | Team-wide enforcement on every PR | `gh-pr-review` (CI + `/verify`) |

3. Add the **escalation signal** subsection: a check run after every change has "earned a permanent
   home" — embed it, chain it, or (if deterministic) extract it to a script. Cross-link the
   escalation-ladder rung landing in Phase 3 and the Repeatable-process principle.
4. Add the **PR-wide decision framework** subsection and record the verdict from D2 verbatim: keep
   `law-verify` and `vision-consistency-review` at standalone/chained placement; document the
   escalation trigger (a law/vision regression landing past a phase gate) rather than wiring a gate
   now. State explicitly that `gh-pr-review` is unchanged by this plan.
5. Add a one-line pointer to the CLAUDE.md Repeatable-process principle (net growth ≤ 2 lines), e.g.:

   ```markdown
   > Verification loops have a deliberate placement (standalone / embedded / chained / PR-wide) and
   > an escalation signal. See `coding-standards` → `references/context/02-VerificationLoops.md`.
   ```

6. Cross-link `19` ↔ `17`/`18`, and add its entry to the topic-reference section of the
   `coding-standards/SKILL.md` index (created in Phase 1 Step 3a) as the final topic reference,
   immediately before the `97/98/99` trailers.

### Checklist

- [x] `19-VerificationLoops.md` created; all four patterns defined, each with one project example
- [x] Escalation-signal subsection present and cross-linked to the Phase 3 rung + Repeatable-process principle
- [x] PR-wide decision framework + recorded verdict present; states `gh-pr-review` is unchanged
- [x] CLAUDE.md pointer ≤ 1 sentence + 1 link; map does not grow beyond ~2 lines
- [x] `17`/`18` ↔ `19` cross-links present; `SKILL.md` index lists `19` before the trailers
- [x] `markdown-review` run on all changed markdown; findings fixed

> **Template deviation (markdown/tooling-only phase).** The Swift gate items the plan-template
> Phase-1+ checklist mandates — `BuildProject` zero-warnings, `XcodeRefreshCodeIssuesInFile`,
> `swiftformat`/`swiftlint`, `/code-review` — are intentionally absent: this phase touches only
> markdown. `/markdown-review` (plus `/script-review` if a script is touched) is the code-review
> gate here (Global Constraints).

---

## Phase 3 — Escalation ladder → verification loops

### Goal

Add a second rung to the `learning-capture` escalation ladder so a recurring correction can escalate
to an automated verification loop, not only to a prose hard-rule — routed by judgment (rec #1, D3).

### Interfaces

- **Consumes:** `learning-capture/SKILL.md` (Escalate-on-recurrence section); CLAUDE.md §Working
  guidelines (the `learnings.md`/escalation line) and §Repeatable-process principle;
  `19-VerificationLoops.md`; `script-extract` (destination for the deterministic branch).
- **Produces:** an extended Escalate-on-recurrence section in `learning-capture`; a one-clause
  CLAUDE.md addition to the existing escalation line; cross-links to `19` and `script-extract`.

### Prerequisites

Phase 2 checklist all `[x]`.

### Steps

1. In `learning-capture`'s Escalate-on-recurrence section, add a branch after the existing "promote
   to a hard rule" step: when the recurring correction is itself an enforceable *check*, escalate it
   to a verification loop instead of (or in addition to) a prose rule. Route by judgment:
   - **deterministic** (a mechanical rule a script can enforce) → `/script-extract`;
   - **judgment** (needs an agent to assess) → a verification skill placed via the ref-19 taxonomy
     (standalone / embedded / chained).
2. Keep the existing recurrence signal (script exit 2) and capture mechanism unchanged — the rung is
   additive prose that reuses the signal (D3). Add no classifier script.
3. Extend the CLAUDE.md §Working-guidelines escalation line with a single clause pointing at the new
   rung and ref 19, keeping net growth ≤ 1 line:

   ```markdown
   - … escalate a repeated lesson to a hard rule here and prune it from learnings; if the lesson is
     an enforceable check, capture it as a verification loop instead (deterministic → `/script-extract`,
     judgment → a verification skill; see `references/context/02-VerificationLoops.md`).
   ```

4. Cross-link the `learning-capture` rung to `19-VerificationLoops.md` (escalation-signal subsection)
   and to `script-extract`.

### Checklist

- [x] `learning-capture` Escalate-on-recurrence section gains the verification-loop rung with the two-way judgment route
- [x] Existing recurrence signal + capture mechanism unchanged (no new script)
- [x] CLAUDE.md escalation line extended by ≤ 1 clause, pointing at ref 19 + `/script-extract`
- [x] Cross-links to `19` and `script-extract` present
- [x] `markdown-review` run on all changed markdown; findings fixed

> **Template deviation (markdown/tooling-only phase).** The Swift gate items the plan-template
> Phase-1+ checklist mandates — `BuildProject` zero-warnings, `XcodeRefreshCodeIssuesInFile`,
> `swiftformat`/`swiftlint`, `/code-review` — are intentionally absent: this phase touches only
> markdown. `/markdown-review` (plus `/script-review` if a script is touched) is the code-review
> gate here (Global Constraints).

---

## Phase 4 — Loop-creation checklist

### Goal

Give `skill-creator` a deliberate placement lens and a loop-creation checklist so verification-type
skills are authored with the taxonomy in mind and without redundant reinvention (recs #2 lens, #5).

### Interfaces

- **Consumes:** `skill-creator/SKILL.md` (Skill Creation Process; the Step-4 interface-over-examples
  note added by Plan 3.4); `19-VerificationLoops.md`; the built-in `/verify` skill (referenced, not
  edited).
- **Produces:** a taxonomy placement lens + a five-step loop-creation checklist + a `/verify`-first
  anti-proliferation nudge in `skill-creator`, citing ref 19.

### Prerequisites

Phase 3 checklist all `[x]`.

### Steps

1. Add a placement-lens note to `skill-creator`'s process: when the skill being authored is a
   verification-type skill, decide its deployment pattern (standalone / embedded / chained / PR-wide)
   deliberately, citing ref 19. Do not restate the taxonomy — link it (interface-over-examples, Plan
   3.4).
2. Add a concise **five-step loop-creation checklist** (identify the most frequent manual follow-up →
   try built-in `/verify` first → write the procedure in plain English → implement via `skill-creator`
   or manual SKILL.md → invoke and iterate, then consider chaining). Keep it as a compact list that
   links ref 19 rather than duplicating it.
3. Add the **`/verify`-first anti-proliferation nudge**: before authoring a new verification skill,
   confirm the built-in `/verify` (or an existing review skill) does not already cover it — mirroring
   the anti-proliferation intent of `context-review`.
4. Confirm the addition is additive: the existing 6-step creation process and the Plan-3.4
   interface-over-examples note are unchanged.

### Checklist

- [x] `skill-creator` gains the taxonomy placement lens, citing ref 19 (no restatement)
- [x] Five-step loop-creation checklist added as a compact, linked list
- [x] `/verify`-first anti-proliferation nudge added
- [x] Existing creation process + interface-over-examples note unchanged (additive only)
- [x] `markdown-review` run on all changed markdown; findings fixed

> **Template deviation (markdown/tooling-only phase).** The Swift gate items the plan-template
> Phase-1+ checklist mandates — `BuildProject` zero-warnings, `XcodeRefreshCodeIssuesInFile`,
> `swiftformat`/`swiftlint`, `/code-review` — are intentionally absent: this phase touches only
> markdown. `/markdown-review` (plus `/script-review` if a script is touched) is the code-review
> gate here (Global Constraints).

---

## Phase 5 — Verification-trigger reliability

### Goal

Add an advisory `skill-review` finding that catches the paper's #1 anti-pattern: an embedded
verification step that never fires because the skill's flow or description never reaches it (rec #3,
D5).

### Interfaces

- **Consumes:** `skill-review/SKILL.md` and its `references/criteria.md` (the single source of truth
  for review dimensions); `19-VerificationLoops.md` (Embedded pattern).
- **Produces:** a new advisory should-fix finding in `criteria.md` (verification-trigger
  reliability), folded into the existing verdict shape.

### Prerequisites

Phase 4 checklist all `[x]`.

### Steps

1. Add a **verification-trigger reliability** finding to `skill-review/references/criteria.md`,
   scoped to skills that *contain* an embedded verification step: check that (a) the skill's control
   flow reaches the check, and (b) the description/body surfaces it so it is pulled in. Cite
   ref 19's Embedded pattern.
2. Make it advisory (should-fix), mirroring the existing complexity signals (graphy-ness →
   `workflow-promote`, scriptability → `script-extract`, interface-over-examples). It is reported in
   the verdict, never a new blocking gate (D5).
3. Confirm it merges into the existing verdict structure with no new dimension ordering churn and no
   change to fast/deep mode dispatch.
4. If `criteria.md` alone is the source of truth, confirm no `skill-signals.sh` change is needed
   (the finding is a review judgment, not a computed signal); leave the script unchanged.

### Checklist

- [x] `criteria.md` gains the verification-trigger reliability finding, scoped to embedded-check skills
- [x] Finding is advisory (should-fix); cites ref 19 Embedded pattern
- [x] Merges into the existing verdict; fast/deep dispatch unchanged
- [x] `skill-signals.sh` unchanged (confirmed not needed); no other skill dimension altered
- [x] `markdown-review` run on all changed markdown; findings fixed

> **Template deviation (markdown/tooling-only phase).** The Swift gate items the plan-template
> Phase-1+ checklist mandates — `BuildProject` zero-warnings, `XcodeRefreshCodeIssuesInFile`,
> `swiftformat`/`swiftlint`, `/code-review` — are intentionally absent: this phase touches only
> markdown. `/markdown-review` (plus `/script-review` if a script is touched) is the code-review
> gate here (Global Constraints).

---

## Phase 6 — Coding-standards consistency review

### Goal

Verify the whole `coding-standards` reference series is internally consistent after the trailer move
and the `19` addition — structurally (index/links/`§`-refs resolve) and in content (no
cross-document contradictions, overlaps, or stale guidance) (D7).

### Interfaces

- **Consumes:** every `coding-standards/references/*` doc; `coding-standards/SKILL.md` (index);
  repo-wide `references/NN-…` and `§NN.x` citers.
- **Produces:** structural fixes (dangling link / index / `§`-ref repairs) applied in-plan; a
  contradiction/overlap/stale-guidance report; git-bugs (`/log-bug`) for any substantive content
  contradiction deferred beyond patch scope.

### Prerequisites

Phase 5 checklist all `[x]`.

### Steps

1. **Structural.** Confirm the `coding-standards/SKILL.md` index lists every reference in order: the
   topic-reference section added in Phase 1 registers `17`/`18`/`19` (with `19` as the final topic
   entry), and the trailers (`97/98/99`) follow last. Run `git grep` for every `references/NN-…`
   citation repo-wide and confirm each resolves to an existing file; confirm every `§NN.x` section
   reference resolves. Fix any dangling link or index-order error in-plan.
2. **Content (fan-out).** Audit the topic references for cross-document contradictions, overlapping
   guidance, and stale advice — a parallel pass (e.g. `/parallel-agents` or per-reference agents),
   with `/markdown-review` on the changed markdown. Pay particular attention to `17`/`18`/`19`, which
   share the rightsizing/discipline theme and must not contradict one another.
3. Apply structural fixes and trivial stale-reference fixes directly. For any substantive content
   contradiction whose fix exceeds patch scope, file a git-bug via `/log-bug` and record it in the
   Open Questions rather than expanding this plan.
4. Record the review outcome (clean, or the deferred-bug list) in the phase ledger.

### Checklist

- [x] `coding-standards/SKILL.md` index verified: topic-reference section lists `17`/`18`/`19` (`19` final topic), trailers `97/98/99` last, all in order
- [x] Every `references/NN-…` citation resolves repo-wide (zero dangling); every `§NN.x` ref resolves
- [x] Content audit run across topic references (fan-out); `17`/`18`/`19` checked for mutual consistency
- [x] Structural + trivial-stale fixes applied in-plan; substantive contradictions logged as git-bugs
- [x] `markdown-review` run on all changed markdown; findings fixed

> **Template deviation (markdown/tooling-only phase).** The Swift gate items the plan-template
> Phase-1+ checklist mandates — `BuildProject` zero-warnings, `XcodeRefreshCodeIssuesInFile`,
> `swiftformat`/`swiftlint`, `/code-review` — are intentionally absent: this phase touches only
> markdown. `/markdown-review` (plus `/script-review` if a script is touched) is the code-review
> gate here (Global Constraints).

---

## Phase 7 — Exports, Docs, CHANGELOG

### Goal

Finalise documentation, refresh the skill graph, dogfood the new guidance, and record the CHANGELOG
entry.

### Prerequisites

Phase 6 checklist all `[x]`.

### Steps

1. Update `.claude/PROJECT.md` skill-configuration table with any changed skill roles
   (`learning-capture` gains the verification-loop rung; `skill-creator` gains the loop checklist +
   placement lens; `skill-review` gains the verification-trigger finding) and register ref 19 + the
   trailer renumber.
2. Regenerate the skill dependency graph via `/skill-graph` (new citation edges to
   `19-VerificationLoops.md`; the `learning-capture → script-extract` escalation edge).
3. Run `/context-review` — dogfood the changes: confirm CLAUDE.md remains a lean map (net growth ≤ 2
   lines, no duplicated skill procedures) and all skill `description:` fields stay WHEN-only, third
   person, ≤ 500 chars. Resolve all Must-fix items before proceeding.
4. Add a CHANGELOG entry per phase completed in this plan (including the trailer renumber).
5. Update the Evolution series progress table in CHANGELOG.md.

### Checklist

- [x] `.claude/PROJECT.md` reflects the updated skill roles, ref 19, and the trailer renumber
- [x] `/skill-graph` regenerated; new citation/escalation edges present
- [x] `/context-review` run (dogfooded); all Must-fix items resolved; CLAUDE.md still a lean map
- [x] Stale skill references removed from CLAUDE.md
- [x] CHANGELOG entries added for all phases
- [x] Evolution table updated
- [x] All new public symbols have doc comments — **N/A** (no Swift; plan adds no public symbols)
- [x] New skills created (invoked `skill-creator`); CLAUDE.md updated if needed — **N/A** (this plan extends existing skills and adds a reference, creating no new skill)
- [x] CLAUDE.md overview-table reference docs updated — **N/A** (no API change; the only reference-doc addition is ref 19, pointed to from the Repeatable-process principle)
- [x] `markdown-review` run on all changed markdown; findings fixed

> **Template deviation (markdown/tooling-only phase).** The Swift gate items the plan-template
> Phase-1+ checklist mandates — `BuildProject` zero-warnings, `XcodeRefreshCodeIssuesInFile`,
> `swiftformat`/`swiftlint`, `/code-review` — are intentionally absent: this phase touches only
> markdown (`/context-review` is dogfooded here as an additional gate). `/markdown-review` is the
> code-review gate (Global Constraints).

---

## Phase 8 — Commit & Tag

### Goal

Create the release commit; the concrete `0.3.5` tag is computed at land from the declared release
kind (`patch`) on top of the current max tag `0.3.4` (Plan 3.2 land-time versioning).

### Prerequisites

Phase 7 checklist all `[x]`.

### Steps

1. `git status` — confirm the working tree is clean.
2. Stage any files not yet committed.
3. Commit with message:

   ```text
   Plan 3.5 · Phase 8 — Commit & Tag

   Import Anthropic's verification-loop guidance into the skill tooling: a deployment-pattern
   taxonomy reference (standalone / embedded / chained / PR-wide) with a recorded PR-wide
   decision framework, an escalation-ladder rung in learning-capture routing recurrences to
   verification loops, a five-step loop-creation checklist in skill-creator, and an advisory
   verification-trigger reliability finding in skill-review. Also restores the trailers-last
   reference-numbering convention (14/15/16 → 97/98/99) and runs a coding-standards
   consistency review. No Swift changes; gh-pr-review behavior unchanged.

   Co-Authored-By: Claude Opus 4.8 <noreply@anthropic.com>
   ```

4. The land-time tagger assigns the concrete version from the declared release kind (`patch`),
   producing `0.3.5` on top of `0.3.4`, tagged on the master merge commit (per `gh-pr-merge`).

### Checklist

- [x] Working tree clean
- [x] Commit created with correct message format
- [x] Release kind (`patch`) recorded; land-time tag computes to `0.3.5`
- [ ] `git describe --tags HEAD` == `0.3.5` after land — deferred: verified post-merge by `gh-pr-merge` when the land-time tag is created (Step 14 landing is out of scope for this unattended phase run)

---

## Open Questions

- **OQ1 — Should the `verify` workflow learn the taxonomy vocabulary?** The deep multi-dimensional
  `verify` workflow could reference the four deployment patterns when reporting, but this plan scopes
  the vocabulary to `skill-review` + ref 19. Deferred: revisit if the taxonomy proves useful as a
  reporting lens in `verify`.
- **OQ2 — Escalation-ladder blast radius.** The Phase 3 rung is judgment guidance. Open sub-question:
  if mis-routing (deterministic ↔ judgment) recurs in practice, does a *checklist* (not a classifier
  script) belong in ref 19 to tighten the judgment? Resolve from real usage, not speculatively.
- **OQ3 — PR-wide escalation trigger.** D2 records the trigger (a law/vision regression landing past a
  phase gate) but not a mechanism to *detect* that it happened. Open sub-question: is the existing
  phase-review + `/verify` chain sufficient to surface such an escape, or would a lightweight
  post-land audit be warranted? Deferred; out of scope for a document-and-decide plan.
- **OQ4 — Residual numbering gaps.** After Plan 3.5, the series has gaps at `10`, `11`, and the
  vacated `14`/`15`/`16`. This plan deliberately leaves them (D6). Open sub-question: is a future
  full contiguous renumber worth its blast radius, or do the gaps cost nothing in practice? Any
  substantive content contradiction the Phase 6 review defers is tracked here as a git-bug.

---

## Implementation History

*Populated as phases land.*
