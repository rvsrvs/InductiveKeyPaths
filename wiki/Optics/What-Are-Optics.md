---
type: knowledge
domain: tech
created: 2026-07-15
updated: 2026-07-17
confidence: high
source: ingest
---

# What Are Optics? (A Swift Introduction)

A practical introduction for Swift programmers. No Haskell, no category theory — just
`struct`, `enum`, `KeyPath`, and the problems that led to this library.

---

## The Problem: Nested Data

Swift structs compose well:

```swift
struct Company {
    var name: String
    var hub: Hub
}

struct Hub {
    var region: Region
    var capacity: Int
}

struct Region {
    var name: String
    var timezone: TimeZone
}
```

Updating a deeply nested value works, but you have to write out the full chain every time:

```swift
// Read
let tz = company.hub.region.timezone

// Write (requires copying the whole chain back)
company.hub.region.name = "Pacific Northwest"
```

For one-off access that is fine. The friction starts when you want to write **generic code over
paths**:

```swift
// "Apply this update to any Region inside any Company" — how?
func update<???>(root: inout Company, path: ???, value: String) { ... }
```

Or when you want to store a path and apply it later, compare two paths to see if one is a
prefix of the other, or iterate over a specific property across a collection of models.
Swift's built-in tools handle some of this — but not all of it.

---

## What Swift Already Gives You: `KeyPath`

Swift has `KeyPath<Root, Value>` — a first-class, type-safe reference to a path through a type:

```swift
let pathToName: KeyPath<Company, String> = \.hub.region.name
let name = company[keyPath: pathToName]           // read
```

`KeyPath` can be stored, passed as a function argument, and composed:

```swift
let toHub:    KeyPath<Company, Hub>    = \.hub
let toRegion: KeyPath<Hub, Region>     = \.region
let composed = toHub.appending(path: toRegion)
// KeyPath<Company, Region>
```

SwiftUI, Combine, and many Swift frameworks use `KeyPath` for bindings and observations.
It is genuinely powerful.

**But it has one fundamental limitation: it erases intermediate types.**

Once you compose `\.hub` with `\.region.name`, the result is `KeyPath<Company, String>` — the
fact that the path passed through `Hub` is lost. You cannot write:

```swift
// ✗ No way to express this at the type level:
func fn<P: ???>(path: P) where P goes through Hub { }
```

without resorting to runtime type inspection (`AnyKeyPath`) and losing all type safety.

---

## The Enum Problem

`KeyPath` covers struct fields. But Swift enums — where a value is *one of several cases* —
are a different shape of data:

```swift
enum OrgUnit {
    case hub(Hub)
    case spoke(Spoke)
    case satellite(Satellite)
}
```

Extracting the associated value of `hub` requires a switch statement or a computed property.
There is no `KeyPath`-like abstraction for "try to extract this case's value, return nil if it's
a different case; or construct an `OrgUnit` from a `Hub`."

That two-directional relationship — **extract** (possibly failing) and **embed** (always succeeding)
— is what the term **Prism** refers to.

---

## How the Swift Ecosystem Has Evolved

The gap between what `KeyPath` offers and what a full optics hierarchy needs has been
recognised and worked on by several teams.

### Bow (2017–2020, now archived)

[Bow](https://github.com/bow-swift/bow) — by Jorge Castillo — was the most complete optics
library for Swift. It brought the full Haskell hierarchy: `Lens`, `Prism`, `Iso`, `Traversal`,
`Fold`, `Getter`, `Setter`, and the polymorphic P-variants (`PLens<S,T,A,B>`, etc.). It proved
that the full optics hierarchy was expressible in Swift.

The cost was complexity: Bow required learning the categorical vocabulary, used a higher-kinded
types (HKT) emulation layer to work around Swift's generics limitations, and its optics were
separate from Swift's native `KeyPath` type. Bow is no longer maintained (last release 2020).
See [[Reference/bow-optics]].

### Point-Free's `swift-case-paths` (2020–present, active)

[Point-Free](https://www.pointfree.co) took a different approach: rather than a standalone
optics library, they extended Swift's existing `KeyPath` hierarchy to enum cases via
`CasePath<Root, Value>` — and later, with Swift 5.9 macros (SE-0389), the compiler-native
`CaseKeyPath<Root, Value>`.

With `@CasePathable`, an enum gets a synthesised `Cases` namespace and the same dot-chaining
syntax as struct key paths:

```swift
@CasePathable
enum OrgUnit {
    case hub(Hub)
    case spoke(Spoke)
}

let unit: OrgUnit = .hub(myHub)
unit[case: \.hub]            // Optional<Hub>  — nil if wrong case
(\OrgUnit.Cases.hub)(myHub)  // OrgUnit.hub(myHub)  — embed
```

`CaseKeyPath` is IS-A `AnyKeyPath` — it slots directly into the existing key path hierarchy.
This is the prism concept, implemented with the grain of Swift's compiler rather than against it.
See [[Reference/swift-case-paths]].

### What Neither Library Addresses

Both Bow and `swift-case-paths` leave a gap:

- **Intermediate-type preservation.** Once you compose two paths, the intermediate type is gone.
  You cannot ask "did this path pass through `Hub`?" at the type level.
- **Path comparison.** Is path A a prefix of path B? Are two paths structurally equal regardless
  of how they were composed?
- **Type-level path identity.** Can the *type itself* be the proof that you are on a specific path?
  (So the compiler, not a runtime check, verifies path correctness.)

These are the problems InductiveKeyPath addresses.

---

## What InductiveKeyPath Adds

InductiveKeyPath uses Swift's macros, protocols, and zero-stored-property structs to add three
things on top of what `KeyPath` and `CaseKeyPath` already provide:

### 1 — Intermediate type preservation

`InductiveKeyPath<Root, Next, Value>` keeps `Next` — the first intermediate type — in the
type signature. A path from `Company` through `Hub` to `String` carries `Hub` in its type
forever, not just until the next `appending(path:)` call.

```swift
// The type tells you it went through Hub:
let path: InductiveKeyPath<Company, Hub, String> = ...
```

### 2 — Path comparison algebra

All path types share a common normal form — `componentKeyPaths: [AnyKeyPath]` — that enables:

```swift
CompanyDivisionRegionHub >=~ CompanyDivisionRegionHubRegion   // is hub a prefix of hub.region? → true
classify(p, q)                         // .superpath / .subpath / .equal / .unrelated
p ~= q                                 // same path? (even if Next types differ)
```

### 3 — Type-level path identity

The `@Inductive` macro generates zero-stored-property structs where **the type IS the path**:

```swift
@Inductive(keyPath: \Company.hub)
struct CompanyDivisionRegionHub {}

// Now the compiler verifies:
func fn<P: LensTypes>(path: P.Type) where P.Root == Company, P.Value == Hub { }
fn(path: CompanyDivisionRegionHub.self)   // ✓ compiler-verified, zero runtime cost
```

---

## The Three Optic Types You Will Encounter

| Name | Swift meaning | Key property |
|---|---|---|
| **Lens** | A path through struct fields | Always succeeds; equivalent to a chain of `KeyPath` steps |
| **Prism** | An enum case extraction + embed | May return `nil` (wrong case); uses `CaseKeyPath` |
| **Affine Traversal** | A mixed struct+enum path | Succeeds unless an enum step hits the wrong case |

A fourth — **Traversal** — focuses on *multiple* values at once (e.g. every element in a
collection). That is planned for a later version of this library.

The word **"optic"** is the umbrella term for all of these. An optic is anything that
describes a structured way to read from, and optionally write to, a part of a larger value —
with laws that ensure the read and write are consistent with each other.

---

## The Read-Only / Read-Write Distinction

One subtlety: the Lens in InductiveKeyPath is currently **read-only** (a `Getter` in the
formal taxonomy — like a `KeyPath` but not a `WritableKeyPath`). Read-write lenses, using
`WritableKeyPath`, are planned for the next version. When this documentation says "Lens" it
means the full Lens once that is complete; for the current version, the read direction is
what is implemented.

---

## Where to Go From Here

Read these in order:

1. **[[Optics/Composition]]** — how InductiveKeyPath implements the full hierarchy: the three
   mechanisms, the composition rules, the prefix algebra operators, and the six-plan roadmap
2. **[[Lens]]** — the `LensTypes` protocol and `InductiveKeyPath` value type
3. **[[Prism]]** — the `PrismTypes` protocol and `InductiveCasePath` value type
4. **[[AffineTraversal]]** — what happens when you compose across a struct/enum boundary

For the theoretical underpinning (once you are comfortable with the Swift side):

- **[[Optics/Van-Laarhoven]]** — the Haskell encoding that inspired this library's design
- **[[CategoryTheory]]** — the three ambient categories (Swft, Kleisli(Maybe), fan-out)
- **[[Learning/Kmett-Lenses-Talk]]** — Edward Kmett's 2012 canonical talk on the full hierarchy
- **[[Learning/Optics-By-Example]]** — Chris Penner's practical *Optics By Example* learning path
- **[[Optics/Fold]]** / **[[Optics/Polymorphic-Optics]]** — multi-focus reads; type-changing updates

---

## Penner’s one-liner ([[Content/Penner-Optics-By-Example-2020]])

Chris Penner’s nutshell definition (Haskell `lens`, transferable):

> Optics are a family of **inter-composable combinators** for building **bidirectional data transformations**.

He separates **actions** (view/set/over/fold/traverse) from **paths** (the optic chain). Strengths: composition as vocabulary growth, separation of “which data” from “what operation”, concision, stable interfaces over refactors. Weaknesses: type errors, complex encodings, huge combinator surface.

For a full chapter map and exercises orientation, see [[Learning/Optics-By-Example]]. For Folds (0+ read-only foci), see [[Optics/Fold]]. For type-changing updates, see [[Optics/Polymorphic-Optics]].

---

## Modular data accessors (profunctor paper framing)

[[Content/Pickering-Gibbons-Wu-Profunctor-Optics]] frames the same problem categorically: accessors for
compound data should themselves be **modular first-class values**, not only ad-hoc navigation code.
Concrete getter/setter (and match/build) pairs work for simple types but fail to compose across optic
kinds; the **profunctor encoding** restores uniform composition. Theory landing page:
[[Optics/Profunctor-Optics]] (companion to [[Optics/Van-Laarhoven]]).
