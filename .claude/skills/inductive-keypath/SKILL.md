---
name: inductive-keypath
description: This skill should be used when the user asks how to use the InductiveKeyPath library, navigate struct hierarchies with lenses, embed or extract enum cases with prisms, compose optic paths, or use @BorrowedWitness, @GADT, or algebra operators.
metadata:
  type: skill
  short-description: Type-safe optic paths for Swift structs and enums.
---

# InductiveKeyPath

## Goal

Add type-safe, composable optic paths to Swift types using the `InductiveKeyPath`
library to:

- Navigate multi-hop struct hierarchies without string fragility
- Compare paths structurally (is A an ancestor of B? are they the same path?)
- Embed/extract enum associated values without verbose pattern-matching
- Write generic algorithms over optic paths, independent of concrete types

The library has two path families — **lenses** (product types / structs) and
**prisms** (sum types / enums) — sharing a single algebra over a uniform
`componentKeyPaths: [String]` component representation. A future **traversal** family
will extend the same hierarchy.

## Quick start

```swift
import InductiveKeyPath    // lenses
import InductiveCasePath   // prisms
import OpticsMacros        // #inductive, @Lens, @Prism
```

Add `KeyPathAlgebra` and/or `CasePathAlgebra` when using `~=`, subpath ordering, or
hash-keyed path tables.

## API interface

Core protocols:
- `Sources/TypeFamilies/DependentTypes.swift` — `DependentTypes<D>` (type-level value)
- `Sources/TypeFamilies/CasePathable.swift` — `CasePathable`, `CasePathIterable`
- `Sources/TypeFamilies/AnyCasePath.swift` — `AnyCasePath<Root, Value>`
- `Sources/TypeFamilies/CasePathTypes.swift` — `Case<Value>`, `CaseKeyPath` typealias

GADT element protocols:
- `Sources/InductiveKeyPath/InductiveKeyPath.swift` — `InductiveKeyPath` namespace with `Leaf` and `Branch` GADT structs
- `Sources/InductiveKeyPath/InductiveKeyPathElement.swift` — `InductiveKeyPathElement` protocol
- `Sources/InductiveCasePath/InductiveCasePath.swift` — `InductiveCasePath` namespace with `Leaf` and `Branch` GADT structs

Algebra operators:
- `Sources/KeyPathAlgebra/OpticPathAlgebra.swift` — lens algebra
- `Sources/CasePathAlgebra/PrismPathAlgebra.swift` — prism algebra
- `Sources/OpticsAlgebra/MixedPathAlgebra.swift` — mixed operators (`>=~?`, `<=~?`, `classifyMixed`)

Macros:
- `Sources/KeyPathAlgebra/AttachedMacros.swift` — `@Lens(keyPath:)` forms
- `Sources/InductiveCasePath/Macros.swift` — `@Prism`, `@Prism(casePath:)`, `#inductive` (case path overload)
- `Sources/InductiveKeyPath/Macros.swift` — `#inductive` (key path overload)

## GADT type hierarchy

```
InductiveKeyPathElement<Root, Value>          — base protocol, Sendable, Hashable
├── InductiveKeyPath.Leaf<Root, Value>        — single-hop key path (First == Value)
└── InductiveKeyPath.Branch<Root, Next, Tail> — multi-hop (First == Next)

InductiveKeyPathVisitor                       — allocation-free GADT elimination via static dispatch
BorrowedInductiveKeyPathElement<Root, Value>  — ~Copyable, ~Escapable borrowed witness (macro-generated)
MutableBorrowedInductiveKeyPathElement<Root, Value>  — mutable borrowed witness (macro-generated)

InductiveCasePathElement<Root, Value>         — base protocol for case paths
├── InductiveCasePath.Leaf<Root, Value>       — single-hop case path
└── InductiveCasePath.Branch<Root, Next, Tail> — multi-hop case path

InductiveCasePathVisitor                      — allocation-free GADT elimination for case paths
BorrowedInductiveCasePathElement<Root, Value> — ~Copyable, ~Escapable borrowed witness (macro-generated)
MutableBorrowedInductiveCasePathElement<Root, Value>  — mutable borrowed witness (macro-generated)

DependentTypes<D>                             — type-level value; conformers have no stored properties
```

---

## LENSES — struct / product-type paths

### How to promote a key path to a type

Annotate an empty struct with `@Lens(keyPath:)`. The macro generates a single
`DependentTypes` conformance where `D` is the GADT type:

```swift
@Lens(keyPath: \Company.division)
public struct CompanyDivision {}

// Generated:
// extension CompanyDivision: DependentTypes {
//     public static let value = InductiveKeyPath.Leaf(step: \Company.division, name: "division")
// }
// CompanyDivision.D == InductiveKeyPath.Leaf<Company, Division>
// CompanyDivision.value.keyPath == \Company.division
// CompanyDivision.value.componentKeyPaths == ["division"]
```

Multi-hop paths produce nested `Branch` wrappers:

```swift
@Lens(keyPath: \Company.division.region.hub)
public struct CompanyToHub {}

// extension CompanyToHub: DependentTypes {
//     public static let value = InductiveKeyPath.Branch(
//         step: \Company.division, name: "division",
//         tail: InductiveKeyPath.Branch(
//             step: \Division.region, name: "region",
//             tail: InductiveKeyPath.Leaf(step: \Region.hub, name: "hub")
//         )
//     )
// }
// CompanyToHub.D == InductiveKeyPath.Branch<Company, Division, InductiveKeyPath.Branch<Division, Region, InductiveKeyPath.Leaf<Region, Hub>>>
```

Generic form (root as a type argument):

```swift
@Lens<Company>(keyPath: \.division.region.hub)
public struct CompanyToHub {}
```

### How to construct a path value at the call site

Use `#inductive` for runtime value construction without type promotion:

```swift
let div  = #inductive(\Company.division)             // any InductiveKeyPathElement<Company, Division>
let full = #inductive(\Company.division.region.hub)  // any InductiveKeyPathElement<Company, Hub>
// Concrete types: InductiveKeyPath.Leaf<...> and InductiveKeyPath.Branch<...> respectively
```

### How to read a value through a lens path

```swift
let hub = company[keyPath: CompanyToHub.value.keyPath]  // Hub
let div = company[keyPath: div.keyPath]                  // Division (from #inductive)
```

### How to inspect the GADT structure

```swift
// Pattern match via match discriminator (no associated values):
switch full.match {
case .leaf:   print("single-hop leaf")
case .branch: print("multi-hop branch")
}

// Structural fold — branch arm receives concrete Self, no heap:
full.fold(
    leaf:   { leaf in print(leaf.step) },
    branch: { branch in print(branch.componentKeyPaths) }
)

// Ergonomic fold — branch arm is (any InductiveKeyPathElement<Root,Value>):
full.fold(
    leaf:   { leaf in print(leaf.step) },
    branch: { any in print(any.componentKeyPaths) }
)

// Visitor dispatch — allocation-free, static monomorphization:
struct PrintVisitor: InductiveKeyPathVisitor {
    typealias Root = Company; typealias Value = Hub; typealias Result = Void
    mutating func visitLeaf(_ leaf: InductiveKeyPath.Leaf<Company, Hub>) { print(leaf.name) }
    mutating func visitBranch<Next, Tail: InductiveKeyPathElement>(
        _ branch: InductiveKeyPath.Branch<Company, Next, Tail>
    ) where Tail.Root == Next, Tail.Value == Hub { print(branch.name) }
}
var v = PrintVisitor()
full.accept(&v)

// Borrowed witness — allocation-free access to non-generic requirements:
full.withBorrowedWitness { bw in
    print(bw.componentKeyPaths)  // [String]
    print(bw.match)              // .branch
}

// Component names (always available):
CompanyToHub.value.componentKeyPaths  // ["division", "region", "hub"]
```

---

## PRISMS — enum / sum-type paths

### How to add case paths to an enum

Annotate the enum with `@Prism`. The macro generates two layers:

```swift
@Prism
public enum NetworkError: Error, Sendable {
    case timeout(Duration)
    case notFound(URL)
    case serverError(Int, String)
}
```

This generates:
- **Layer 1** — `CasePathable` conformance with `AllCasePaths` (enables `\NetworkError.Cases.timeout` syntax)
- **Layer 2** — `{CaseName}Path: DependentTypes` structs directly on the enum extension

```swift
// Layer 2 generated:
extension NetworkError {
    public struct TimeoutPath: DependentTypes {
        public static let value = InductiveCasePath.Leaf(
            casePath: \NetworkError.Cases.timeout, name: "timeout"
        )
    }
    // TimeoutPath.D == InductiveCasePath.Leaf<NetworkError, Duration>
}
```

Access: `NetworkError.TimeoutPath.value` — the promoted `InductiveCasePath.Leaf`.

### How to promote a case path to a type (struct form)

Use `@Prism(casePath:)` on an empty struct, mirroring `@Lens(keyPath:)`:

```swift
@Prism(casePath: \OrgUnit.Cases.division)
public struct OrgUnitDivisionPath {}

// extension OrgUnitDivisionPath: DependentTypes {
//     public static let value = InductiveCasePath.Leaf(
//         casePath: \OrgUnit.Cases.division, name: "division"
//     )
// }
```

### How to check if an enum value is a certain case

```swift
err.is(\NetworkError.Cases.timeout)   // Bool
```

### How to extract an associated value

```swift
err[case: \NetworkError.Cases.timeout]   // Duration?
```

### How to embed a value into an enum case

```swift
NetworkError.allCasePaths.timeout.embed(.seconds(30))   // NetworkError
```

### How to pattern match in a switch

```swift
switch err {
case \NetworkError.Cases.timeout: ...
case \NetworkError.Cases.notFound: ...
}
```

---

## ALGEBRA — shared operators

All operators compare `componentKeyPaths: [String]` sequences. They work on any
`InductiveKeyPathElement` or `InductiveCasePathElement` conformers with the same `Root`.

### How to compare key paths

```swift
let full = CompanyToHub.value              // 3-hop GADT value
let div  = #inductive(\Company.division)  // any InductiveKeyPathElement<Company, Division>

div.isSuperpath(of: full)   // true  — div is a prefix of full
full.isSubpath(of: div)     // true  — full extends div
classify(div, full)         // .superpath
```

**Extensional operators** (via `>=~` infix, go through cut-eliminated `componentKeyPaths`):

| Operator | Meaning |
|---|---|
| `p >=~ q` | p's components are a prefix of q's — p is ancestor-or-equal |
| `p <=~ q` | q's components are a prefix of p's — p is descendant-or-equal |
| `p >~ q`  | p is a strict ancestor (prefix and not equal) |
| `p <~ q`  | p is a strict descendant |
| `p ~= q`  | Same component sequence regardless of Swift type |
| `classify(p, q)` | Returns `KeyPathRelationship`: `.equal`, `.superpath`, `.subpath`, `.unrelated` |

### How to compare prism paths

Same operators, same semantics applied to `InductiveCasePathElement` conformers:

```swift
let div = OrgUnit.DivisionPath.value
let con = OrgUnit.ContractorPath.value

classify(div, con)  // .unrelated — different cases
div ~= div          // true
```

---

## INDUCTIVE KEY PATHS — value-level paths

The concrete GADT constructors are `InductiveKeyPath.Leaf<Root, Value>` (single hop)
and `InductiveKeyPath.Branch<Root, Next, Tail>` (multi-hop). `#inductive` returns a
concrete GADT type:

```swift
// Leaf (single hop):
let leaf = #inductive(\Company.division)
// type: any InductiveKeyPathElement<Company, Division>
// concrete: InductiveKeyPath.Leaf<Company, Division>

// Branch (two hops):
let branch = #inductive(\Company.division.region)
// type: any InductiveKeyPathElement<Company, Region>
// concrete: InductiveKeyPath.Branch<Company, Division, InductiveKeyPath.Leaf<Division, Region>>

// Access the composed KeyPath:
leaf.keyPath    // KeyPath<Company, Division>
branch.keyPath  // KeyPath<Company, Region>   (appends hops automatically)

// Discriminate via match (pure tag, no associated values):
switch branch.match {
case .leaf:   print("leaf")
case .branch: print("branch")
}

// Structural fold — concrete Self in branch arm:
branch.fold(
    leaf:   { l in print(l.keyPath) },
    branch: { b in print(b.componentKeyPaths) }
)
```

---

## BORROWED WITNESS — zero-heap allocation via `@BorrowedWitness`

`@BorrowedWitness` on a protocol generates a static vtable, a `~Copyable, ~Escapable`
borrowed witness struct, and scoped entry points for allocation-free dynamic dispatch.

```swift
// Read-only access (any InductiveKeyPathElement conformer):
ikpValue.withBorrowedWitness { bw in
    print(bw.componentKeyPaths)  // [String] — forwarded via vtable
    print(bw.match)              // .branch or .leaf
    print(bw.keyPath)            // KeyPath<Root, Value>
}

// Mutable access — protocol must have get-set properties:
ikpValue.withMutableBorrowedWitness { mbw in
    mbw.someSettableProperty = newValue  // mutation forwarded via mutable vtable slot
}
```

The generated types are `~Escapable` — they cannot outlive the `withBorrowedWitness`
closure scope. This is compiler-enforced; no escaping is possible.

**What @BorrowedWitness handles:** non-generic instance properties (`get` and `get set`),
non-generic instance functions (including `throws` variants), get-only and `get set`
subscripts, associated-type constraints/defaults, protocol-level `where` clauses.

**Diagnostics:** `static` requirements emit a note (excluded); `init` requirements and
`async` functions emit errors (incompatible with the synchronous vtable pattern); protocol
inheritance from non-system types emits a note (requirements not collected).

---

## @GADT — enum-to-GADT struct lifting

`@GADT` lifts a typed enum into GADT form by generating one peer struct per case.
Apply to an enum that inherits from at least one non-system protocol:

```swift
@GADT
enum MyList<Element>: ListElement {
    case cons(head: Element, tail: some ListElement<Element>)
    case empty
}
// Generated peer structs (at the same scope as MyList, not nested):
// struct Cons<Element, Tail: ListElement>: ListElement {
//     public let head: Element
//     public let tail: Tail
//     #warning("Implement ListElement conformance on Cons")
// }
// struct Empty<Element>: ListElement {
//     #warning("Implement ListElement conformance on Empty")
// }
```

The target protocol is the first non-system protocol in the enum's inheritance clause.
Each generated struct gets a `#warning` conformance stub — supply the protocol
implementation on each generated struct. The enum's case constructors are deprecated in favor of the generated structs.

`some P<A, B>` associated-value types produce generic constraints and `where` clauses:
`tail: some ListElement<Element>` → `Tail: ListElement` generic parameter; free type
args (those not in the enum's generic params) become unconstrained params with a
`where Tail.AssocType == FreeVar` clause.

The enum's access modifier (`public`, `package`) and all extra conformances from its
inheritance clause (`@unchecked Sendable`, `Equatable`, `Hashable`, etc.) are propagated
verbatim to every generated peer struct.

Note: `@GADT` generates `Leaf`-equivalent structs for `InductiveKeyPath` and
`InductiveCasePath` but cannot yet generate `Branch`-equivalent structs — Swift enum
cases cannot declare per-case free type parameters (`Next`). OQ3 items 3–4 (typealias
stubs and `Branch` generic redesign) are deferred to Plan 2.11.

---

## VERIFICATION — prism laws

Both laws must hold for every `CasePathable` conformance:

```swift
// Use RunCodeSnippet to verify:
let p = MyEnum.allCasePaths.someCase
let v: SomeType = ...

// Law 1 — embed then extract is identity
assert(p.extract(from: p.embed(v)) == v)

// Law 2 — extract then embed is identity on matched cases
let root = MyEnum.someCase(v)
assert(p.embed(p.extract(from: root)!) == root)

// Wrong case must return nil
assert(p.extract(from: MyEnum.differentCase(...)) == nil)
```
