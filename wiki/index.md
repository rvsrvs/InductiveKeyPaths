---
title: InductiveKeyPath Wiki
created: 2026-07-12
---

# InductiveKeyPath — Wiki Index

A compounding knowledge base for the InductiveKeyPath project. Maintained by Claude Code.

→ See [[log]] for ingest history and [[PlanSeries]] for current phase.

## Core Types

| Page | Summary |
|---|---|
| [[InductiveKeyPath]] | The main recursive enum preserving intermediate types that Swift's `KeyPath` erases |
| [[InductiveCasePath]] | Sum-type parallel to `InductiveKeyPath`; morphism in the free Kleisli category |
| [[KeyPathElement]] | Base protocol `InductiveKeyPathElement<Root, Value>` for all path types |
| [[DependentTypes]] | `DependentTypes<D>`: zero-stored-property structs whose type identity IS a specific value |

## Optics

| Page | Summary |
|---|---|
| [[Optics/What-Are-Optics]] | **Start here** — what optics are in plain Swift; `KeyPath` limits; Bow and Point-Free history; what this library adds |
| [[Optics/Composition]] | How to compose optics in Swift; InductiveTypes + DependentTypes + OpticsTypes; VL hierarchy mapped to Swift; full composition table |
| [[Lens]] | Product-type optic: `LensTypes` protocol + `InductiveKeyPath` value layer |
| [[Prism]] | Sum-type optic: `PrismTypes` protocol + `InductiveCasePath` value layer |
| [[AffineTraversal]] | Mixed optic (Plan 5): composed lens+prism; partial function `Root → Value?` |

## Macro System

| Page | Summary |
|---|---|
| [[MacroSystem]] | `#inductive`, `@Inductive(keyPath:)`, `@Inductive(keyPath:)`, `@Prism` |

## Theory

| Page | Summary |
|---|---|
| [[CategoryTheory]] | Swft, FreeKeyPath, Kleisli(Maybe) categories; forgetful functor; composition invariant |
| [[GADT]] | Why Swift needs a GADT workaround; existential encoding today; `IKPBranch`/`IKPLeaf` future |
| [[LensLaws]] | P1–P8: formal properties every correct `InductiveKeyPath` implementation must satisfy |
| [[PrismLaws]] | Q1–Q8 + classical prism round-trip laws |
| [[OpticAlgebra]] | `componentKeyPaths`, `~=`, `>=~`/`<=~`, `classify`, prefix partial order |

## Plan Series

| Page | Summary |
|---|---|
| [[PlanSeries]] | Plans 1–6 evolution roadmap; current status (Plan 2 active, `0.2.0`) |
