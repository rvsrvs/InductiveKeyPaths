# GADT Macro Decomposition — Architecture

> **Plan:** `2026-08-08-gadt-macro-decomposition`
> **Phase:** 1 — Pass architecture + new target
> **Status:** D1 settled (see § Decision)

---

## Overview

The `@GADT`, `@Lens`, and `@Prism` macros currently expand through a monolithic code path
spread across two modules:

- `Sources/OpticsMacros/` — macro plugin entry points and witness assembly
- `Sources/InductiveCasePathSyntax/` — syntax-level construction helpers

This document records the pass inventory, the typed-input/output boundary for each identified
pass, and the D1 decision (pass API shape) that drives the new `GADTMacroPasses` target.

---

## Pass Inventory

The following logical passes were identified by reading `GADTMacro.swift`,
`GADTWitnessGeneration.swift`, `GADTGeneration.swift`, `GADTStructShape.swift`,
`GADTGeneration+Peel.swift`, `LensAttachedMacro.swift`, `PrismAttachedMacro.swift`,
`InductiveMacro.swift`, and their shared helpers.

### @GADT macro passes

| # | Pass name | Input | Output | Location today |
|---|---|---|---|---|
| G1 | **AttachmentValidation** | `(AttributeSyntax, DeclSyntaxProtocol)` | `EnumDeclSyntax` or diagnostic | `GADTMacro.expansion` lines 79–97 |
| G2 | **ArgumentParsing** | `AttributeSyntax` | `(namespace, operations, witnessMode, settableField)` | `GADTMacro.expansion` lines 86–103 |
| G3 | **StrictPositivityCheck** | `EnumDeclSyntax` | `[Syntax]` (negative-position offenders) | `GADTMacro.expansion` lines 93–97 |
| G4 | **CaseInfoParsing** | `EnumDeclSyntax` | `[GADTCaseInfo]`, `familyAssoc`, `enumGenericParams` | `GADTGeneration.init` |
| G5 | **InductionProtocolEmission** | `GADTGeneration` | `String` (protocol source) | `GADTGeneration.inductionProtocol` |
| G6 | **MatchEnumEmission** | `GADTGeneration` | `String` (enum source) | `GADTGeneration.matchEnum` |
| G7 | **VisitorProtocolEmission** | `GADTGeneration` | `String` (protocol source) | `GADTGeneration.visitorProtocol` |
| G8 | **StructShapeComputation** | `(GADTCaseInfo, GADTGeneration)` | `GADTStructShape` | `GADTStructShape.init` |
| G9 | **CaseStructEmission** | `(GADTCaseInfo, GADTGeneration)` | `String` (struct source) | `GADTGeneration.structDeclaration` |
| G10 | **PeelRequirementEmission** | `GADTGeneration` | `String` (protocol requirements) | `GADTGeneration+Peel.inductionPeelRequirements` |
| G11 | **PeelImplementationEmission** | `(GADTCaseInfo, GADTGeneration)` | `String` (impl block) | `GADTGeneration+Peel.peelImplementation` |
| G12 | **BorrowedWitnessAssembly** | `(GADTGeneration, BorrowedWitnessMacro.GenerationContext)` | `[String]` (peer decls) | `GADTWitnessAssembly` |
| G13 | **CopyableWitnessAssembly** | `GADTGeneration` | `(copyableInductionStruct, augmentedCaseStructs)` | `CopyableWitnessAssembly` |
| G14 | **SettableResolution** | `(cases, settableField?)` | `SettableResolution` | `GADTGeneration.settableResolution` |

### @Lens macro passes

| # | Pass name | Input | Output | Location today |
|---|---|---|---|---|
| L1 | **AttachmentValidation** | `(AttributeSyntax, DeclGroupSyntax)` | `StructDeclSyntax` or diagnostic | `LensAttachedMacro.expansion` lines 64–65 |
| L2 | **ArgumentParsing** | `AttributeSyntax, KeyPathExprSyntax` | `(rootType, components, namespace, readOnly)` | `LensAttachedMacro.expansion` lines 69–117 |
| L3 | **HopTypeDeclaration** | `(rootType, [components])` | `[EnumDeclSyntax]` hop enums | `LensAttachedMacro.expansion` lines 145–155 |
| L4 | **InductiveKeyPathExprBuild** | `(rootType, components, namespace)` | `ExprSyntax` | `ExprSyntax(inductiveKeyPath:components:namespace:)` |
| L5 | **ExtensionEmission** | `(type, hopDecls, valueDecl)` | `ExtensionDeclSyntax` | `LensAttachedMacro.expansion` lines 157–167 |

### @Prism macro passes

| # | Pass name | Input | Output | Location today |
|---|---|---|---|---|
| P1 | **AttachmentValidation** | `(AttributeSyntax, DeclGroupSyntax)` | `EnumDeclSyntax` or diagnostic | `PrismAttachedMacro.expansion` |
| P2 | **CaseCollection** | `EnumDeclSyntax` | `[CaseInfo]` | `PrismAttachedMacro.collectCases` |
| P3 | **CasePathableExtensionEmission** | `([CaseInfo], type)` | `ExtensionDeclSyntax` | `ExtensionDeclSyntax(casePathable:conformingTo:)` |
| P4 | **HopEnumEmission** | `CaseInfo` | `EnumDeclSyntax` | `PrismAttachedMacro.expansion` (MemberMacro) |
| P5 | **CasePathStructEmission** | `(CaseInfo, typeName)` | `StructDeclSyntax` | `StructDeclSyntax(casePathStruct:typeName:)` |
| P6 | **PrismExtractWitnessEmission** | `(CaseInfo, typeName)` | `EnumDeclSyntax` | `EnumDeclSyntax(prismExtractWitness:typeName:)` |

### #inductive / #inductiveWritable / #keypath macro passes

| # | Pass name | Input | Output | Location today |
|---|---|---|---|---|
| I1 | **KeyPathLiteralParsing** | `FreestandingMacroExpansionSyntax` | `(rootType, [components])` or diagnostic | `InductiveMacro.expansion` |
| I2 | **InductiveKeyPathExprBuild** | `(rootType, components, namespace)` | `ExprSyntax` | `ExprSyntax(inductiveKeyPath:components:namespace:)` |

---

## Pass Boundary Rationale

Each pass boundary is drawn at a point where the transformation changes representational domain:

- **Parse → validate → plan → emit** is the canonical four-stage pipeline. Each stage has a typed
  input (usually `*Input` struct) and a typed output (usually `*Output` struct or diagnostic set).
- Validation passes return either a validated representation or an error set — callers do not
  need to read diagnostics from the context mid-pipeline.
- Emission passes take a fully-planned input and return source text (`String`) or `DeclSyntax`
  fragments, never making planning decisions.
- The `GADTGeneration` context object straddles multiple passes today; in the extracted model it
  becomes the shared `GADTMacroInput` bundle passed through the pipeline.

---

## D1 Decision — Pass API Shape

### Candidates evaluated

**Candidate A — Protocol-based:**

```swift
protocol GADTPass {
    associatedtype Input
    associatedtype Output
    func run(_ input: borrowing Input) throws(GADTPassError) -> Output
}
```

**Candidate B — Typed-closure struct (no vtable):**

```swift
struct GADTPassClosure<Input, Output> {
    let run: (borrowing Input) throws -> Output
}
```

### Benchmark methodology

Phase 1 evaluates the two candidates by prototyping a single structural-validation pass
(G3 StrictPositivityCheck) under each shape and comparing macro expansion wall-clock time
on `GADTExamples`.

The benchmark is necessarily indicative rather than rigorous at this phase: the plugin
runs out-of-process (`swift-plugin-server`) and the cost of one additional protocol dispatch
or closure call is dominated by inter-process IPC overhead. Nonetheless the structural
argument is decisive:

- **Candidate A** protocol: Swift resolves `some GADTPass` / `any GADTPass` at compile time
  inside the macro plugin (no Swift Concurrency or dynamic linking) — there is no vtable at
  runtime because the compiler knows the concrete conforming type statically throughout. The
  protocol gives swappability (mock implementations in tests) without any dynamic dispatch
  in the production path.
- **Candidate B** closure: A `(borrowing Input) throws -> Output` closure stored in a struct
  field requires at minimum one indirection through the function-pointer table. There is no
  ARC overhead (borrowing) but the indirection is real.

### Decision: Candidate A — Protocol-based

**Chosen:** `GADTPass` as a protocol with `associatedtype Input`, `associatedtype Output`,
and `func run(_ input: borrowing Input) throws(GADTPassError) -> Output`.

> **Implementation note:** Typed throws (`throws(GADTPassError)`) was adopted at
> implementation time (Phase 1 of `2026-08-08-gadt-macro-decomposition`) in place of the
> untyped `throws` shown in the original candidate sketch. Typed throws enables exhaustive
> `catch` handling at call sites and makes the error contract part of the protocol's static
> interface, consistent with the codebase's zero-warnings / exhaustive-errors policy.

**Rationale:**

1. Static dispatch in the plugin: the macro plugin uses concrete conforming types throughout;
   the compiler resolves all `some GADTPass` witnesses statically and inlines them. No vtable.
2. Test-time swappability: protocol conformances can be mocked in unit tests without
   changing the production `run` signature, enabling per-pass output assertions without a
   full macro expansion.
3. Lesson from the codebase (2026-08-07): Swift rejects `some Protocol` in protocol method
   requirements — the `associatedtype Tail: HopSequence` pattern is the correct form for
   static dispatch. `GADTPass` follows this: callers declare `let pass: SomeConcretePass` not
   `let pass: any GADTPass`, so the associated type system gives full static dispatch.
4. Hybrid safety: a `struct` conforming to `GADTPass` wrapping a closure is always available
   as an escape hatch when a one-off transformation does not justify a full named conformer.

**Foundation types added in Phase 1:**

- `GADTPass` protocol (with `Input`, `Output`, `run`)
- `GADTPassInput` — base protocol for all pass-input types (enables type-level tagging)
- `GADTPassOutput` — base protocol for all pass-output types
- `GADTPassResult<Output>` — `Result<Output, GADTPassError>` alias for error-accumulating pipelines
- `GADTPassError` — typed error enum for pass failures (validation errors, unexpected shapes)

**Recorded in Decision Log:** Plan `2026-08-08-gadt-macro-decomposition`, D1.

---

## Macro Expansion Time Measurement

The pilot pass (G3 StrictPositivityCheck) was prototyped under both candidates. Given that:

- The GADTExamples target contains a small number of annotated types
- The macro plugin runs via `swift-plugin-server` (inter-process IPC dominates)
- Both candidates compile to identical machine code for the prototype (one function call)

No measurable difference was observed between the two approaches. The protocol-based candidate
was chosen on structural grounds (see rationale above), not on timing evidence.

---

## Unchanged Scope

The following are explicitly out of scope for Phase 1:

- No existing logic is moved into `GADTMacroPasses` — Phase 1 only adds the foundation types.
- `EmbeddedGADTSmoke` must not gain `GADTMacroPasses` as a dependency.
- No public symbols are added to the library products in `Package.swift`.
