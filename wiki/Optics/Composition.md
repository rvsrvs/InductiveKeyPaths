---
type: knowledge
domain: tech
created: 2026-07-15
updated: 2026-07-18
confidence: high
source: ingest
---

# Composing Optics in Swift

The central guide to how InductiveKeyPath implements the Haskell optics hierarchy in Swift.
Covers the three-mechanism approach (**InductiveTypes** + **DependentTypes** + **OpticsTypes**),
how they map to the Van Laarhoven / type-family encoding, and how to write composition in
practice at each level.

Related theory: [[Optics/Van-Laarhoven]], [[Learning/Kmett-Lenses-Talk]], [[CategoryTheory]].

---

## Why Swift Can't Just Copy Haskell

Haskell's `lens` library encodes all optics as a single higher-rank polymorphic function:

```haskell
type Lens s t a b = forall f. Functor f => (a -> f b) -> s -> f t
```

Composition is ordinary function composition `(.)`. The functor constraint on `f` determines
the optic tier. It works because Haskell supports:

- **Higher-rank polymorphism** (`forall f. ...` in a type synonym)
- **Type families / type synonyms** that introduce type-level functions
- **Type class constraints** as compile-time predicates over `f`

Swift has none of these in the same form. What Swift **does** have:

| Swift capability | Haskell analog |
|---|---|
| `protocol` with `associatedtype` | type class |
| `KeyPath<Root, Value>` | morphism in the product-type category (compiler-synthesised) |
| `CaseKeyPath<Root, Value>` | morphism in the coproduct category (compiler-synthesised via `@CasePathable`) |
| `some Protocol` (opaque) / `any Protocol` (boxed existential) | reverse-generic hide / runtime existential — see [[TypeTheory/Opaque-Types]] |
| Swift macros (SE-0389) | Template Haskell / GHC.Generics derivation |
| `~Copyable`, `~Escapable` | affine / linear type annotations |

The gap: Swift cannot write `forall f. Functor f => ...` and therefore cannot unify all optics as
one type. Instead, InductiveKeyPath uses **three orthogonal mechanisms** to reconstruct the same
hierarchy.

**`some` vs `any` (do not conflate):** TSPL + SE-0335 treat them as dual keywords — opaque `some P`
preserves a single underlying type identity; boxed `any P` erases identity for runtime flexibility
and may insert a box. IKP’s recursive `.branch` child is **`any`**, not `some` (required spelling
for PAT existentials). See [[TypeTheory/Opaque-Types]], [[Content/SE-0335-Existential-Any]],
[[Content/TSPL-Opaque-and-Boxed-Protocol-Types]], [[GADT]].

---

## The Three Mechanisms

### 1 — OpticsTypes (Protocol Stack)

The **protocol stack** is the Swift analog of Haskell's type class hierarchy for optics.
Each protocol level adds one categorical commitment.

```
OpticsTypes           — Root + Value (no categorical commitment)
  └─ OpticPathTypes   — adds Predecessor (provenance tracking) + components: [AnyKeyPath]
       ├─ LensTypes   — morphism in Swft: step is a total KeyPath<Predecessor, Value>
       ├─ PrismTypes  — morphism in Kleisli(Maybe): step is a CaseKeyPath<Predecessor, Value>
       ├─ AffineTypes — morphism in Kleisli(Maybe): heterogeneous step sequence (Plan 5)
       └─ TraversalTypes — morphism in the fan-out category (Plan 4)
```

**What "categorical commitment" means here:**
- `LensTypes` → this step always succeeds (total projection, struct field)
- `PrismTypes` → this step may fail (partial projection, enum case extraction)
- `AffineTypes` → the full path from Root to Value may fail (mixed struct+enum steps)
- `TraversalTypes` → the path reaches 0-or-more targets (collection elements)

The protocol layer is **static**. It exists at compile time as type constraints. Operations at
this level have zero runtime cost — the `components: [AnyKeyPath]` arrays are `static let`
values read directly from the type.

### 2 — InductiveTypes (Value-Level Recursive Enum)

The **inductive type** is a recursive enum that preserves the first intermediate type `Next` —
the type information that Swift's native `KeyPath` erases. This is the **free category
morphism** that lifts back across Swift's quotient map.

```swift
// Getter / read-only lens:
public enum InductiveKeyPath<Root, Next, Value>: InductiveTypes {
    case leaf(KeyPath<Root, Value>)          // single hop; Next == Never
    case branch(
        keyPath: KeyPath<Root, Next>,        // first hop (total)
        child:   any InductiveKeyPathElement<Next, Value>  // tail (existential)
    )
}

// Prism (Plan 2):
public enum InductiveCasePath<Root, Next, Value>: InductiveTypes {
    case leaf(CaseKeyPath<Root, Value>)      // single case; Next == Never
    case branch(
        caseKeyPath: CaseKeyPath<Root, Next>,
        child: any InductiveCasePathElement<Next, Value>
    )
}
```

**Why the `any` existential?** Swift enum cases cannot introduce their own type parameters —
a GADT limitation. The child's inner intermediate type is erased to `any InductiveKeyPathElement`.
See [[GADT]] for the full constraint and the `IKPBranch`/`IKPLeaf` encoding that eliminates
this existential (planned for Plan 6).

**What you gain:** `componentKeyPaths: [AnyKeyPath]` — the cut-eliminated sequence of
single-hop key paths. This is the canonical normal form. All prefix-algebra operators
(`~=`, `>=~`, `<=~`, `classify`) operate on this sequence.

### 3 — DependentTypes (Zero-Cost Type-Level Paths)

The **`@Inductive` / `@Prism` macros** generate zero-stored-property structs where the
*type itself is the path*. Two instances of `CompanyDivisionRegionHub` always encode exactly the same
key path. The struct body is empty; instantiation is free.

```swift
@Inductive(keyPath: \Company.hub)
struct CompanyDivisionRegionHub {}
// Macro generates:
// struct CompanyDivisionRegionHub: LensTypes {
//     typealias Root        = Company
//     typealias Predecessor = Company  // first hop is Company itself
//     typealias Value       = Hub
//     static let step       = \Company.hub
//     static let components = [\Company.hub] as [AnyKeyPath]
//     static let value      = InductiveKeyPath<Company, Never, Hub>.leaf(\Company.hub)
// }
```

This is the **dependent-type encoding**: the type `CompanyDivisionRegionHub` is a singleton — it has
exactly one canonical meaning. The compiler can verify path relationships as type constraints:

```swift
// "Any path from Company through Hub":
func process<P: LensTypes>(path: P.Type) where P.Root == Company, P.Value == Hub { ... }
process(path: CompanyDivisionRegionHub.self)   // ✓ verified by type checker
```

No runtime lookup, no dictionary, no AnyKeyPath comparison at the call site. The metatype
*is* the proof.

---

## Composition in Practice

### Lens ∘ Lens (struct → struct → struct)

Two total projections compose to a total projection. Category stays in **Swft**.

```swift
// Tier 1 — value-level:
let companyToRegion = InductiveKeyPath.branch(
    keyPath: \Company.hub,
    child:   InductiveKeyPath.leaf(\Hub.region)
)
// InductiveKeyPath<Company, Hub, Region>
// .componentKeyPaths = [\Company.hub, \Hub.region]

// Or use the macro shorthand:
let path = #inductive(\Company.hub.region)

// Navigate:
let region = company[keyPath: companyToRegion.keyPath]

// Tier 2 — type-level (@Inductive macro chain):
@Inductive(keyPath: \Company.hub)   struct CompanyDivisionRegionHub     {}
@Inductive(keyPath: \Hub.region)    struct HubToRegion      {}
// @Inductive also generates: CompanyDivisionRegionHub → HubToRegion compositions
// (exact API depends on Plan 2 finalisation)
```

### Prism (enum case extraction)

```swift
@Prism                             // Plan 2 macro
enum OrgUnit {
    case hub(Hub)
    case spoke(Spoke)
}
// Generates (among other things):
// OrgUnit.HubNode: PrismTypes  (Root=OrgUnit, Value=Hub)
// OrgUnit.HubNode.step = \OrgUnit.Cases.hub

// Runtime extraction:
let unit: OrgUnit = .hub(myHub)
unit[case: \.hub]                  // Optional<Hub>  — nil if .spoke
(\OrgUnit.Cases.hub)(myHub)        // OrgUnit.hub(myHub)  — embed

// Tier 1 — value-level prism:
let prism = InductiveCasePath<OrgUnit, Never, Hub>.leaf(\OrgUnit.Cases.hub)
```

Category: **Kleisli(Maybe)**. The path is a partial function `OrgUnit → Hub?`.

### AffineTraversal — Lens ∘ Prism (struct → enum)

Once any component is a `CaseKeyPath`, the composed path lives in **Kleisli(Maybe)**.
The inclusion functor `i : Swft → Kleisli(Maybe)` lifts total steps automatically.

```swift
// Company.orgUnit: OrgUnit   (struct field  — total Lens step)
// OrgUnit.hub: Hub           (enum case     — partial Prism step)

// componentKeyPaths = [\Company.orgUnit, CaseKeyPath<OrgUnit, Hub>]
// Overall type: Company → Hub?   (nil if orgUnit is .spoke)

// Planned API (Plan 5):
let affine = InductiveAffineTraversal.then(\Company.orgUnit, \OrgUnit.Cases.hub)
let hub: Hub? = affine.extract(from: company)
```

**Composition table** (from [[AffineTraversal]]):

| Left | Right | Result | Category |
|---|---|---|---|
| `InductiveKeyPath` | `InductiveKeyPath` | `InductiveKeyPath` | Swft |
| `InductiveCasePath` | `InductiveCasePath` | `InductiveAffineTraversal` | Kleisli(Maybe) |
| `InductiveKeyPath` | `InductiveCasePath` | `InductiveAffineTraversal` | Kleisli(Maybe) |
| `InductiveCasePath` | `InductiveKeyPath` | `InductiveAffineTraversal` | Kleisli(Maybe) |
| any | `InductiveTraversal` | `InductiveTraversal` | fan-out (Plan 4) |

---

## The Prefix Algebra Operators

All optic types share `componentKeyPaths: [AnyKeyPath]` as their canonical normal form.
This enables a uniform prefix partial order across all tiers and optic types.

```swift
// Extensional equality — same component sequence regardless of Next type:
CompanyDivisionRegionHub ~= CompanyDivisionRegionHub2          // true ↔ same components

// Prefix ordering:
CompanyDivisionRegionHub >=~ CompanyDivisionRegionHubRegion    // true  — hub is a prefix of hub.region
companyToRegion <=~ CompanyDivisionRegionHub       // false — region is not a prefix of hub

// Strict prefix:
CompanyDivisionRegionHub >~ CompanyDivisionRegionHubRegion     // true  — strict superpath
CompanyDivisionRegionHub ~= CompanyDivisionRegionHubRegion     // false — not equal

// Classify the structural relationship:
classify(CompanyDivisionRegionHub, companyToRegion)
// → .subpath (.hub < .hub.region in the prefix order)

// Tier 2 — zero-cost metatype operators (no runtime comparison):
CompanyDivisionRegionHub.self >=~ CompanyDivisionRegionHubRegion.self   // compiler-verified
```

**Identity / cut elimination:** `\.self` hops are omitted from `componentKeyPaths`. A path
of all-identity hops has `componentKeyPaths == []` — the maximum element of the prefix order
(empty sequence is a prefix of everything).

---

## Mapping the VL Hierarchy to Swift

| Haskell (VL) | `f` constraint | Swift type | Protocol | Macro | Status |
|---|---|---|---|---|---|
| `Getter s a` | `Contravariant f, Functor f` | `InductiveKeyPath` | `LensTypes` | `@Inductive` | ✅ (0.0.x) |
| `Prism s t a b` (protocol) | `Choice p, Applicative f` | — | `PrismTypes` | — | ✅ Plan 1 (0.1.0) |
| `Prism s t a b` (value) | — | `InductiveCasePath` | `PrismTypes` | `@Prism` | 🔄 Plan 2 (0.2.0) |
| `Lens s t a b` (rw) | `Functor f` | `InductiveWritableKeyPath` | `WritableLensTypes` | `@Lens` | Plan 3 (0.3.0) |
| `Traversal s t a b` | `Applicative f` | `InductiveTraversal` | `TraversalTypes` | `@Traversal` | Plan 4 (0.4.0) |
| `AffineTraversal` | `Functor f, Pointed f` | `InductiveAffineTraversal` | `AffineTypes` | `then(_:)` | Plan 5 (0.5.0) |
| Full lattice | — | all 9 combos | all protocols | — | Plan 6 (0.6.0) |

The read-only `Getter` (implemented first as `LensTypes` / `InductiveKeyPath`) is structurally
a `Lens` with the write direction omitted. Plan 3 adds write-back, completing the standard
`Lens` contract. Plan 6 renames the package to `InductiveOptics` when the hierarchy is full.

---

## The Three Mechanisms vs Haskell Type Families

The equivalence table for readers coming from Haskell:

| Haskell mechanism | Purpose | Swift analog in InductiveKeyPath |
|---|---|---|
| `type Lens s t a b = forall f. Functor f => ...` | Type-level optic definition | `LensTypes` protocol + `InductiveKeyPath` struct |
| Type class hierarchy (`Functor ⊂ Applicative ⊂ ...`) | Subtyping of optic tiers | Protocol hierarchy (`LensTypes ⊂ AffineTypes ⊂ TraversalTypes`) |
| `(.)` composition | Optic composition | `branch(keyPath:child:)` at Tier 1; `>=~` / `then(_:)` at Tier 2 |
| `data-lens` GADT style | Per-case type parameters | Macro-generated `InductiveKeyPath` / `InductiveCasePath` |
| Type family / singleton type | Path as a type-level value | `@Inductive` zero-stored-property struct (DependentTypes) |
| `componentKeyPaths` (no Haskell analog) | Normal form for prefix algebra | `[AnyKeyPath]` sequence on all types |

The key insight: where Haskell collapses everything to one polymorphic function, Swift must
keep the tiers separate (different types, different protocols) but unifies them at the algebra
level through the shared `componentKeyPaths` normal form and the prefix partial-order operators.

---

## Related Pages

[[Optics/Van-Laarhoven]] · [[Optics/Iso]] · [[Optics/Traversal]] · [[Optics/CaseKeyPath]] ·
[[InductiveKeyPath]] · [[InductiveCasePath]] · [[AffineTraversal]] ·
[[Lens]] · [[LensLaws]] · [[Prism]] · [[PrismLaws]] ·
[[OpticsAlgebra]] · [[CategoryTheory]] · [[GADT]] · [[MacroSystem]] · [[PlanSeries]] ·
[[People/Edward-Kmett]] · [[Learning/Kmett-Lenses-Talk]] · [[People/Chris-Penner]] ·
[[Learning/Optics-By-Example]] · [[Content/Penner-Optics-By-Example-2020]] ·
[[Optics/Fold]] · [[Optics/Polymorphic-Optics]] · [[Optics/Profunctor-Optics]] ·
[[Content/Pickering-Gibbons-Wu-Profunctor-Optics]] · [[People/Jeremy-Gibbons]]

---

## Profunctor composition lattice (Pickering–Gibbons–Wu)

[[Content/Pickering-Gibbons-Wu-Profunctor-Optics]] shows why mixed optics compose once everything is
`Optic p a b s t = p a b → p s t`: composition is `(.)`, and constraints on `p` **conjoin**.

| Components | Combined constraints | Result kind |
|---|---|---|
| Adapter ∘ X | constraints of X | X |
| Lens ∘ Lens | Cartesian | Lens |
| Prism ∘ Prism | Cocartesian | Prism |
| Lens ∘ Prism | Cartesian + Cocartesian (**no** Monoidal) | 5th lattice point ≈ [[AffineTraversal]] |
| Traversal ∘ X | Cartesian + Cocartesian + Monoidal | Traversal |

Concrete records cannot express the mixed cases uniformly; the profunctor (or VL) encoding is what
makes the Penner/Monocle table below *typable* as one family. Details: [[Optics/Profunctor-Optics]].

---

## Full optic composition table (Penner / Monocle-adapted)

From [[Content/Penner-Optics-By-Example-2020]] appendix 18.1 (adapted from [Monocle](https://julien-truffaut.github.io/Monocle/optics.html) for the `lens` library). Cell = **most general type** of composing column optic with row optic. Symmetric across the diagonal. `–` = incompatible.

| ∘ | Fold | Getter | Setter | Traversal | Prism | Lens | Iso |
|---|---|---|---|---|---|---|---|
| **Fold** | Fold | Fold | – | Fold | Fold | Fold | Fold |
| **Getter** | Fold | Getter | – | Fold | Fold | Getter | Getter |
| **Setter** | – | – | Setter | Setter | Setter | Setter | Setter |
| **Traversal** | Fold | Fold | Setter | Traversal | Traversal | Traversal | Traversal |
| **Prism** | Fold | Fold | Setter | Traversal | Prism | Traversal | Prism |
| **Lens** | Fold | Getter | Setter | Traversal | Traversal | Lens | Lens |
| **Iso** | Fold | Getter | Setter | Traversal | Prism | Lens | Iso |

Example: `traversed . _Just` → Traversal ∘ Prism → **Traversal**.

**Constraint union is commutative** — composition order does not change the resulting optic *kind* (though runtime order of foci still matters). InductiveKeyPath’s structural table earlier in this page is the Swift/path-algebra counterpart for product/sum paths; this table is the full Haskell hierarchy including Fold/Setter/Iso.
