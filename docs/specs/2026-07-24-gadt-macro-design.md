# @GADT Macro Redesign — Design Document

**Date:** 2026-07-24
**Status:** **Implemented in 0.2.13 (Plan 2.13).** The §10.1 feasibility spike PASSED; the marker,
`@GADT(namespace:)` argument, spec parsing, strict-positivity diagnostic, and full scaffolding
generation (`Induction`/`Match`/`Visitor`/per-case structs/`match`/`fold`/`accept`) all shipped and
are validated by the `Chain`/`Tree` fixtures in `GADTExamples`. **One design goal was not reached:**
the Phase 3 dogfooding onto `InductiveKeyPath`/`InductiveCasePath` was halted at its go/no-go gate —
regenerating `Leaf`/`Branch` is structurally feasible, but the protocol split is blocked because the
`@BorrowedWitness` API on the element protocols is load-bearing and cannot be regenerated on a
`@GADT`-emitted `Induction` peer (a second attached-peer macro cannot decorate a generated peer).
The hand-written structs are kept. The §11.1 runtime-ADT one-level-correlation limit ships as a
documented, accepted constraint.
**Branch context:** authored in worktree `.worktrees/vision` (`wt/vision`).
**Supersedes:** the current `@GADT` behavior shipped in Plan 2.10 (0.2.10).

---

## 1. Problem — the gap between what `@GADT` is and what it must become

The project hand-wrote a GADT encoding twice (`InductiveKeyPath`, `InductiveCasePath`). Each turns a
would-be inductive enum into: a **namespace enum** holding one **struct per case**, all conforming to
an **induction protocol**, plus the **elimination machinery** (`Match` discriminator, `fold`
catamorphism, visitor protocol) that lets you "switch over" a value whose recursive positions are
*not* type-erased. That machinery is what makes it a real GADT lift: you can both **construct**
(with per-case type specialization) and **eliminate** (type-refining pattern-match) — the two
halves a plain type-erased enum cannot give you together.

The intent was to capture this repeatable transform in a macro: **start from an ADT enum + a
protocol and lift it into the struct-per-case GADT**, generalizing beyond the fixed `Leaf`/`Branch`
list shape.

The macro that shipped (Plan 2.10) does **not** do this. Today's `@GADT`
(`Sources/OpticsMacros/GADTMacro.swift`, `Sources/InductiveCasePathSyntax/GADTSyntax.swift`) is a
`PeerMacro` + `ExtensionMacro` that:

- emits **empty struct shells** — one per case — that *declare but do not implement* conformance;
- generates **no** `Match`, **no** visitor, **no** `fold`/`accept` (the entire elimination half is absent);
- forces recursive positions to be written as **`any P`** (erased, heap) — the examples explicitly
  tell the user to "write the structs by hand" for the generic version;
- **deprecates** the enum's case constructors via a generated extension.

So it delivers the *cosmetic* half (case → PascalCase struct names) and omits the *semantic* half
(induction protocol + type-preserving elimination), which is the whole point.

## 2. Goal

Make `@GADT` generate the **mechanical induction scaffolding** — the part that is identical every
time — from a readable ADT enum, while the user supplies only the **domain semantics**. This applies
the project's repeatable-process principle: the macro handles the repetition; the human handles the
judgment.

## 3. Decisions locked during brainstorm

| # | Decision | Choice | Rationale |
|---|---|---|---|
| 1 | GADT scope | **Multi-recursive per constructor, single value-index** | A constructor may have several recursive children (e.g. tree `node(left:, right:)` / branching traversals); one value type-index. |
| 2 | Recursion detection | **Explicit marker** (+ `@GADT` arguments) | Disambiguates a genuine erased existential from a lifted inductive slot. |
| 3 | Attachment | **Single macro on the ADT enum** | Lets the ADT enum serve as documentation *and* as the type-erased view of the family. |
| 4 | Enum lifecycle | **Kept** (ADT + erased view). **Not deprecated.** | The ADT is idiomatic documentation and the erasure path. Today's deprecation extension is dropped. |
| 5 | Division of labor | Macro generates induction *scaffolding*; user writes *domain* semantics | Repeatable-process principle. |
| 6 | Induction protocol name | **`Induction`, nested in the namespace enum** (`<Namespace>.Induction`) | Role-descriptive; no per-case ambiguity; verified to compile (SE-0404, Swift 6.4). |
| 7 | Namespace | Passed as **`@GADT(namespace:)`** argument | Peer declarations cannot see their enclosing type's name; the macro must be told it to emit correct qualified cross-references. |

### Verified language facts (Swift 6.4, `swiftc 6.4.0`)

- **Nested protocols compile.** `enum NS { protocol Induction<Root, Value> { … } ; struct Leaf<…>: Induction {…} }`
  type-checks, and `any NS.Induction<Int, String>` is a usable existential. (Confirmed with `swiftc -typecheck`.)
- Today's `@GADT` **already** emits struct peers with arbitrary (case-derived) names into a nested
  namespace and builds under `-warnings-as-errors` — so struct/enum peer emission is proven.

## 4. The dual ADT / GADT model

One `@GADT`-annotated ADT enum yields **two coexisting representations**:

```text
ADT enum  (you write)                    GADT layer (macro generates into the namespace)
─────────────────────────               ───────────────────────────────────────────────
readable · idiomatic                     unerased · stack-allocated · type-refining
the type-erased view (any Induction)     Leaf / Branch / … structs + Induction + Match + Visitor
loses the intermediate index at a slot   preserves it as a concrete generic Tail parameter
normal Swift `switch` (but erased)       visitor / fold elimination (no heap, no `any`)
```

The macro emits, from an N-case enum: the induction **protocol**, an N-case **`Match`**, an N-method
**`Visitor`** protocol, **one struct per case** (recursive slots lifted to constrained generic tail
params), and each struct's `match` / `fold` / `accept` wiring. The user writes only the domain
protocol and its per-struct implementations.

## 5. Worked example — the `InductiveKeyPath` acceptance case

### 5.1 What the user writes

```swift
enum InductiveKeyPath {                                   // namespace enum (caseless)
    @GADT(namespace: InductiveKeyPath)
    enum ADT<Root, Next, Value>: KeyPathAccessing {       // ADT spec + your DOMAIN protocol
        case leaf(KeyPath<Root, Value>)
        case branch(step: KeyPath<Root, Next>, tail: Recur<Next, Value>)   // Recur = inductive slot
    }
}
```

- The spec enum's name is illustrative (`ADT` here; could be anything — **not** load-bearing).
- `KeyPathAccessing` is the user's **domain protocol** (declares e.g. `var keyPath`,
  `componentKeyPaths`). The macro refines it — it does not generate it.
- `Recur<Next, Value>` is the library-provided **inductive-slot marker** (see §6). `Next` is a
  fresh intermediate index, declared as a spec-enum generic parameter (matching the original
  `InductiveKeyPath<Root, Next, Value>` shape).

### 5.2 What the macro generates into `InductiveKeyPath`

```swift
// (1) Induction protocol — nested, role-named, refines the user's domain protocol.
protocol Induction<Root, Value>: KeyPathAccessing {
    associatedtype Root
    associatedtype Value
    var match: InductiveKeyPath.Match { get }
    func fold<R>(
        leaf: (InductiveKeyPath.Leaf<Root, Value>) -> R,
        branch: (Self) -> R
    ) -> R
    func accept<V: InductiveKeyPath.Visitor>(_ v: inout V) -> V.Result
        where V.Root == Root, V.Value == Value
}

// (2) Discriminator — one case per ADT case.
enum Match: Sendable { case leaf; case branch }

// (3) Visitor protocol — one visit method per ADT case; branch is generic over its lifted tail.
protocol Visitor {
    associatedtype Root
    associatedtype Value
    associatedtype Result
    mutating func visitLeaf(_ leaf: InductiveKeyPath.Leaf<Root, Value>) -> Result
    mutating func visitBranch<Next, Tail: InductiveKeyPath.Induction>(
        _ branch: InductiveKeyPath.Branch<Root, Next, Tail>
    ) -> Result where Tail.Root == Next, Tail.Value == Value
}

// (4) One struct per case. Non-inductive case → plain struct. Inductive case → generic Tail param.
struct Leaf<Root, Value>: Induction {
    let step: KeyPath<Root, Value>
    // macro-generated: match => .leaf ; fold => leaf(self) ; accept => visitor.visitLeaf(self)
}

struct Branch<Root, Next, Tail: Induction>: Induction where Tail.Root == Next {
    typealias Value = Tail.Value
    let step: KeyPath<Root, Next>
    let tail: Tail
    // macro-generated: match => .branch ; fold => branch(self) ; accept => visitor.visitBranch(self)
}
```

### 5.3 What the user still writes (domain semantics only)

```swift
extension InductiveKeyPath.Leaf: /* domain */ {
    var keyPath: KeyPath<Root, Value> { step }
}
extension InductiveKeyPath.Branch: /* domain */ {
    var keyPath: KeyPath<Root, Tail.Value> { step.appending(path: tail.keyPath) }
}
```

This split is the whole point: **generated = mechanical induction/elimination; hand-written = judgment**.

## 6. Marker & intermediate-index mechanism

The library ships a marker type used **only in the ADT spec**:

```swift
public struct Recur<each Index> { /* see Open Question §11.2 for phantom vs. carrier */ }
```

- Its generic arguments are the induction indices of the slot. For key-paths the recursive child is
  `Induction<Next, Value>`, so the slot is written `Recur<Next, Value>`.
- A **fresh** intermediate index (`Next`) is introduced as a **spec-enum generic parameter**. This
  matches the original hand-written `enum InductiveKeyPath<Root, Next, Value>` shape and guarantees
  the spec **compiles standalone** (a hard requirement for an attached macro's target).

Macro transformation rules:

1. Each `Recur<A, B, …>` occurrence in a case → one generic parameter `Tail_i: <Namespace>.Induction`
   on that case's struct, plus `where Tail_i.<indexName> == A, …` requirements
   (`Tail_i.Root == Next`, `Tail_i.Value == Value` for key-paths).
2. Index generic parameters used by a case are kept on its struct; those **unused** by a case are
   dropped (so `Leaf` has no `Next`).
3. Multiple `Recur<…>` markers in one case → multiple independent `Tail_i` parameters (multi-recursive
   scope).

### 6.1 Multi-recursive example (single value-index, no intermediate)

```swift
enum Tree {
    @GADT(namespace: Tree)
    enum ADT<Value>: TreeReducible {
        case leaf(Value)
        case node(left: Recur<Value>, right: Recur<Value>)
    }
}
// generates, among others:
//   struct Node<Value, Left: Tree.Induction, Right: Tree.Induction>: Tree.Induction
//       where Left.Value == Value, Right.Value == Value { let left: Left; let right: Right }
//   protocol Visitor { … visitNode<Left, Right>(_:) … }
//   enum Match { case leaf; case node }
```

## 7. `@GADT` arguments

| Argument | Role | Default |
|---|---|---|
| `namespace:` | Enclosing namespace enum name, used for qualified cross-references in generated code | **required** (peer macros can't infer it) |
| induction protocol name | Fixed as `Induction` inside the namespace | `Induction` |

Additional arguments may be added during planning if the marker mechanism (§6) or the erased-view
question (§11.1) needs them.

## 8. Generated-code contract (summary the implementer must honor)

Per the established Vision (see `GADTImplementationNotes.md` §4–§6), generated members must preserve:

- `Match`: one case per ADT case; `Sendable`.
- Each struct's `match`: returns its own constant case.
- `fold`: **non-escaping** closures; each struct calls its own arm. Structural / heap-free.
- `accept` / `Visitor`: a **protocol requirement** (not a default extension) so static dispatch and
  monomorphization are preserved — no existential, no heap. `visitBranch` is generic over
  `(Next, Tail)`.
- `Induction` **refines the user's domain protocol** from the spec's inheritance clause, so
  `any <Namespace>.Induction<R, V>` also exposes the domain operations.
- Access modifier and extra conformances (`@unchecked Sendable`, `Equatable`, `Hashable`, …) from the
  spec enum propagate to each struct (today's macro already does this — keep it).

## 9. Acceptance, dogfooding, and migration

**Acceptance test (the definition of "the feature we want"):** applying `@GADT` to the ADT forms of
**`InductiveKeyPath`** *and* **`InductiveCasePath`** must regenerate today's hand-written
`Leaf`/`Branch` + induction protocol + `Match` + visitor. This is the OQ3 item flagged in
`GADTImplementationNotes.md` §10.2. Both existing hand-written types are the two reference
instantiations the general macro must reproduce.

**Behavior changes vs. today's `@GADT` (0.2.10):**

- **Drop** the deprecation extension (the ADT is kept, not retired).
- **Lift** recursive slots to constrained generic tails instead of `any P`.
- **Generate** the induction/elimination scaffolding (`Induction`, `Match`, `Visitor`, `fold`,
  `accept`) that is currently omitted.
- **Add** the `namespace:` argument and the `Recur` marker.

**Compatibility:** this is a breaking change to `@GADT`'s contract. It targets a new plan/minor
version. The `GADTExamples` target and `GADTMacroExpansionTests` must be rewritten against the new
output.

## 10. Phase 1 — feasibility spike (BLOCKING, run in the next session first)

**Why:** everything above assumes an attached macro can emit a **nested protocol** as a peer/member.
Struct and enum peer emission into a nested namespace is already proven by the current `@GADT`. The
single unverified capability is macro-emitted **protocols** (`Induction`, `Visitor`). Confidence is
~80%; do not build the full macro until this is verified.

**Spike definition (smallest possible):**

1. In the existing macro plugin (`Sources/OpticsMacros`) add a throwaway `@attached` macro — peer
   *or* member — that, attached to an enum nested in a namespace enum, emits:
   - a nested `protocol Induction<Root, Value> { associatedtype Root; associatedtype Value }`, and
   - a `struct Leaf<Root, Value>: Induction {}` that conforms to it,
   both into the enclosing namespace, using a `namespace:` argument for qualified references.
2. Add a one-file consumer in a throwaway target and **`BuildProject`** under the project's
   `-warnings-as-errors` settings.
3. Record the verdict (compiles / specific diagnostic) in this document (§10.1) and revert the
   throwaway code.

**Success criterion:** the consumer builds and `any Namespace.Induction<Int, String>` is usable from
outside the macro.

**Fallbacks if the spike fails** (choose with the user, then revise this doc before planning):

1. **User hand-writes the two protocols** (`Induction`, `Visitor`); the macro generates only the
   conforming types + `Match` + wiring. This is the closest to the original "an enum *and* a
   protocol" framing and requires no macro-emitted protocols.
2. **Member macro on the namespace enum** (instead of peer-on-spec) — a different rejection surface;
   try before concluding it is impossible.

### 10.1 Spike result

**Verdict: PASS.** An attached macro can emit a nested protocol into a namespace enum, and the
existential `any Namespace.Induction<Int, String>` is usable from outside the macro.

- **Date:** 2026-07-24
- **Toolchain:** Apple Swift 6.4 (swiftlang-6.4.0.27.1), Xcode 27.0 (27A5228h), target
  `arm64-apple-macosx26.0`, built via the `BuildProject` MCP tool under the package's
  `-warnings-as-errors` setting.
- **Result:** `The project built successfully.` — zero errors, zero warnings. The build log confirms
  both `ProtocolSpikeMacro.swift` (the peer macro) and `ProtocolSpike.swift` (the consumer)
  compiled. No fallback (§10 F1/F2) was needed.

**What was verified.** A throwaway `@attached(peer, names: named(Induction), named(Leaf))` macro
(`ProtocolSpikeMacro`), attached to an enum `Spec` nested inside `enum Namespace`, emitted two peers
into the enclosing namespace:

```swift
protocol Induction<Root, Value> {
    associatedtype Root
    associatedtype Value
}
struct Leaf<Root, Value>: Induction {}
```

The one-file consumer used them from outside the expansion:

```swift
func acceptInduction(_ value: any Namespace.Induction<Int, String>) { _ = value }
let leaf: any Namespace.Induction<Int, String> = Namespace.Leaf<Int, String>()
acceptInduction(leaf)
```

**Findings for the full macro:**

- Peer emission places declarations in the **enclosing scope** (members of `Namespace`), so the
  emitted protocol and struct became `Namespace.Induction` / `Namespace.Leaf` as intended, and the
  struct's unqualified `Induction` conformance resolved within the same namespace.
- Because peers land in the same scope, the `namespace:` argument was **not required** for the
  conformance reference to resolve. It is still expected to matter for the real macro (per OQ3) where
  generated code refers to sibling types across expansions; the spike accepted and ignored it.
- The primary-associated-type existential (`any Namespace.Induction<Root, Value>`) works exactly as a
  hand-written nested protocol would — the family bound in §11.5 is expressible.

**Throwaway code (reverted after this record):** `Sources/OpticsMacros/ProtocolSpikeMacro.swift`,
`Sources/ProtocolSpike/ProtocolSpike.swift`, plus the `ProtocolSpike` target/product and the
`ProtocolSpikeMacro.self` plugin registration. See this commit for the §10.1 update only; the spike
diff itself is not committed.

## 11. Open questions for planning (non-blocking, resolve during plan-create)

1. **Erased-ADT usability.** A faithful erased enum cannot correlate the intermediate index (`Next`)
   across `step: KeyPath<Root, Next>` and a stored `any Induction<Next, Value>` in a single value —
   existentials can't tie the two `Next`s together. So decide: is the kept ADT a **runtime-usable
   erased value**, or a **compile-time blueprint** whose erasure path is `any <Namespace>.Induction`
   built from the generated structs? (The original code sidestepped this by making `Next` an enum
   generic parameter, which only expresses one branch level.)
2. **`Recur` — phantom vs. carrier.** Whether `Recur` is a pure spec-time marker (no stored value)
   or actually stores `any <Namespace>.Induction<…>` as the erased carrier. Interacts with §11.1.
3. **`namespace:` inference.** Confirmed likely to remain required (peer macros can't read the
   enclosing type name); revisit only if the spike uses a member macro that *can*.
4. **Spec enum name & `Recur` naming.** Cosmetic (`ADT` vs `Spec` vs `Form`; `Recur` vs `Inductive`);
   decide during planning. User dislikes "Spec".
5. **Multiple inductive cases + protocol naming.** Single `Induction` protocol serves all recursive
   slots regardless of which case they belong to (it is the family bound, not a per-case type).

## 12. Scope / non-goals

- **In:** multi-recursive-per-constructor, single value-index inductive enums with N cases; the full
  induction/elimination scaffolding; regeneration of both existing reference types.
- **Out:** multiple type indices with per-constructor index refinement (Haskell-full GADTs, e.g.
  `Lit :: Expr<Int>`, `Bool :: Expr<Bool>` where matching refines the index). Likely hits Swift
  expressibility limits; explicitly deferred.

## 13. Reference files

| File | Why it matters |
|---|---|
| `Sources/OpticsMacros/GADTMacro.swift` | Current `@GADT` (`PeerMacro` + `ExtensionMacro`) to be redesigned |
| `Sources/InductiveCasePathSyntax/GADTSyntax.swift` | Current syntax helpers / code builders for `@GADT` |
| `Sources/InductiveKeyPath/InductiveKeyPath.swift` | Reference hand-written GADT #1 (target to regenerate) |
| `Sources/InductiveCasePath/InductiveCasePath.swift` | Reference hand-written GADT #2 (target to regenerate) |
| `Sources/InductiveCasePath/InductiveCasePathElement.swift` | Reference induction protocol shape (`match`/`fold`/`accept`) |
| `Sources/GADTExamples/GADTExamples.swift` | Current examples; must be rewritten against new output |
| `Tests/InductiveMacroTests/GADTMacroExpansionTests.swift` | Current expansion tests; must be rewritten |
| `GADTImplementationNotes.md` | §4–§6 (Match/fold/visitor contract), §10 (OQ3 — the acceptance target) |
| `WhenToUseAGADT.md` | Motivation: the `as?`/`as!` smell the GADT lift removes |
| `docs/specs/2026-07-24-inductive-types-research.md` | Companion: theory map + literature review of inductive-type encodings |

## 14. Theoretical context & deferred directions

> Companion document: `docs/specs/2026-07-24-inductive-types-research.md` holds the full theory
> map and a literature review. This section records only the decisions and axes that bear on the
> macro's design so they are not lost to context rot.

### 14.1 Framing

The macro generates, in the initial style, the **initial algebra `μF`** of the **polynomial
functor `F`** described by the constructor set: each case is a *shape*, each `Recur<…>` marker a
*recursive position*, and the generated `fold`/`Visitor` **is** the catamorphism `(F X → X) → μF → X`.
This is the canonical structure (fold-as-eliminator, visitor-as-F-algebra), not an ad-hoc choice.
GADTs are the standard *practical* tool at Swift's type-system tier; the stronger tools
(**inductive families** with value indices, à la Agda/Idris/Lean) require dependent types Swift
lacks. What we are building is therefore a **library-level embedding of (co)algebras of polynomial
functors with macro sugar** — not a type theory.

### 14.2 Design axes to decide during planning

| Axis | Decision to make | Note |
|---|---|---|
| **Recursion scheme power** | Is the generated eliminator only a catamorphism, or at least **paramorphic** (fold + access to the original sub-term)? | `para` is needed constantly (want the tail *and* its result). Ref: Meijer/Fokkinga/Paterson, *Bananas…*. |
| **Type-equality witnesses** | Provide a first-class `TypeEq<A, B>` / `Refl` value as the *sound* replacement for the `as!` casts `WhenToUseAGADT.md` indicts? | The principled GADT tool for equalities even the visitor can't recover. |
| **Strict positivity** | At minimum document the requirement; ideally **diagnose** a `Recur` marker in a function-argument (negative) position. | Soundness guardrail: non-strictly-positive "inductive" types break totality. |
| **Encoding choice** | Initial/GADT (this design) vs. **tagless-final** (constructors as protocol requirements, interpreters as conformances) vs. **Data types à la carte** (functor coproducts) for user-extensible constructor sets. | Expression-problem stance. Swift protocols make tagless-final unusually idiomatic; the current `Induction`-witness design is already halfway there. |

### 14.3 Roadmap-critical extensions (beyond this plan, but design should not preclude them)

1. **Coinduction — final coalgebras `νF` + `unfold` (anamorphism).** This design is purely
   inductive (`μF`, `fold` only). Session-type continuations, effect handlers, and streams are
   **coinductive**. A "full-blown inductive type system" aimed at effects/sessions must eventually
   generate the coinductive dual (same cases spec, elimination by *observation*/`unfold` rather than
   construction/`fold`). **Do not bake in assumptions that forbid a `~Escapable`/lazy carrier.**
2. **Linearity (`~Copyable` inductive/coinductive structures).** The project's stated direction is
   affine/linear types for concurrency. Session types are *linear coinductive* structures (a channel
   consumed exactly once, step by step). The generated constructors and eliminator should be
   designed so a `~Copyable` carrier is not architecturally excluded (interacts with the
   non-escaping-closure `fold` contract in §8).

These two — coinduction and linearity — are the difference between reaching session types/effects
and stalling short of them. They are explicitly **out of scope for the first `@GADT` plan** but are
the reason the encoding choices in §14.2 matter now rather than later.

### 14.4 Literature-review outcome (deep-research run `wf_d87b1265-09b`, 2026-07-24)

The literature review (full report: Part C of `2026-07-24-inductive-types-research.md`) **confirms and
sharpens** this framing and **contradicts nothing**:

- **Validated:** the macro = initial algebra `μF` of a **polynomial functor**, which is the *proven
  normal form* for all strictly positive types (Abbott–Altenkirch–Ghani). Crucially, a *generic*
  fixpoint (`Mu f`/`cata` over "any functor") **requires HKT Swift lacks**, so **per-datatype
  monomorphization (struct-per-case + datatype-specific `fold`/`accept`) is the correct route, not a
  compromise** — direct support for decisions §3.3 and §3.5.
- **Reinforced:** the same container framework yields `νF` from the *same* cases spec → the eventual
  coinductive dual (§14.3.1) is a natural extension, not a redesign. Tagless-final is fully idiomatic
  in Swift today and **provably interconvertible** with the initial encoding (Böhm–Berarducci) — the
  `Induction`-witness design is already near-tagless-final (§14.2 encoding axis).
- **New capability to record:** the **derivative of a datatype = its one-hole-context zipper**,
  generic for all polynomial functors — a future codegen opportunity for navigation/traversal
  (relevant to optics). Differentiating a `μ` yields a `μ`.
- **Elevated follow-up (research gap):** the run returned **zero verified claims** on **linear/affine
  session types and `~Copyable` analogues** — the roadmap-critical §14.3.2 item. This is now the
  **top of the follow-up research queue** (see Part C, §C.4.1); it is *not* a blocker for the first
  `@GADT` plan.
