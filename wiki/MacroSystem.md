---
type: knowledge
domain: tech
created: 2026-07-12
updated: 2026-07-15
confidence: high
source: memory-migration
---

# MacroSystem

Three macro entry points for constructing free-category morphisms, at different levels of abstraction.

---

## `#inductive` — expression term former

Constructs an `InductiveKeyPath` value from a composed key path literal. Root type must be explicit.

```swift
#inductive(\Base1.i)
// → InductiveKeyPath<Base1, Never, Int>

#inductive(\Parent1.base1.i)
// → InductiveKeyPath<Parent1, Base1, Int>

#inductive(\GrandParent.parent1.base1.i)
// → InductiveKeyPath<GrandParent, Parent1, Int>
// expands to: InductiveKeyPath(\GrandParent.parent1, InductiveKeyPath(\.base1, \.i))
```

`#keypath` declaration macro wraps `#inductive` and emits a `let` or `static let` binding with optional access modifier and `static:` flag.

---

## `@Inductive(keyPath:)` — prefix lattice term former

Generates a full prefix struct hierarchy: one `DependentTypes`-conforming struct per hop, each holding the path from `Root` up to that hop. Two equivalent syntactic forms:

```swift
@Inductive(keyPath: \Company.division.region.hub)
// OR
@Inductive<Company>(keyPath: \.division.region.hub)

// Generates:
// CompanyDivisionRegionHub.Division.value            : Company → Division
// CompanyDivisionRegionHub.Division.Region.value     : Company → Region
// CompanyDivisionRegionHub.Division.Region.Hub.value : Company → Hub
// CompanyDivisionRegionHub.value                     : Company → Hub (= Hub.value)
```

Explicit-names form: `@Inductive(keyPath:names:)`.

The prefix lattice is partially ordered by superpath: `Division ≥ Region ≥ Hub ≡ CompanyDivisionRegionHub`.

---

## `@Prism` — three-layer enum annotation

Applied to an enum, generates all three prism layers:

- **Layer 1** — `CasePathable` + `AllCasePaths` (Plan 1 foundation, unchanged)
- **Layer 2** — `InductiveCasePath` statics per case in `Prisms` namespace
- **Layer 3** — `{CaseName}Node: PrismTypes` structs inside `Prisms`

```swift
@Prism
enum OrgUnit { case division(Division); case contractor(String); case inactive }

// OrgUnit.Prisms.division : InductiveCasePath<OrgUnit, Never, Division>
// OrgUnit.Prisms.DivisionNode : PrismTypes
```

The `Node` suffix on Layer 3 structs is mandatory — avoids `typealias Value = Division` resolving to itself.

See [[DependentTypes]], [[InductiveKeyPath]], [[Prism]], [[Lens]], [[Reference/swift-case-paths]] (provides `@CasePathable` on which `@Prism` Layer 1 depends).
