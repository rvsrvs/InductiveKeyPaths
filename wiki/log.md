# Ingest Log

Append-only record of wiki updates. Latest entry first.

---

## 2026-07-16 — Ingest X Article (Claude Code harness/loop engineering)

**Source:** [X Article by @ArchiveExplorer](https://x.com/i/article/2070935503793184768) —
"Loop and Harness engineering: 7 files, 5 steps" (2026-06-28), via tweet
`https://x.com/ArchiveExplorer/status/2071192832455430283`. Fetched through the configured `xapi`
MCP path (xurl → api.x.com `/2/tweets` with `tweet.fields=article`).

**New namespace:** `Tooling` (added to `llm-wiki.yml`) — agent-engineering notes, off the optics topic.

**Pages created (6):**
- [[Tooling/_index]] — new hub
- [[Tooling/Claude-Code-Harness-Loop]] — overview: harness vs loop, harness-first ordering
- [[Tooling/Claude-Code-Harness-Files]] — the 7 `.claude/` files
- [[Tooling/Agent-Loop-Pattern]] — 5 loop pieces + 3 failure modes
- [[People/ArchiveExplorer]] — author entity
- [[Reference/Claude-Code-Tooling-Repos]] — repo/paper catalogue (star counts unverified)

**Pages updated (4):** [[index]] (Tooling section), [[People/_index]], [[Reference/_index]] (routing
lines), `llm-wiki.yml`.

**Confidence note:** star counts and arXiv id `2606.10209` transcribed verbatim; flagged as unverified
source claims. Structural advice (layer separation, fresh-context verify, prune memory) is the durable
takeaway.

---

## 2026-07-12 — Initial scaffold

**Sources ingested:** `Vision.md`, `VisionSupplement.md`

**Pages created (14):**
- Core types: [[InductiveKeyPath]], [[InductiveCasePath]], [[KeyPathElement]], [[DependentTypes]]
- Optics: [[Lens]], [[Prism]], [[AffineTraversal]]
- Macros: [[MacroSystem]]
- Theory: [[CategoryTheory]], [[GADT]], [[LensLaws]], [[PrismLaws]], [[OpticsAlgebra]]
- Planning: [[PlanSeries]]

---

## 2026-07-15 — Re-ingest Vision.md (plan ordering fix)

**Source:** `Vision.md`

**Corrections (plan ordering diverged from initial 2026-07-12 ingest):**
- [[PlanSeries]] — Fixed plan 3/4/5 order: Plan 3 = InductiveWritableKeyPath, Plan 4 = InductiveTraversal, Plan 5 = InductiveAffineTraversal (was reversed)
- [[AffineTraversal]] — Updated plan number: Plan 3 → Plan 5; `InductiveTraversal` table ref Plan 5 → Plan 4
- [[Lens]] — Updated WritableLensTypes plan ref: Plan 4 → Plan 3
- [[index]] — Updated AffineTraversal description: Plan 3 → Plan 5

**New content appended:**
- [[InductiveKeyPath]] — Added "Why: the KeyPath erasure problem" and "The Two Tiers" sections
- [[DependentTypes]] — Added `Never` conformance to `InductiveTypes` (`typealias Next = Self`)

**Not yet ingested:**
- `GeneralizedAlgebraicDataTypes.md` — [[GADT]] page covers the high-level encoding from Vision docs only; ingest this file to fill in embedded-Swift GADT details (`IKPBranch`/`IKPLeaf` generic structs, structural superpath without `Array`)
- `Plan2.md` — [[PlanSeries]] page has the roadmap summary; ingest Plan2.md to capture detailed phase design decisions
- `CHANGELOG.md` — useful for updating [[PlanSeries]] with exact completion dates
