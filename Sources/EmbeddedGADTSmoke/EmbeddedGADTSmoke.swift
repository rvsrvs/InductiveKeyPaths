//
//  EmbeddedGADTSmoke.swift
//  EmbeddedGADTSmoke
//
//  Created for Plan `2026-07-28-existential-free-zero-heap-gadt-specification-erased-walk`, Phase 6.
//

// MARK: - Embedded-Swift Build & Smoke Validation (Phase 6)

//
// A dedicated target that constructs and walks a 3-hop GADT path to exercise the specification
// substrate this plan delivered as **heap-free and existential-free end-to-end** in a bare-metal
// (Embedded) *shape* (Plan D7). The intent was to compile it under
// `-enable-experimental-feature Embedded` — which forbids the class existential box (`any P`) and
// implicit heap allocation — so that a clean compile would itself be the proof. That build could not
// be stood up here: under the standard macOS SDK / toolchain an Embedded build for the "My Mac"
// destination fails with `Unable to resolve module dependency: 'Swift'`, because Embedded mode needs
// a bare-metal target triple and a freestanding stdlib the host SDK does not ship. Per Phase 6 Step 3
// this degrades to a plain host `.executableTarget` (see `Package.swift`); the proof it retains is
// runtime — the target builds clean and its `@main` `precondition` assertions all pass when run,
// over a substrate written to use no `any`, no `Array`, and no implicit heap allocation. The compiler
// simply does not *enforce* those restrictions in this degraded mode.
//
// ## Degraded, compile-only smoke — and the recorded gap
//
// Phase 6 Step 3 sanctions degrading to a compile-only Embedded smoke and recording the gap "if the
// bare-metal target cannot be stood up" (also Risk table Row 2, Open Questions "Embedded-Swift target
// feasibility"). It cannot be stood up over the *shipping* library modules for two structural
// reasons, both inherent to those modules rather than to this plan's substrate:
//
//   1. The three shipping key-path / case-path families store `KeyPath<Root, Value>` /
//      `CasePath<Root, Value>` as their leaf/branch payload. Swift key paths are a runtime-metadata /
//      reflection feature that Embedded Swift does not support, so an Embedded target cannot import
//      `InductiveKeyPath`/`KeyPathAlgebra`/`InductiveCasePath` as-is.
//   2. The `#inductive` / `#inductiveWritable` term-formers are declared to return
//      `any InductiveKeyPathElement<Root, Value>` — a class-existential box Embedded Swift forbids.
//      Constructing a path in Embedded must therefore name the concrete `Leaf`/`Branch` structs
//      directly (which is exactly what `#inductive` inlines to on the shipping platforms).
//
// So this smoke reproduces the substrate **shape** — the part this plan actually made
// existential-free and zero-heap — as a self-contained minimal linear GADT with *no* `KeyPath`, *no*
// `any`, and *no* `Array`:
//
//   • component names are `StaticString` (zero-heap compile-time literals; Plan D3), compared over
//     their UTF8 buffers with no heap allocation — mirroring `Sources/TypeFamilies/StaticStringName`;
//   • a path is a stack-allocated tower of concrete `Branch<Tail>` structs terminating in a `Leaf`,
//     whose static type spells the whole spine (mirroring `InductiveKeyPath.Branch`/`.Leaf`);
//   • the walk is the peel primitive `_firstComponent` / `_dropFirstThen` handing the *concrete*
//     remainder to a generic continuation (no erasure), and the structural `_checkPrefix` /
//     `isSuperpath` / `~=` recursing through it with no `[String]` materialisation — mirroring
//     `Sources/**/+PeelAlgebra.swift` and `GADTGeneration+Peel`.
//
// The gap this records: the *composed-`KeyPath` value* and the *`[String]` `componentKeyPaths` normal
// form* (both already gated `#if !EMBEDDED_SWIFT` in the shipping sources) are not exercised in
// Embedded — the plan always intended the embedded path to ride the structural `StaticString` peel
// algebra instead, and that is precisely what this smoke exercises.

// MARK: - Zero-heap StaticString name comparison

///
/// Mirrors `Sources/TypeFamilies/StaticStringName.swift`: `StaticString` carries no stdlib content
/// `Equatable`, so name comparison is supplied as a heap-free UTF8-buffer equality. Under Embedded
/// Swift there is no `String` and no `Array` to fall back to, so this buffer compare is the *only*
/// name comparison available — exactly the embedded path the plan designed for.
enum Name {
    /// Content equality over the two `StaticString` UTF8 code-unit buffers, heap-free.
    static func equal(_ lhs: StaticString, _ rhs: StaticString) -> Bool {
        withBytes(lhs) { l in
            withBytes(rhs) { r in
                l.count == r.count && l.elementsEqual(r)
            }
        }
    }

    /// Scoped access to a name's UTF8 code units, normalising the single-scalar representation to a
    /// transient one-byte-per-unit buffer. Heap-free; mirrors `StaticString.withNameUTF8`.
    static func withBytes<R>(_ name: StaticString, _ body: (UnsafeBufferPointer<UInt8>) -> R) -> R {
        if name.hasPointerRepresentation {
            return name.withUTF8Buffer(body)
        }
        var scalar = name.unicodeScalar.value
        return withUnsafeBytes(of: &scalar) { raw in
            body(raw.bindMemory(to: UInt8.self))
        }
    }
}

// MARK: - The minimal linear GADT substrate (peel primitive + structural algebra)

/// The family bound every case struct conforms to — the Embedded-viable analogue of a generated
/// `InductiveKeyPath.Induction`. `DropFirst` is the concrete type each case exposes after peeling one
/// hop, constrained to the family so the walk stays existential-free; `_dropFirstThen` hands that
/// concrete remainder to a generic continuation (no `any`, no heap).
protocol Induction {
    associatedtype DropFirst: Induction
    var _firstComponent: StaticString { get }
    var _isLeaf: Bool { get }
    func _dropFirstThen<R>(_ body: (DropFirst) -> R) -> R
    func _checkPrefix(against other: some Induction, depth: Int) -> Bool
}

extension Induction {
    /// Structural superpath test: `self`'s components form an initial prefix of `other`'s, decided by
    /// peeling through `_checkPrefix` with no `[String]` materialisation. Mirrors the shipping
    /// `isSuperpath(of:)` in the `+PeelAlgebra` files.
    func isSuperpath(of other: some Induction) -> Bool {
        _checkPrefix(against: other, depth: 0)
    }
}

/// Extensional match: two paths with the same component sequence. The Embedded analogue of `~=`,
/// riding the structural peel (mutual prefix) rather than the `#if !EMBEDDED_SWIFT` `[String]` form.
func ~=(lhs: some Induction, rhs: some Induction) -> Bool {
    lhs.isSuperpath(of: rhs) && rhs.isSuperpath(of: lhs)
}

/// A single-hop terminal. `DropFirst == Self`; re-hands `self`. Mirrors `InductiveKeyPath.Leaf`.
struct Leaf: Induction {
    let name: StaticString
    typealias DropFirst = Leaf
    var _firstComponent: StaticString {
        name
    }

    var _isLeaf: Bool {
        true
    }

    func _dropFirstThen<R>(_ body: (Leaf) -> R) -> R {
        body(self)
    }

    func _checkPrefix(against other: some Induction, depth _: Int) -> Bool {
        if other._isLeaf {
            return Name.equal(other._firstComponent, name)
        }
        // A leaf is a prefix of a branch only when their heads agree (length-≤1 prefix).
        return Name.equal(other._firstComponent, name)
    }
}

/// A multi-hop node carrying its head name and a concrete recursive tail. Its static type spells the
/// whole remaining spine — `Branch<Branch<Leaf>>` for a 3-hop path. Mirrors `InductiveKeyPath.Branch`.
struct Branch<Tail: Induction>: Induction {
    let name: StaticString
    let tail: Tail
    typealias DropFirst = Tail
    var _firstComponent: StaticString {
        name
    }

    var _isLeaf: Bool {
        false
    }

    func _dropFirstThen<R>(_ body: (Tail) -> R) -> R {
        body(tail)
    }

    func _checkPrefix(against other: some Induction, depth: Int) -> Bool {
        // A branch can only be a prefix of another branch (a leaf is strictly shorter).
        guard !other._isLeaf else { return false }
        guard Name.equal(other._firstComponent, name) else { return false }
        return other._dropFirstThen { otherTail in
            tail._checkPrefix(against: otherTail, depth: depth + 1)
        }
    }
}

// MARK: - Driver

/// Constructs a 3-hop path `division → region → hub` as a stack-allocated `Branch<Branch<Leaf>>`
/// tower and exercises the peel walk and structural algebra, all heap-free and existential-free.
@main
enum EmbeddedGADTSmoke {
    static func main() {
        // A 3-hop path. Its static type is the whole spine — no erasure anywhere:
        //   Branch<Branch<Leaf>>
        let path = Branch(
            name: "division",
            tail: Branch(
                name: "region",
                tail: Leaf(name: "hub")
            )
        )

        // 1. Peel the head off, existential-free: `_firstComponent` reads the stored `StaticString`.
        precondition(Name.equal(path._firstComponent, "division"), "head component")

        // 2. Peel one hop and read the concrete tail's head — `_dropFirstThen` hands the concrete
        //    `Branch<Leaf>` remainder to the continuation with no `any` box.
        let secondHead = path._dropFirstThen { $0._firstComponent }
        precondition(Name.equal(secondHead, "region"), "second component")

        // 3. Structural algebra over the peel: a proper 2-hop prefix `division → region` is a
        //    superpath of the 3-hop path; a disjoint path is not.
        let prefix = Branch(name: "division", tail: Leaf(name: "region"))
        precondition(prefix.isSuperpath(of: path), "prefix is superpath")

        let disjoint = Branch(name: "division", tail: Leaf(name: "office"))
        precondition(!disjoint.isSuperpath(of: path), "disjoint is not a superpath")

        // 4. Extensional match `~=`: a path matches itself and not the disjoint one.
        precondition(path ~= path, "reflexive match")
        precondition(!(path ~= disjoint), "non-match")
    }
}
