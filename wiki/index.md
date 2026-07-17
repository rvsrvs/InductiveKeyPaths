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
| [[Learning/Kmett-Lenses-Talk]] | Kmett 2012 VL hierarchy talk |

## Tooling (agent engineering — off the optics topic)

| Page | Summary |
|---|---|
| [[Tooling/Claude-Code-Harness-Loop]] | Claude Code harness (7 `.claude/` files) vs the Plan-Act-Verify loop (5 steps); harness-first ordering |
| [[Tooling/Claude-Code-Harness-Files]] | The 7 harness files: CLAUDE.md, settings.json, hooks, subagents, skills, MCP, state/memory |
| [[Tooling/Agent-Loop-Pattern]] | The 5 loop pieces + 3 failure modes (confident garbage, context rot, Ralph loops) |
