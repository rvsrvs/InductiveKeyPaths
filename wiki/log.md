---
type: reference
created: 2026-07-12
updated: 2026-07-18
source: manual
---

# Ingest Log

Append-only record of wiki updates. Latest entry first.

---

## 2026-07-18 — SE-0283 + Parameter Packs future directions

**Sources:** SE-0283 proposal + Future directions sections of SE-0393/0398/0399/0408.

**Pages created (2):**
- [[Content/SE-0283-Tuples-Equatable-Comparable-Hashable]] — structural EHC intent; runtime magic; accepted → revised/reverted; link to nominal lift
- [[Content/Parameter-Packs-Future-Directions]] — pack enums, stored property packs, concrete/mixed tuple expansion, projection, structural conformances, multi-pack, guard let

**Pages updated:** [[TypeTheory/Parameter-Packs]], SE-0393/0398/0399/0408 relateds, Content/Learning hubs, [[index]], [[log]]

**Confidence:** high for SE-0283 text + listed futures; medium for “what ships when” on open items.

---

## 2026-07-18 — Ingest parameter packs (SE-0393–0408), Tuple lift angle

**Sources:** SE-0393, SE-0398, SE-0399, SE-0408 (swift-evolution).

**Angle:** structural product `(repeat each T)` → nominal `Tuple<each T>` / `ZipSequence<each S>` so packs gain extensions and conformances.

**Pages created (5):**
- [[TypeTheory/Parameter-Packs]] — hub: packs ≠ tuples; abstract tuple; nominal lift; capability ladder
- [[Content/SE-0393-Parameter-Packs]] — function packs; rejected packs-as-tuples
- [[Content/SE-0398-Variadic-Generic-Types]] — type-level packs; stored abstract tuples
- [[Content/SE-0399-Tuple-of-Value-Pack-Expansion]] — expand abstract tuple values
- [[Content/SE-0408-Pack-Iteration]] — for-in; elementwise ==

**Pages updated:**
- [[Content/Generics-Manifesto-Major-Extensions]] — modern landing of variadic/structural wishlist
- [[TypeTheory/ProductCoproduct]] — variable-arity products
- [[People/Holly-Borla]], [[People/Slava-Pestov]]
- Hubs: Content, TypeTheory, Learning · [[index]] · [[log]]

**Skipped / deferred:**
- SE-0283 tuple EHC history as full page
- Pack enums follow-up; stored property packs; concrete-tuple expansion futures
- Stdlib `zip` implementation archaeology

**Confidence:** high (full proposal text).

---

## 2026-07-18 — Generics Manifesto side chapters (full body)

**Source:** [GenericsManifesto.md](https://github.com/apple/swift/blob/main/docs/GenericsManifesto.md) (non-existential chapters expanded).

**Pages created (9):**
- [[Content/Generics-Manifesto-Removing-Restrictions]]
- [[Content/Generics-Manifesto-Parameterized-Declarations]]
- [[Content/Generics-Manifesto-Minor-Extensions]]
- [[Content/Generics-Manifesto-Major-Extensions]]
- [[Content/Generics-Manifesto-Syntactic-Improvements]]
- [[Content/Generics-Manifesto-Maybe]]
- [[Content/Generics-Manifesto-Unlikely]]
- [[Content/Generics-Manifesto-Associated-Type-Inference]]
- [[TypeTheory/Higher-Kinded-Types]] — deep note for HKT / Functor / Swift gap

**Pages updated:**
- [[Content/Swift-Generics-Manifesto]] — hub table of side chapters
- [[TypeTheory/Monad]] — HKT pointer
- Hubs: [[Content/_index]], [[TypeTheory/_index]], [[Learning/_index]]
- [[index]], [[log]]

**Confidence:** high (mapped from manifesto text; SE landings noted where known; variadic packs noted as post-manifesto without full SE ingest).

---

## 2026-07-18 — Draft TypeTheory/Swift-Existential-Evolution

**Source:** repo `HistoryOfProtocols.md` (ObjC → Swift narrative) + existing wiki SE/manifesto stack.

**Pages created (1):**
- [[TypeTheory/Swift-Existential-Evolution]] — chronological evolution; timeline table; IKP map; source chain

**Pages updated:**
- `HistoryOfProtocols.md` — pointer to canonical wiki page
- [[TypeTheory/Opaque-Types]], [[TypeTheory/Existential-Types]], [[GADT]]
- [[Content/TSPL-Opaque-and-Boxed-Protocol-Types]], [[Content/Swift-Generics-Manifesto]], [[Content/SE-0244-Opaque-Result-Types]]
- Hubs: [[TypeTheory/_index]], [[Learning/_index]]
- [[index]], [[log]]

**Confidence:** high (draft from local narrative + already-ingested SEs; fixed compressed 5.7 story to include 0346/0353).

---

## 2026-07-18 — Ingest SE-0244 + Generics Manifesto

**Sources:**
- [SE-0244](https://github.com/swiftlang/swift-evolution/blob/main/proposals/0244-opaque-result-types.md) — Opaque Result Types (Swift 5.1)
- [GenericsManifesto.md](https://github.com/apple/swift/blob/main/docs/GenericsManifesto.md) — Doug Gregor (2016 → living docs)

**Pages created (3):**
- [[Content/SE-0244-Opaque-Result-Types]] — `some` returns, reverse generics, identity, futures → any
- [[Content/Swift-Generics-Manifesto]] — complete-generics catalogue; generalized existentials + opening map to SE stack
- [[People/Doug-Gregor]] — manifesto / SE-0244 / SE-0352 author

**Pages updated:**
- [[TypeTheory/Opaque-Types]] — evolution anchors; SE-0244 callout
- [[Content/Groff-Improving-UI-of-Generics-2019]] — manifesto + SE-0244 as siblings
- [[People/Joe-Groff]] — SE-0244 co-author
- [[Content/SE-0309-Unlock-Existentials]], [[Content/SE-0352-Implicit-Open-Existentials]], [[Content/SE-0157-Recursive-Protocol-Constraints]], [[Content/SE-0335-Existential-Any]], [[Content/TSPL-Opaque-and-Boxed-Protocol-Types]]
- Hubs: [[Content/_index]], [[People/_index]], [[Learning/_index]]
- [[index]], [[log]]

**Skipped / deferred:**
- Full manifesto non-existential chapters as separate pages (conditional conformances, HKT, …)
- SE-0095 `P1 & P2` / SE-0156 subclass existentials as full ingests
- Explicit synthesis page *Swift Existential Evolution* (now unblocked; not created this commit)

**Confidence:** high (official proposal + manifesto markdown).

---

## 2026-07-18 — Ingest WWDC22 Design protocol interfaces (110353)

**Source:** [wwdcnotes.com](https://wwdcnotes.com/documentation/wwdc22-110353-design-protocol-interfaces-in-swift/) +
[Apple session](https://developer.apple.com/videos/play/wwdc2022/110353/) transcript —
Slava Pestov, *Design protocol interfaces in Swift*, WWDC 2022 session 110353.

**Pages created (2):**
- [[Content/WWDC22-Design-Protocol-Interfaces]] — produce/consume erasure; constrained some/any; same-type Feed/Crop
- [[People/Slava-Pestov]] — speaker entity

**Pages updated (8 content + 3 hubs + index/log):**
- [[Content/WWDC22-Embrace-Swift-Generics]] — companion link
- [[TypeTheory/Opaque-Types]] — PAT erasure + constrained results
- [[Content/SE-0309-Unlock-Existentials]], [[Content/SE-0346-Primary-Associated-Types]], [[Content/SE-0353-Constrained-Existentials]], [[Content/SE-0352-Implicit-Open-Existentials]]
- [[Content/TSPL-Opaque-and-Boxed-Protocol-Types]] — evolution companion row
- [[People/Holly-Borla]]
- Hubs: [[Content/_index]], [[People/_index]], [[Learning/_index]]
- [[index]], [[log]]

**Skipped / deferred:**
- Separate learning exercise recreating the farm Crop/Feed protocols
- Deep dive page solely on same-type requirements (folded into this note)

**Confidence:** high (official transcript + community notes; completes WWDC22 generics pair).

---

## 2026-07-18 — Ingest WWDC22 Embrace Swift generics (110352)

**Source:** [wwdcnotes.com](https://wwdcnotes.com/documentation/wwdc22-110352-embrace-swift-generics/) +
[Apple session](https://developer.apple.com/videos/play/wwdc2022/110352/) transcript —
Holly Borla, *Embrace Swift generics*, WWDC 2022 session 110352.

**Pages created (2):**
- [[Content/WWDC22-Embrace-Swift-Generics]] — workflow, polymorphism, some/any, box, IKP map
- [[People/Holly-Borla]] — speaker; SE-0335 author

**Pages updated (5 content + 4 hubs + index/log):**
- [[TypeTheory/Opaque-Types]] — WWDC22 pedagogy block
- [[Content/SE-0335-Existential-Any]] — author + talk cross-link
- [[Content/SE-0352-Implicit-Open-Existentials]] — unbox teaching model
- [[Content/TSPL-Opaque-and-Boxed-Protocol-Types]] — evolution companion row
- [[Content/Groff-Improving-UI-of-Generics-2019]] — WWDC22 realization
- [[People/Joe-Groff]] — related link
- Hubs: [[Content/_index]], [[People/_index]], [[TypeTheory/_index]], [[Learning/_index]]
- [[index]], [[log]]

**Skipped / deferred:**
- Full ingest of companion session *Design protocol interfaces in Swift*
- Sample farm code as a Learning exercise page
- Video timestamps / screenshot assets

**Confidence:** high (official transcript + community notes; aligns with existing SE stack).

---

## 2026-07-18 — Ingest Rijke Introduction to HoTT (2019)

**Source:** [hott-intro-rijke.pdf](https://hott.github.io/HoTT-2019/images/hott-intro-rijke.pdf) —
Egbert Rijke, *Introduction to Homotopy Type Theory*, CMU HoTT Summer School, August 2019 (134 pp., CC BY-NC-SA 4.0).

**Pages created (5):**
- [[Content/Rijke-Introduction-to-HoTT-2019]] — structure, core notions, IKP map
- [[People/Egbert-Rijke]] — author entity
- [[TypeTheory/Homotopy-Type-Theory]] — HoTT landing / interpretation table
- [[TypeTheory/Identity-Types]] — Id, path induction, ap, transport
- [[TypeTheory/Contractible-Types]] — is-contr, ≃, truncation ladder, DependentTypes link

**Pages updated (4 content + 4 hubs + index/log):**
- [[DependentTypes]] — formal is-contr citation
- [[TypeTheory/ProductCoproduct]] — MLTT Σ/+/× table from Rijke
- [[TypeTheory/Existential-Types]] — open Σ vs PL ∃
- [[CategoryTheory]] — path groupoid vs FreeKeyPath (non-identification)
- Hubs: [[Content/_index]], [[TypeTheory/_index]], [[People/_index]], [[Learning/_index]]
- [[index]], [[log]]

**Skipped / deferred:**
- Full circle / fundamental cover (synthetic homotopy) as separate pages
- Groups & Rezk categories chapter
- People/page for Univalent Foundations Program / HoTT Book as standalone ingest
- Exercises and Mac Lane pentagon detail

**Confidence:** high (full PDF text extract; theory pages compressed to IKP-relevant core).

---

## 2026-07-18 — Ingest SE-0280 Enum Cases as Protocol Witnesses

**Source:** [SE-0280](https://github.com/swiftlang/swift-evolution/blob/main/proposals/0280-enum-cases-as-protocol-witnesses.md) —
*Enum cases as protocol witnesses* (Suyash Srijan; review John McCall). **Implemented Swift 5.3**.

**Pages created (1):**
- [[Content/SE-0280-Enum-Cases-as-Protocol-Witnesses]] — static var/func matching rules, examples, resilience, prism/CaseKeyPath map

**Pages updated (4 content + 3 hubs + index/log):**
- [[Prism]] — cases as embed factories
- [[Optics/CaseKeyPath]] — SE-0280 complementary to CaseKeyPath extract/compose
- [[Reference/swift-case-paths]] — language foundation note
- Hubs: [[Content/_index]], [[Optics/_index]], [[Reference/_index]]
- [[index]], [[log]]

**Skipped / deferred:**
- Full witness-matching manifesto as separate ingest
- People page for Suyash Srijan
- `case eight()` vs `static func eight()` historical edge cases

**Confidence:** high (short accepted SE; direct prism embed analogy).

---

## 2026-07-18 — Ingest SE-0233 AdditiveArithmetic

**Source:** [SE-0233](https://github.com/swiftlang/swift-evolution/blob/main/proposals/0233-additive-arithmetic-protocol.md) —
*Make Numeric refine a new AdditiveArithmetic protocol* (Richard Wei; review Chris Lattner).
**Implemented Swift 5.0**.

**Pages created (1):**
- [[Content/SE-0233-AdditiveArithmetic]] — motivation (vectors), protocol surface, Numeric refine, algebra map, IKP/optics note

**Pages updated (3 content + 2 hubs + index/log):**
- [[TypeTheory/Monoid]] — AdditiveArithmetic / group vs monoid vs Numeric; name collision with optics Monoidal
- [[Content/SE-0157-Recursive-Protocol-Constraints]] — later numeric hierarchy pointer
- Hubs: [[Content/_index]], [[TypeTheory/_index]]
- [[index]], [[log]]

**Skipped / deferred:**
- People pages for Richard Wei / Chris Lattner
- MultiplicativeArithmetic alternative as a design page
- Tensor/ML library examples beyond proposal motivation

**Confidence:** high (short accepted SE; clear monoid/group mapping).

---

## 2026-07-18 — Ingest SE-0157 Recursive Protocol Constraints

**Source:** [SE-0157](https://github.com/swiftlang/swift-evolution/blob/main/proposals/0157-recursive-protocol-constraints.md) —
*Support recursive constraints on associated types* (Gregor, Sadun, Zheng; review
John McCall). **Implemented Swift 4.1**.

**Pages created (1):**
- [[Content/SE-0157-Recursive-Protocol-Constraints]] — `SubSequence: Sequence`, stdlib adoption, source/ABI, IKP vs value recursion

**Pages updated (4 content + 2 hubs + index/log):**
- [[TypeTheory/Opaque-Types]] — SE-0157 section (before SE-0346)
- [[InductiveKeyPath]] — value-level vs type-level recursive constraints
- [[Content/SE-0346-Primary-Associated-Types]] — depends on honest Sequence hierarchy
- [[Optics/Traversal]] — Collection nesting relies on SE-0157
- Hubs: [[Content/_index]], [[TypeTheory/_index]]
- [[index]], [[log]]

**Skipped / deferred:**
- Full per-type stdlib associated-type table (summarised)
- People pages for Gregor / Sadun / Zheng
- SE-0142 associated-types constraints as separate ingest

**Confidence:** high (short accepted SE; classic Sequence.SubSequence example).

---

## 2026-07-18 — Re-ingest Groff Improving the UI of Generics (full OP)

**Source:** [Improving the UI of generics](https://forums.swift.org/t/improving-the-ui-of-generics/22814)
(Joe Groff, 2019-04) — **full original post** (URL without section anchor; expands prior partial ingest).

**Pages created:** none (page already existed)

**Pages updated:**
- [[Content/Groff-Improving-UI-of-Generics-2019]] — section map; feature matrix; reverse-generics notation; generalized-existential limits; `extension any P`; angle-bracket blindness walkthrough
- [[People/Joe-Groff]] — fuller description
- Hub routing line [[Content/_index]]; [[log]]

**Still skipped:**
- Thread replies (99+ posts)
- SE-0244 / Generics Manifesto as dedicated pages

**Confidence:** high for OP content; page is now a complete section-by-section digest of the vision post.

---

## 2026-07-18 — Ingest Groff Improving the UI of Generics (partial / anchor)

**Source:** same thread with
`#heading--directly-expressing-constraints` (first pass). Created
[[Content/Groff-Improving-UI-of-Generics-2019]] + [[People/Joe-Groff]] and linked SE-0346/0335/Opaque-Types/TSPL.

---

## 2026-07-18 — Ingest Debusmann Existential Types slides

**Source:** [ExistentialTypes.slides.pdf](https://www.ps.uni-saarland.de/courses/seminar-ws02/ExistentialTypes.slides.pdf) —
Ralph Debusmann, Programming Systems Lab, Universität des Saarlandes (seminar WS 2002);
TAPL-oriented lecture slides (~42 content pages).

**Pages created (1):**
- [[Content/Debusmann-Existential-Types-Slides]] — T-PACK/T-UNPACK, ∀-encoding of ∃, parametricity, ADT vs objects, IKP map

**Pages updated (3 content + 3 hubs + index/log):**
- [[TypeTheory/Existential-Types]] — TAPL rules, encoding, ADT/object packaging section
- [[Content/Mitchell-Plotkin-Abstract-Types-Existential-1988]] — pedagogical companion link
- [[GADT]] — object-style box vs ADT-style Plan 6
- Hubs: [[Content/_index]], [[Learning/_index]] (routing pointer to Content page), [[TypeTheory/_index]]
- [[index]], [[log]]

**Skipped / deferred:**
- Full counter/object method encodings line-by-line
- People page for Ralph Debusmann
- Separate Pierce TAPL book ingest

**Confidence:** high for pack/open rules and ADT/object tradeoff (standard TAPL material); medium for
historical seminar context (WS 2002, not a peer-reviewed paper).

---

## 2026-07-18 — Ingest SE-0346 Primary Associated Types

**Source:** [SE-0346](https://github.com/swiftlang/swift-evolution/blob/main/proposals/0346-light-weight-same-type-syntax.md) —
*Lightweight same-type requirements for primary associated types*
(Yaskevich, Borla, Pestov; review John McCall). **Implemented Swift 5.7**.

**Pages created (1):**
- [[Content/SE-0346-Primary-Associated-Types]] — PAT declaration, use sites, opaque results, vs SE-0353, IKP

**Pages updated (5 content + 2 hubs + index/log):**
- [[TypeTheory/Opaque-Types]] — SE-0346 section before SE-0353
- [[KeyPathElement]] — protocol `<Root, Value>` as SE-0346 PATs
- [[GADT]] — stack table +0346
- [[Content/SE-0353-Constrained-Existentials]] — foundation link to 0346
- [[Content/TSPL-Opaque-and-Boxed-Protocol-Types]] — evolution stack row
- Hubs: [[Content/_index]], [[TypeTheory/_index]]
- [[index]], [[log]]

**Skipped / deferred:**
- Stdlib adoption of `Sequence<Element>` etc. (out of proposal scope)
- People pages for Yaskevich / Pestov / McCall
- Named-AT syntax / generic-protocols future directions as pages

**Confidence:** high (accepted SE; directly matches IKP protocol spelling).

---

## 2026-07-18 — Ingest Mitchell–Plotkin Abstract Types Have Existential Type

**Source:** [Abstract_existential.pdf](https://homepages.inf.ed.ac.uk/gdp/publications/Abstract_existential.pdf) —
John C. Mitchell & Gordon D. Plotkin, *Abstract Types Have Existential Type*,
ACM TOPLAS 10(3):470–502 (July 1988); earlier POPL 1985.

**Pages created (3):**
- [[Content/Mitchell-Plotkin-Abstract-Types-Existential-1988]] — data algebra, pack/abstype, SOL, formulas-as-types, IKP map
- [[People/John-C-Mitchell]] · [[People/Gordon-Plotkin]]

**Pages updated (3 content + 3 hubs + index/log):**
- [[TypeTheory/Existential-Types]] — expanded Mitchell–Plotkin section from the PDF
- [[Content/Wikipedia-Existential-Types]] — primary PDF link
- [[GADT]] — pack/open dual for `.branch`
- Hubs: [[Content/_index]], [[People/_index]], [[TypeTheory/_index]] (routing already covers Existential-Types)
- [[index]], [[log]]

**Skipped / deferred:**
- Full appendix definition of SOL (reduction rules dump)
- Representation-independence follow-ups cited as [52]/[55] in the paper
- Section 5 programming examples catalogue

**Confidence:** high for slogans, pack/abstype rules, and SOL’s place vs System F (from the PDF text);
medium for fine operational-semantics details not re-verified against modern System F literature.

---

## 2026-07-18 — Ingest SE-0353 Constrained Existentials

**Source:** [SE-0353](https://github.com/swiftlang/swift-evolution/blob/main/proposals/0353-constrained-existential-types.md) —
*Constrained Existential Types* (Robert Widmann; review Joe Groff). **Implemented Swift 5.7**.

**Pages created (1):**
- [[Content/SE-0353-Constrained-Existentials]] — `any P<Args>`, member unlock, variance, IKP `<Next, Value>`

**Pages updated (5 content + 2 hubs + index/log):**
- [[TypeTheory/Opaque-Types]] — SE-0353 section (desugar, append example, invariance)
- [[KeyPathElement]] — bare vs constrained existential table row
- [[GADT]] — SE stack table +0353
- [[Content/TSPL-Opaque-and-Boxed-Protocol-Types]] — evolution stack row
- [[Content/SE-0309-Unlock-Existentials]], [[Content/SE-0352-Implicit-Open-Existentials]] — cross-links
- Hubs: [[Content/_index]], [[TypeTheory/_index]]
- [[index]], [[log]]

**Skipped / deferred:**
- SE-0346 primary associated types as its own full ingest
- Generalized constraint / `any Collection<some View>` future directions as pages
- Runtime layout / back-deployment matrix

**Confidence:** high (accepted SE; matches IKP source spelling `any InductiveKeyPathElement<Next, Value>`).

---

## 2026-07-18 — Ingest nLab existential type

**Source:** [ncatlab.org/nlab/show/existential+type](https://ncatlab.org/nlab/show/existential+type) —
**HTTP 404** (no page with that title as of 2026-07-18). Ingested **related** nLab entries instead:
[dependent sum type](https://ncatlab.org/nlab/show/dependent+sum+type),
[existential quantifier](https://ncatlab.org/nlab/show/existential+quantifier),
plus pointers to [System F](https://ncatlab.org/nlab/show/System+F) and [polymorphism](https://ncatlab.org/nlab/show/polymorphism).

**Pages created (1):**
- [[Content/nLab-Existential-Type]] — 404 note, related-page table, Σ / ‖Σ‖ / PL-any trichotomy, IKP map

**Pages updated (4 content + 2 hubs + index/log):**
- [[TypeTheory/Existential-Types]] — full nLab section (Σ rules sketch, truncation, three notions)
- [[Content/Wikipedia-Existential-Types]] — nLab companion warning
- [[DependentTypes]] — Σ row in contrast table
- Hubs: [[Content/_index]], [[TypeTheory/_index]]
- [[index]], [[log]]

**Skipped / deferred:**
- Full positive/negative Σ inference-rule dump (summarised only)
- Separate TypeTheory page solely for dependent sum
- Categorical semantics / Frobenius reciprocity deep dive

**Confidence:** high that the requested URL 404s and that Σ + existential quantifier are the nLab homes;
high for the trichotomy as a *reading map*; medium for equating any specific PL package encoding with a
particular truncation of Σ (languages differ).

---

## 2026-07-18 — Ingest Wikipedia Existential type

**Source:** [Existential type](https://en.wikipedia.org/wiki/Existential_type) — **redirects** to
[Type system § Existential types](https://en.wikipedia.org/wiki/Type_system#Existential_types)
(plus ∀/∃ row in the polymorphism type table on the same page). Fetched via MediaWiki API wikitext.

**Pages created (2):**
- [[Content/Wikipedia-Existential-Types]] — source note (redirect), claims table, Swift map
- [[TypeTheory/Existential-Types]] — ∃ vs ∀, ADT/modules example, Mitchell–Plotkin, pack/open, IKP

**Pages updated (4 content + 2 hubs + index/log):**
- [[TypeTheory/Opaque-Types]] — theory dual pointer at top
- [[GADT]] — Mitchell–Plotkin slogan on `.branch`
- [[DependentTypes]] — contrast ∃ vs DependentTypes direction of dependency
- [[Content/SE-0335-Existential-Any]], [[Content/SE-0352-Implicit-Open-Existentials]] — theory cross-links
- Hubs: [[Content/_index]], [[TypeTheory/_index]]
- [[index]], [[log]]

**Skipped / deferred:**
- Full System F / second-order λ formal rules beyond article summary
- Separate pages for Mitchell or Plotkin as People entities
- Dependent sum (Σ) deep dive beyond the contrast bullet

**Confidence:** high for the short Wikipedia section’s core claims; medium for edge comparisons
(Σ vs classical ADT ∃) — flagged as related, not equated.

---

## 2026-07-18 — Ingest SE-0352 Implicit Open Existentials

**Source:** [SE-0352](https://github.com/swiftlang/swift-evolution/blob/main/proposals/0352-implicit-open-existentials.md) —
*Implicitly Opened Existentials* (Doug Gregor; review Joe Groff). **Implemented Swift 5.7**;
flag `ImplicitOpenExistentials` (Swift 6 language mode).

**Pages created (1):**
- [[Content/SE-0352-Implicit-Open-Existentials]] — trap, open-at-call model, erasure rules, IKP mapping

**Pages updated (5 content + 2 hubs + index/log):**
- [[TypeTheory/Opaque-Types]] — SE-0352 section; soften “cannot call generics” bullet
- [[GADT]] — third row in SE stack table (open into generics, not unbox storage)
- [[KeyPathElement]] — SE-0352 call-site note
- [[Content/TSPL-Opaque-and-Boxed-Protocol-Types]] — evolution stack +0352
- [[Content/SE-0309-Unlock-Existentials]], [[Content/SE-0335-Existential-Any]] — cross-links
- Hubs: [[Content/_index]], [[TypeTheory/_index]]
- [[index]], [[log]]

**Skipped / deferred:**
- Full order-of-evaluation / contravariant-closure matrix
- SE-0353 constrained existentials as separate ingest
- Explicit `as some P` open future direction as its own page
- People page for Doug Gregor

**Confidence:** high (accepted SE text; completes 0335→0309→0352 trilogy with existing notes).

---

## 2026-07-18 — Ingest SE-0335 Existential `any`

**Source:** [SE-0335](https://github.com/swiftlang/swift-evolution/blob/main/proposals/0335-existential-any.md) —
*Introduce existential `any`* (Holly Borla; review Doug Gregor). **Implemented Swift 5.6**;
upcoming feature flag `ExistentialAny` (5.8+).

**Pages created (1):**
- [[Content/SE-0335-Existential-Any]] — motivation, grammar, metatypes, migration, IKP mapping

**Pages updated (5 content + 2 hubs + index/log):**
- [[TypeTheory/Opaque-Types]] — SE-0335 section (`any` dual of `some`, metatypes, PAT require)
- [[GADT]] — SE-0309+0335 table for `.branch` spelling + performance note
- [[KeyPathElement]] — SE-0335 required spelling for PAT existentials
- [[Content/SE-0309-Unlock-Existentials]] — syntax companion now SE-0335 (not “future”)
- [[Content/TSPL-Opaque-and-Boxed-Protocol-Types]] — evolution table 0309+0335
- [[Optics/Composition]] — SE-0335 dual-keyword note
- Hubs: [[Content/_index]], [[TypeTheory/_index]]
- [[index]], [[log]]

**Skipped / deferred:**
- Full migrator / diagnostics timeline detail
- Future “bare `P` as generic sugar” redesign (proposal future work only)
- People page for Holly Borla

**Confidence:** high (accepted SE text; pairs with existing SE-0309/TSPL notes).

---

## 2026-07-18 — Ingest SE-0309 Unlock Existentials

**Source:** [SE-0309](https://github.com/swiftlang/swift-evolution/blob/main/proposals/0309-unlock-existential-types-for-all-protocols.md) —
*Unlock existentials for all protocols* (Latsis, Sakel, Srijan; review Joe Groff). **Implemented Swift 5.7**.

**Pages created (1):**
- [[Content/SE-0309-Unlock-Existentials]] — problem, solution, covariance/known-AT rules, IKP mapping

**Pages updated (4 content + 2 hubs + index/log):**
- [[TypeTheory/Opaque-Types]] — SE-0309 section (member-level restriction, covariant erasure)
- [[GADT]] — why `any InductiveKeyPathElement` is legal post-5.7; Plan 6 still needed
- [[KeyPathElement]] — SE-0309 note on PAT existentials + constrained Root/Value
- [[Content/TSPL-Opaque-and-Boxed-Protocol-Types]] — evolution companion link
- Hubs: [[Content/_index]], [[TypeTheory/_index]] (routing refresh)
- [[index]], [[log]]

**Skipped / deferred:**
- Full diagnostic fix-it catalogue from the proposal
- Generalized existentials manifesto as separate ingest (SE-0335 `any` syntax now filed)
- Author People pages (Anthony Latsis et al.)

**Confidence:** high (accepted SE text; cross-checked with existing `any`/GADT pages).

---

## 2026-07-18 — Ingest TSPL Opaque and Boxed Protocol Types

**Source:** [Opaque and Boxed Protocol Types](https://docs.swift.org/swift-book/documentation/the-swift-programming-language/opaquetypes/)
(*The Swift Programming Language*). DocC SPA — content taken from published DocC data +
[swift-book OpaqueTypes.md](https://raw.githubusercontent.com/swiftlang/swift-book/main/TSPL.docc/LanguageGuide/OpaqueTypes.md).

**Pages created (2):**
- [[Content/TSPL-Opaque-and-Boxed-Protocol-Types]] — source note, chapter map, three-array contrast, IKP mapping
- [[TypeTheory/Opaque-Types]] — `some` vs `any`, reverse generics, parameter-position sugar, IKP relevance

**Pages updated (5 content + 2 hubs + index/log):**
- [[GADT]] — TSPL vocabulary table (why `any` for `.branch`, not `some`/generics on enum)
- [[KeyPathElement]] — boxed-protocol naming + three-way child contrast
- [[InductiveKeyPath]] — branch chain called out as boxed protocol type
- [[Optics/Composition]] — fixed `some`/`any` table row; short non-conflation note
- [[TypeTheory/Monad]] — opaque vs boxed bullets under HKT workarounds
- Hubs: [[Content/_index]], [[TypeTheory/_index]]
- [[index]], [[log]]

**Skipped / deferred:**
- Full ASCII `Shape` tutorial code samples (summarised; not re-copied at length)
- Type-erasure wrappers (`AnySequence`-style) TODO from TSPL comments — not a separate page
- SE proposal history for `any`/`some` syntax — language-guide facts only

**Confidence:** high (primary language reference; cross-checked against existing GADT/`any` usage).

---

## 2026-07-17 — Ingest Profunctor Optics (PDF)

**Source:** [poptics.pdf](https://www.cs.ox.ac.uk/people/jeremy.gibbons/publications/poptics.pdf) —
Matthew Pickering, Jeremy Gibbons, Nicolas Wu, *Profunctor Optics: Modular Data Accessors*
(*The Art, Science, and Engineering of Programming*; 51 pp; CC BY 4.0). Literate Haskell; code on
Zenodo `10.5281/zenodo.400437`. Condensed from Pickering’s Oxford undergrad thesis (2016).

**Pages created (5):**
- [[Content/Pickering-Gibbons-Wu-Profunctor-Optics]] — source note, section map, IKP mapping
- [[Optics/Profunctor-Optics]] — encoding, constraints, lattice, C↔P pattern
- [[People/Jeremy-Gibbons]] · [[People/Matthew-Pickering]] · [[People/Nicolas-Wu]]

**Pages updated (7 content + 3 hubs + index/log + Kmett):**
- [[Optics/Van-Laarhoven]] — corrected/expanded profunctor comparison (pure `Optic p`)
- [[Optics/Iso]] — Adapter naming, non-required invertibility, `dimap` plumbing
- [[Optics/Composition]] — constraint-conjunction lattice / 5th point ≈ AffineTraversal
- [[Optics/Polymorphic-Optics]] — foundational `Lens`/`Prism` `a b s t` forms
- [[Optics/Traversal]] — FunList + `TraversalP` / Monoidal
- [[Optics/What-Are-Optics]] — modular first-class accessors framing
- [[People/Edward-Kmett]] — credit link to PGW paper
- Hubs: [[Optics/_index]], [[Content/_index]], [[People/_index]]
- [[index]], [[log]]

**Skipped / deferred:**
- Full Appendix C proof transcripts (lemmas 15–20, Theorem 4 details) — summarised only
- Scala App. B implementation sketch — not ported to a Tooling/Reference page
- Well-behavedness laws for *profunctor* optics (open question in paper) — not a laws page

**Confidence:** high for signatures, lattice, and composition story (cross-checked with existing VL/Iso
pages); medium for historical priority vs Kmett/O’Connor library development (paper is a
systematisation with proofs, not a sole invention claim).

---

## 2026-07-17 — Ingest Optics By Example (PDF)

**Source:** `/Users/rvs/Downloads/optics-by-example.pdf` — Chris Penner, *Optics By Example*
(Leanpub; this edition published **2020-04-22**; © 2019–2020). Haskell + `lens` practical guide.

**Pages created (5):**
- [[Content/Penner-Optics-By-Example-2020]] — source note, chapter map, IKP mapping
- [[People/Chris-Penner]] — author entity
- [[Learning/Optics-By-Example]] — learning path / anatomy / progression
- [[Optics/Fold]] — Fold optic (0+ read-only foci)
- [[Optics/Polymorphic-Optics]] — simple vs `Lens s t a b` type-changing

**Pages updated (7 content + 4 hubs + index/log):**
- [[Lens]] — classical contract, three laws, virtual/unlawful note
- [[LensLaws]] — classical set-get / get-set / set-set alongside P1–P8
- [[PrismLaws]] — Penner Review-Preview / Complement / Pass-through Reversion
- [[Optics/What-Are-Optics]] — Penner one-liner + strengths/weaknesses
- [[Optics/Traversal]] — purity/consistency laws; `partsOf`
- [[Optics/Composition]] — full Fold/Getter/Setter/… composition table
- [[Optics/Van-Laarhoven]] — optic ingredients / action runners chart
- Hubs: [[Optics/_index]], [[Content/_index]], [[People/_index]], [[Learning/_index]]
- [[index]], [[log]]

**Skipped / deferred (book depth remaining for later ingest):**
- Indexed optics (ch. 11), classy lenses (ch. 14), JSON/lens-aeson (ch. 15), Uniplate (ch. 16),
  generic-lens (ch. 17) — summarised only in Content/Learning maps
- Operator cheat sheet — referenced, not split into its own page
- Exercise answers — not ingested (pedagogy, not knowledge graph)

**Confidence:** high for core hierarchy/laws/composition (cross-checked with existing wiki);
medium for deferred advanced chapters (titles only until re-ingest).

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
