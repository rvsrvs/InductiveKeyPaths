---
title: InductiveKeyPath Wiki
created: 2026-07-12
---

# InductiveKeyPath — Wiki Index

A compounding knowledge base for the InductiveKeyPath project. Maintained by Claude Code.

→ See [[log]] for ingest history and [[PlanSeries]] for current phase.

## Optics

| Page | Summary |
|---|---|
| [[Optics/What-Are-Optics]] | **Start here** — what optics are in plain Swift; `KeyPath` limits; Bow and Point-Free history; what this library adds |
| [[Optics/Composition]] | How to compose optics in Swift; InductiveTypes + DependentTypes + OpticsTypes; VL hierarchy + Penner composition table |
| [[Lens]] | Product-type optic: `LensTypes` protocol + `InductiveKeyPath` value layer |
| [[Prism]] | Sum-type optic: `PrismTypes` protocol + `InductiveCasePath` value layer |
| [[AffineTraversal]] | Mixed optic (Plan 5): composed lens+prism; partial function `Root → Value?` |
| [[Optics/Fold]] | Read-only 0+ foci (`folded`, `toListOf`); Penner ch. 6 |
| [[Optics/Traversal]] | 0+ foci with update; `partsOf`; Plan 4 |
| [[Optics/Polymorphic-Optics]] | `Lens' s a` vs `Lens s t a b`; type-changing focuses |
| [[Optics/Profunctor-Optics]] | Profunctor encoding `p a b → p s t`; Cartesian/Cocartesian lattice |

## Core Types

| Page | Summary |
|---|---|
| [[InductiveKeyPath]] | The main recursive enum preserving intermediate types that Swift's `KeyPath` erases |
| [[InductiveCasePath]] | Sum-type parallel to `InductiveKeyPath`; morphism in the free Kleisli category |
| [[KeyPathElement]] | Base protocol `InductiveKeyPathElement<Root, Value>` for all path types |
| [[DependentTypes]] | `DependentTypes<D>`: zero-stored-property structs whose type identity IS a specific value |

## Macro System

| Page | Summary |
|---|---|
| [[MacroSystem]] | `#inductive`, `@Inductive(keyPath:)`, `@Inductive(keyPath:)`, `@Prism` |

## Theory

| Page | Summary |
|---|---|
| [[CategoryTheory]] | Swft, FreeKeyPath, Kleisli(Maybe) categories; forgetful functor; composition invariant |
| [[GADT]] | Why Swift needs a GADT workaround; existential encoding today; `IKPBranch`/`IKPLeaf` future |
| [[TypeTheory/Opaque-Types]] | TSPL `some` vs `any`: opaque identity vs boxed existential |
| [[TypeTheory/Existential-Types]] | Theory of ∃ types; ADTs/modules; dual of ∀ polymorphism |
| [[TypeTheory/Swift-Existential-Evolution]] | ObjC → PAT wall → some/any → Swift 5.7 existential stack |
| [[TypeTheory/Higher-Kinded-Types]] | HKT / type constructors; why Functor-style abstraction is hard in Swift |
| [[TypeTheory/Parameter-Packs]] | Packs, abstract tuples, nominal `Tuple<each T>` lift (SE-0393–0408) |
| [[TypeTheory/Homotopy-Type-Theory]] | HoTT overview: Id-as-paths, univalence, truncation hierarchy |
| [[TypeTheory/Identity-Types]] | MLTT identity/path types; path induction; transport |
| [[TypeTheory/Contractible-Types]] | `is-contr`; link to `DependentTypes` zero-size paths |
| [[LensLaws]] | P1–P8: formal properties every correct `InductiveKeyPath` implementation must satisfy |
| [[PrismLaws]] | Q1–Q8 + classical prism round-trip laws |
| [[OpticsAlgebra]] | `componentKeyPaths`, `~=`, `>=~`/`<=~`, `classify`, prefix partial order |

## Plan Series

| Page | Summary |
|---|---|
| [[PlanSeries]] | Plans 1–6 evolution roadmap; current status (Plan 2 active, `0.2.0`) |

## Learning & sources

| Page | Summary |
|---|---|
| [[Learning/Optics-By-Example]] | Chris Penner *Optics By Example* learning path / chapter map |
| [[Content/Penner-Optics-By-Example-2020]] | Source note for the Leanpub book (2020-04-22 PDF) |
| [[Content/Pickering-Gibbons-Wu-Profunctor-Optics]] | Pickering/Gibbons/Wu profunctor optics paper (ASEP) |
| [[Content/TSPL-Opaque-and-Boxed-Protocol-Types]] | TSPL Opaque and Boxed Protocol Types chapter |
| [[Content/Swift-Generics-Manifesto]] | Generics Manifesto hub (side chapters for every section) |
| [[TypeTheory/Higher-Kinded-Types]] | Higher-kinded types; Swift gap; manifesto Maybe |
| [[Content/SE-0244-Opaque-Result-Types]] | SE-0244: opaque result types / `some` returns (Swift 5.1) |
| [[Content/SE-0283-Tuples-Equatable-Comparable-Hashable]] | SE-0283: tuple EHC history (revised/reverted) |
| [[Content/SE-0393-Parameter-Packs]] | SE-0393: value/type parameter packs (Swift 5.9) |
| [[Content/SE-0398-Variadic-Generic-Types]] | SE-0398: generic types over packs; nominal lift |
| [[Content/SE-0399-Tuple-of-Value-Pack-Expansion]] | SE-0399: abstract tuple ↔ pack expansion |
| [[Content/SE-0408-Pack-Iteration]] | SE-0408: `for-in` over packs (Swift 6) |
| [[Content/Parameter-Packs-Future-Directions]] | Pack futures: enums, stored packs, concrete expand |
| [[Content/SE-0157-Recursive-Protocol-Constraints]] | SE-0157: recursive associated-type constraints (Swift 4.1) |
| [[Content/SE-0233-AdditiveArithmetic]] | SE-0233: AdditiveArithmetic under Numeric (Swift 5) |
| [[Content/SE-0280-Enum-Cases-as-Protocol-Witnesses]] | SE-0280: enum cases as static protocol witnesses |
| [[Content/SE-0309-Unlock-Existentials]] | SE-0309: unlock PAT existentials (Swift 5.7) |
| [[Content/SE-0335-Existential-Any]] | SE-0335: explicit `any` existential syntax (Swift 5.6) |
| [[Content/SE-0346-Primary-Associated-Types]] | SE-0346: primary associated types; `P<A>` constraints |
| [[Content/SE-0352-Implicit-Open-Existentials]] | SE-0352: open existentials into generics at call sites |
| [[Content/SE-0353-Constrained-Existentials]] | SE-0353: `any P<Args…>` constrained existentials |
| [[Content/Wikipedia-Existential-Types]] | Wikipedia existential types (theory §; redirect) |
| [[Content/nLab-Existential-Type]] | nLab: page 404; Σ + truncated ∃ vs PL `any` |
| [[Content/Mitchell-Plotkin-Abstract-Types-Existential-1988]] | Mitchell–Plotkin TOPLAS 1988: ADTs have ∃ type |
| [[Content/Debusmann-Existential-Types-Slides]] | Saarland 2002 TAPL existential types slides |
| [[Content/Groff-Improving-UI-of-Generics-2019]] | Joe Groff 2019: improving the UI of generics |
| [[Content/Rijke-Introduction-to-HoTT-2019]] | Rijke 2019 CMU notes: Introduction to Homotopy Type Theory |
| [[Content/WWDC22-Embrace-Swift-Generics]] | WWDC22 110352: Embrace Swift generics (`some`/`any`) |
| [[Content/WWDC22-Design-Protocol-Interfaces]] | WWDC22 110353: Design protocol interfaces (PATs, same-type) |
| [[Learning/Kmett-Lenses-Talk]] | Kmett 2012 VL hierarchy talk |

## Tooling (agent engineering — off the optics topic)

| Page | Summary |
|---|---|
| [[Tooling/Claude-Code-Harness-Loop]] | Claude Code harness (7 `.claude/` files) vs the Plan-Act-Verify loop (5 steps); harness-first ordering |
| [[Tooling/Claude-Code-Harness-Files]] | The 7 harness files: CLAUDE.md, settings.json, hooks, subagents, skills, MCP, state/memory |
| [[Tooling/Agent-Loop-Pattern]] | The 5 loop pieces + 3 failure modes (confident garbage, context rot, Ralph loops) |
