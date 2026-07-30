# InductiveKeyPath — Evolution

This document records hard migration constraints — constructs that were valid in a
prior version and are now errors. All items listed here are **build errors** in the
current package. Do not use them.

---

## Import Path Migration (0.2.3 — Plan 2.3)

Prism types and operators were moved out of `InductiveKeyPath` and `KeyPathAlgebra`
into dedicated targets. Importing the old modules for these symbols is now an error.

| Symbol(s) | Old import | New import |
|:--|:--|:--|
| `InductiveCasePath`, `InductiveCasePathElement` | `import InductiveKeyPath` | `import InductiveCasePath` |
| `PrismPathAlgebra` operators (`>=~`, `<=~`, `>~`, `<~`, `~=`, `classify`) | `import KeyPathAlgebra` | `import CasePathAlgebra` |
| Mixed-path operators (`>=~?`, `<=~?`, `>~?`, `<~?`, `~=?`, `classifyMixed`) | `import KeyPathAlgebra` | `import OpticsAlgebra` |
| `@Prism` macro | `import InductiveKeyPathMacros` | `import OpticsMacros` |

**Do not** `import InductiveKeyPath` for prism types — they no longer live there.
**Do not** `import InductiveKeyPathMacros` — the target was renamed to `OpticsMacros`.

No re-export shims are provided. Callers must update their import statements.

---

## GADT Constructor Renaming (0.2.7 — Plan 2.7)

The flat top-level GADT constructor names were moved into caseless namespace enums.
Using the old flat names is now an error.

| Construct | Prohibited since | Use instead |
|---|---|---|
| `InductiveKeyPathLeaf` | 0.2.7 | `InductiveKeyPath.Leaf` |
| `InductiveKeyPathBranch` | 0.2.7 | `InductiveKeyPath.Branch` |
| `InductiveCasePathLeaf` | 0.2.7 | `InductiveCasePath.Leaf` |
| `InductiveCasePathBranch` | 0.2.7 | `InductiveCasePath.Branch` |

**Do not** use the flat names — they no longer exist as top-level types.
The namespace enums (`InductiveKeyPath`, `InductiveCasePath`) are caseless and not
instantiable; they serve purely as namespaces for their nested constructor structs.

---

## Protocol Stack Removal (0.2.8 — Plan 2.8)

The four protocol types and associated overloads were removed as part of the `@Lens`
and `@Prism` macro rework. The GADT encoding in `DependentTypes<D>` makes them
unnecessary — all intermediate types are preserved in `D`'s type parameters.

| Construct | Prohibited since | Use instead |
|---|---|---|
| `LensTypes` | 0.2.8 | `DependentTypes where D: InductiveKeyPathElement` |
| `PrismTypes` | 0.2.8 | `DependentTypes where D: InductiveCasePathElement` |
| `OpticPathTypes` | 0.2.8 | Removed — no replacement; use GADT element protocols |
| `OpticTypes` | 0.2.8 | Removed — no replacement; use GADT element protocols |
| `@Lens(keyPath:names:)` | 0.2.8 | `@Lens(keyPath:)` — no nested structs to name |
| `@Prism` `Prisms` namespace | 0.2.8 | `{CaseName}Path` structs directly on enum extension |
| `{CaseName}Node` struct suffix | 0.2.8 | `{CaseName}Path` |

**Do not** define or import `LensTypes`, `PrismTypes`, `OpticPathTypes`, or `OpticTypes`.
**Do not** use `@Lens(keyPath:names:)` — the `names:` overloads no longer exist.
**Do not** access case paths via `{EnumType}.Prisms.{caseName}` — use `{EnumType}.{CaseName}Path.value`.

---

## @GADT Redesign (0.2.13 — Plan 2.13)

`@GADT` was rebuilt to generate the full induction scaffolding — the `Induction` protocol,
the `Match` discriminator, the `Visitor` protocol, one struct per case with recursive slots
lifted to constrained generic tails, and `match`/`fold`/`accept` wiring — from a readable ADT
`Signature` enum. Its 0.2.10 contract is broken; the following are now build errors.

| Construct (valid in 0.2.10) | Prohibited since | Use instead |
|---|---|---|
| `@GADT` with no arguments | 0.2.13 | `@GADT(namespace: <NamespaceEnum>.self)` — `namespace:` is **required** (add `operations: <OpsProtocol>.self` to name the protocol the generated `Induction` refines) |
| `@GADT`-generated deprecation extension on the enum's case constructors | 0.2.13 | Removed — the ADT enum is kept, not deprecated; construct via the generated case structs (each now has a public memberwise `init`, 0.2.14) |
| Recursive associated values written as `any P` (erased, heap) | 0.2.13 | The library ``Inductive`` marker in the slot; the macro lifts it to a constrained generic tail |
| A non-system marker/domain protocol **required** in the `Signature` enum's inheritance clause | 0.2.14 | The spec enum is a **bare case list**; name the protocol `Induction` refines via `@GADT(operations:)` (the `noTargetProtocol` requirement was removed) |

**Do not** apply `@GADT` without a `namespace:` argument — the macro emits a
`missingNamespaceArgument` error, because a peer macro cannot read its enclosing type's name.
**Do not** expect a deprecation extension on the annotated enum — the redesign keeps the ADT as
idiomatic documentation and the erased-view path; the extension role was removed.
**Do not** write a recursive slot as `any P` — mark it with `Inductive<…>`; an `Inductive` in a
function-argument (negative) position is a `recurInNegativePosition` error (strict positivity).

As of 0.2.14 (Plan 2.14) `@GADT` **is** dogfooded onto the shipping
`InductiveKeyPath`/`InductiveCasePath` `Leaf`/`Branch`/`Match` families — they are now generated
from bare `@GADT` `Signature` enums, and the hand-written structs and the vestigial `First`
associated type are **removed**. The Plan 2.13 `@BorrowedWitness` blocker was resolved by naming a
hand-written operations protocol (`KeyPathOperations` / `CasePathOperations`) via `@GADT(operations:)`
and applying `@BorrowedWitness` to that protocol (its extension role delivers `withBorrowedWitness`
normally); the generated `Induction` refines it, and `InductiveKeyPathElement` / `InductiveCasePathElement`
(and the `*Visitor` protocols) are now typealiases to the generated `Induction` / `Visitor`.

---

## Non-Copyable `.borrowed` `@GADT` Families (0.3.1 — Plan 3.1)

`@GADT(witness: .borrowed)`-generated types and their shared base protocols changed ownership.
A long inductive `.borrowed` chain is no longer required to be passed by copy — the point of the
`.borrowed` mode. This is **breaking for `.borrowed` consumers only**; the shipping `.none`
families (`InductiveKeyPath`, `InductiveWritableKeyPath`, `InductiveCasePath`) are unchanged.

| Construct (valid in 0.3.0) | Prohibited since | Use instead |
|---|---|---|
| Copying a `.borrowed`-generated `Induction`/`Visitor`/case struct | 0.3.1 | They are now `~Copyable`; move (`consuming`) or borrow the value — do not copy it |
| Copying / escaping a `BorrowedInduction` or `MutableBorrowedInduction` witness | 0.3.1 | The witnesses are `~Copyable & ~Escapable`; use them only inside `withBorrowedWitness` / `withMutableBorrowedWitness`, and do not let them outlive the closure |
| Relying on `InductiveElement` / `BorrowedWitnessProviding` being `Copyable & Escapable` | 0.3.1 | Both are now `~Copyable & ~Escapable` (a widening) — a `Copyable & Escapable` conformer still conforms, so no shipping caller changes |
| Storing a bare non-copyable-conforming element in `Inductive.child` | 0.3.1 | `Inductive` stays `Copyable`; its child is `any (InductiveElement & Copyable)` (D3 split-base fallback) — non-copyable `.borrowed` families do not participate in the erased-carrier walk |

**Migration.** A `.borrowed` value can no longer be assigned to two bindings or captured by copy;
borrow it (`borrowing`) for reads or move it (`consuming`) to transfer ownership. Setter access to
a writable `.borrowed` family goes through `withMutableBorrowedWitness(&self)`, whose witness is
`~Copyable & ~Escapable` and scope-bound. The case types remain `~Copyable` and **Escapable**, so
they are still constructible and returnable — `~Escapable` lives on the transient witness, never on
the case value (Plan 3.1 D2/D6). This also **repeals Plan 2.14 OQ1 finding #2**
(`BorrowedWitnessProviding` was pinned `Copyable`); see Plan 3.1 Decision Log D4.

---

## Non-Copyable Sibling Families (0.3.6 — Plan 3.7) — additive, no prohibition

Plan 3.7 adds a **non-copyable sibling** for each of the three shipping optics —
`NonCopyableInductiveKeyPath`, `NonCopyableInductiveCasePath`,
`NonCopyableInductiveWritableKeyPath`, plus the shared `NonCopyableInductivePath` borrowing-comparison
bound. This change is **purely additive**: it introduces new symbols and **prohibits no construct**.
Nothing valid in `0.3.5` becomes a build error in `0.3.6`.

- The three shipping families (`InductiveKeyPath`, `InductiveWritableKeyPath`, `InductiveCasePath`)
  keep their `Copyable & Escapable` shape, their `@unchecked Sendable, Hashable, Equatable`
  conformances, their value-algebra (`~=`, prefix/comparison operators, `Set`/`Dictionary` storage),
  and their by-value call sites **byte-for-byte**.
- `#inductive`, `#inductiveWritable`, `#keypath`, `@Lens`, `@Prism`, `@GADT`, and `@BorrowedWitness`
  are unchanged for every existing spelling. The non-copyable variants are reached only by naming a
  `NonCopyable*` namespace's `Leaf`/`Branch` directly.

**No migration is required.** The siblings are `~Copyable` (an affine path, never copied wholesale):
reads/writes go through the borrowed witness and path comparison through the borrowing-receiver
`~=` / prefix operators over `componentKeyPaths`. They deliberately do **not** conform to
`Hashable`/`Equatable` and cannot be stored in a `Set`/`Dictionary` — a `~Copyable` type cannot
satisfy those protocols; use the Copyable shipping family when value-algebra or collection storage
is needed. See Plan 3.7 Decision Log D1/D2/D5.

---

## Existential-Free, Zero-Heap GADT Substrate (0.3.12 — Plan `2026-07-28-existential-free-zero-heap-gadt-specification-erased-walk`)

The `@GADT` specification substrate was made existential-free and zero-heap. Three constructs that
were valid in 0.3.11 are now build errors. (Version is the computed `patch` bump of the current max
tag; see the plan's `> **Release:** patch` header.)

| Construct (valid in 0.3.11) | Prohibited since | Use instead |
|---|---|---|
| `Inductive.child` — a stored `any (InductiveElement & Copyable)` on the erased-spec-walk marker | 0.3.12 | The marker is a **fieldless phantom** `struct Inductive<each Index> {}`; the macro reads it syntactically. The concrete tail on the generated case struct is the walk — no stored existential (D1) |
| The `any`-boxing ergonomic `fold(leaf:branch: (any …Element<Root,Value>) -> R)` overload (and its `FoldVisitor` adapter) | 0.3.12 | The generic `Visitor`/`accept` walk or the structural `fold(leaf:branch: (Self) -> R)` + the `_dropFirstThen`/`_firstComponent` peel — each takes the concrete node, no `any`, no heap (D4) |
| Component `name` stored as `String` in a `Leaf`/`Branch` case struct | 0.3.12 | Component `name` is `StaticString` (a compile-time constant, zero-heap) across all six families; the `[String]` `componentKeyPaths` normal form survives only gated `#if !EMBEDDED_SWIFT` (D3) |

**Do not** add a stored `child` (or any `any …` payload) to `Inductive` — it is phantom; the Plan 3.1
D3 split-base confinement machinery that constrained the child to `Copyable` was deleted with it.
**Do not** call an ergonomic `fold` that boxes each branch node into `any …Element` — it no longer
exists; a heterogeneous non-generic closure cannot receive branch nodes without erasure, so the whole
overload retired rather than being gated. **Do not** store a component `name` as `String` — the
stored field is `StaticString`; a `String` literal will still bridge at the `#inductive`/`@Lens`/
`@Prism` term-former call sites, but the stored representation is zero-heap.

The peel primitive (`_firstComponent`/`_dropFirstThen`/`_checkPrefix`) is the existential-free
demand-driven erased walk that replaces the boxed carrier; it rides only the three Copyable linear
path families (`InductiveKeyPath`, `InductiveWritableKeyPath`, `InductiveCasePath`). The `.borrowed`
families keep their borrowed-witness walk unchanged (plan Non-Goals). The `Components` type-level
path-length encoding (`StructuralProduct`) was **deferred** — the `compositional-ai-macros` dependency
could not be integrated under the current `swift-syntax` pin (see the plan's Phase 0 resolution); no
`Components` associated type ships, and this is additive-when-it-lands, not a prohibition.

---
