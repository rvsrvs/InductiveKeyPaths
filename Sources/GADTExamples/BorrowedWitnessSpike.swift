import InductiveKeyPath
import TypeFamilies

// MARK: - Plan 2.14 Phase 1 — Feasibility Spike (compile-only, removed/promoted in Phase 2)

//
// GOAL (blocking go/no-go gate): prove — before deleting any hand-written code — that a
// `@GADT(witness: .borrowed)` spec enum *could* deliver `withBorrowedWitness` satisfying the five
// existing call sites in `BorrowedWitnessExamples`, for both the linear (`Branch`) and
// multi-recursive (`Tree`) shapes, via:
//
//   1. a hand-written generic **witness-provider base protocol** carrying the `withBorrowedWitness`
//      entry point as a default (per D1), and
//   2. per-family concrete borrowed-witness peers (`*VTable` / `Borrowed*`) that `@GADT` will emit
//      legally as peers by *reusing the existing `BorrowedWitnessGeneration` `make*` output*.
//
// This file stands the peers in **by hand**, spelled exactly as `makeVTableDecl()` /
// `makeBorrowedDecl()` in `Sources/OpticsMacros/BorrowedWitnessGeneration.swift` emit them for a
// protocol with three `get` properties. The macro-side wiring (feeding the generated `Induction`
// decl to `GenerationContext` inside `GADTMacro`) is Phase 2/3 production work; what the go/no-go
// verdict actually turns on — whether a `~Escapable` witness returned through the base default
// carries a valid lifetime dependency, for both shapes, and whether the five call-site patterns
// compile and produce equivalent output — is proven here without disturbing shipping code.
//
// The verdict is recorded in the Phase 1 "Result" note in `plans/Plan2.14.md`.

// MARK: - Step 1 — Provisional witness-provider base protocol (D1 / OQ1)

/// Provisional `BorrowedWitnessProviding` base (spelling to be finalised in Phase 2 Step 2 / OQ1).
///
/// The `withBorrowedWitness` entry point the five call sites invoke is delivered here as a
/// **default**. The associated `BorrowedWitness` is `~Escapable`; this spike pins the primitive
/// spelling that carries a valid lifetime dependency when the witness is built inside the default
/// and handed to a `(borrowing BorrowedWitness) -> R` body.
///
/// VERDICT (see the Phase 1 Result note in `plans/Plan2.14.md`): a **no-parameter** computed
/// `_borrowedWitness` primitive (the initial D1 spelling) does **not** compile — building the
/// `~Escapable` witness needs `withUnsafePointer(to: self)`, whose result is required to be
/// `Escapable`, so the witness cannot be returned out of that scope. The working split is: the
/// **default** owns the `withUnsafePointer` scoping (its result is the escapable `R`), and the
/// provider supplies a `_makeBorrowedWitness(_:)` primitive that binds an already-pinned
/// `UnsafeRawPointer` to the witness with a `@_lifetime(borrow ptr)` dependency. Because that
/// primitive **takes a parameter**, it is a `func`, and coding-standards §2.3 (which forces
/// *no-parameter* accessors to be computed properties) does not apply — no §2.3 exception is
/// needed. `BorrowedWitness: ~Escapable` keeps the witness from escaping the closure.
///
/// A second finding pins OQ1 further: the base must **not** be `~Copyable`. The read-only entry
/// point pins `self` with `withUnsafePointer(to: self)` exactly as the shipping `@BorrowedWitness`
/// extension does; on a `~Copyable` borrowed `self` that pin cannot copy and the compiler rejects
/// it ("'self' is borrowed and cannot be consumed"). The dogfooded families are `Copyable`
/// (`@unchecked Sendable, Hashable, Equatable`), so a plain (copyable) base is both sufficient and
/// necessary for the five read-only call sites. The mutable path (OQ2) is not needed by them.
public protocol SpikeBorrowedWitnessProviding {
    associatedtype BorrowedWitness: ~Copyable & ~Escapable
    @_lifetime(borrow ptr)
    func _makeBorrowedWitness(_ ptr: UnsafeRawPointer) -> BorrowedWitness
}

public extension SpikeBorrowedWitnessProviding {
    func withBorrowedWitness<R>(
        _ body: (borrowing BorrowedWitness) -> R
    ) -> R {
        withUnsafePointer(to: self) { ptr in
            body(_makeBorrowedWitness(UnsafeRawPointer(ptr)))
        }
    }
}

// MARK: - Step 2/3 — Family bound (stand-in for the generated `Induction`)

/// Domain marker the spike family bound refines — the spike analogue of the `KeyPathAccessing`
/// marker Phase 3 defines. Empty, mirroring the `TreeReducible` pattern.
public protocol SpikeKeyPathAccessing {}

/// Stand-in for the `@GADT`-generated `Induction` protocol, refining both the base witness-provider
/// and `InductiveElement` (as the real generated `Induction` will). Every generated case struct
/// supplies `BorrowedWitness == SpikeBorrowedElement<Root, Value>` and `_makeBorrowedWitness(_:)`.
///
/// This mirrors what `@GADT(namespace:witness:.borrowed)` will produce: the base is refined, and the
/// concrete `_makeBorrowedWitness(_:)` primitive is supplied per case struct.
public protocol SpikeInduction<Root, Value>: SpikeKeyPathAccessing, InductiveElement,
    SpikeBorrowedWitnessProviding where BorrowedWitness == SpikeBorrowedElement<Root, Value>
{
    associatedtype Root
    associatedtype Value

    var keyPath: KeyPath<Root, Value> { get }
    var componentKeyPaths: [String] { get }
    var match: InductiveKeyPath.Match { get }
}

// MARK: - Step 2 — Concrete borrowed-witness peers (hand-spelled `make*` output)

//
// The two decls below are exactly what `BorrowedWitnessGeneration.makeVTableDecl()` /
// `makeBorrowedDecl()` emit for a family with three `get` properties (`keyPath`,
// `componentKeyPaths`, `match`). `@GADT(witness:.borrowed)` will emit them as peers by reusing that
// generator; here they are transcribed verbatim so the spike proves the *shape* type-checks with
// the lifted generic tails, without invoking `OpticsMacros` internals from this runtime target.
//

/// Vtable of getter slots — the `makeVTableDecl()` shape for the three-property family.
public struct SpikeElementVTable<Root, Value> {
    public let keyPath: (UnsafeRawPointer) -> KeyPath<Root, Value>
    public let componentKeyPaths: (UnsafeRawPointer) -> [String]
    public let match: (UnsafeRawPointer) -> InductiveKeyPath.Match
}

/// `~Copyable, ~Escapable` borrowed witness — the `makeBorrowedDecl()` shape. Lifetime-scoped by the
/// compiler; structurally prevented from outliving its creation scope.
public struct SpikeBorrowedElement<Root, Value>: ~Copyable, ~Escapable {
    private let _ptr: UnsafeRawPointer
    private let _vtable: SpikeElementVTable<Root, Value>

    @_lifetime(borrow _ptr)
    public init(_ptr: UnsafeRawPointer, _vtable: SpikeElementVTable<Root, Value>) {
        self._ptr = _ptr
        self._vtable = _vtable
    }

    public var keyPath: KeyPath<Root, Value> {
        _vtable.keyPath(_ptr)
    }

    public var componentKeyPaths: [String] {
        _vtable.componentKeyPaths(_ptr)
    }

    public var match: InductiveKeyPath.Match {
        _vtable.match(_ptr)
    }
}

// MARK: - `_makeBorrowedWitness(_:)` primitive assembly (per case struct)

/// Supplied on each generated case struct. Mirrors the `makeWithBorrowedWitnessExtension()` vtable
/// assembly, but binds the *already-pinned* pointer the base default hands it (rather than pinning
/// `self` here — see the verdict note above) to a `SpikeBorrowedElement` with a `@_lifetime(borrow
/// ptr)` dependency. Factored into a free helper so every spike case struct shares one spelling.
@_lifetime(borrow ptr)
private func spikeBorrowedWitness<E: SpikeInduction>(
    for _: E.Type,
    at ptr: UnsafeRawPointer
) -> SpikeBorrowedElement<E.Root, E.Value> {
    let vtable = SpikeElementVTable<E.Root, E.Value>(
        keyPath: { UnsafePointer<E>(OpaquePointer($0)).pointee.keyPath },
        componentKeyPaths: { UnsafePointer<E>(OpaquePointer($0)).pointee.componentKeyPaths },
        match: { UnsafePointer<E>(OpaquePointer($0)).pointee.match }
    )
    return SpikeBorrowedElement(_ptr: ptr, _vtable: vtable)
}

// MARK: - Step 3 — Linear (`Leaf`/`Branch`) and multi-recursive (`Tree`) case structs

//
// These stand in for the `@GADT(witness:.borrowed)`-generated per-case structs. The linear shape
// mirrors the key-path family (`Leaf` fixes `Root`/`Value`; `Branch` lifts an intermediate `Next`
// before an `Inductive<Next, Value>` tail constrained to the family bound). `SpikeTreeNode` proves
// the multi-recursive shape (two independent constrained tails) also delivers the witness.
//

/// Linear leaf — fixes the `Root`/`Value` endpoints.
public struct SpikeLeaf<Root, Value>: SpikeInduction {
    public let step: KeyPath<Root, Value>
    public let name: String

    public init(step: KeyPath<Root, Value>, name: String) {
        self.step = step
        self.name = name
    }

    public var keyPath: KeyPath<Root, Value> {
        step
    }

    public var componentKeyPaths: [String] {
        name == "self" ? [] : [name]
    }

    public var match: InductiveKeyPath.Match {
        .leaf
    }

    @_lifetime(borrow ptr)
    public func _makeBorrowedWitness(_ ptr: UnsafeRawPointer) -> SpikeBorrowedElement<Root, Value> {
        spikeBorrowedWitness(for: Self.self, at: ptr)
    }
}

/// Linear branch — lifts the intermediate index `Next` to a constrained generic tail.
public struct SpikeBranch<Root, Next, Tail: SpikeInduction>: SpikeInduction where Tail.Root == Next {
    public typealias Value = Tail.Value
    public let step: KeyPath<Root, Next>
    public let name: String
    public let tail: Tail

    public init(step: KeyPath<Root, Next>, name: String, tail: Tail) {
        self.step = step
        self.name = name
        self.tail = tail
    }

    public var keyPath: KeyPath<Root, Tail.Value> {
        step.appending(path: tail.keyPath)
    }

    public var componentKeyPaths: [String] {
        (name == "self" ? [] : [name]) + tail.componentKeyPaths
    }

    public var match: InductiveKeyPath.Match {
        .branch
    }

    @_lifetime(borrow ptr)
    public func _makeBorrowedWitness(_ ptr: UnsafeRawPointer) -> SpikeBorrowedElement<Root, Value> {
        spikeBorrowedWitness(for: Self.self, at: ptr)
    }
}

/// Multi-recursive node — two independent constrained tails, proving the `Tree` shape delivers the
/// borrowed witness identically. `Root`/`Value` are fixed by both subtrees.
public struct SpikeTreeNode<Root, Value, Left: SpikeInduction, Right: SpikeInduction>: SpikeInduction
    where Left.Root == Root, Left.Value == Value, Right.Root == Root, Right.Value == Value
{
    public let left: Left
    public let right: Right

    public init(left: Left, right: Right) {
        self.left = left
        self.right = right
    }

    public var keyPath: KeyPath<Root, Value> {
        left.keyPath
    }

    public var componentKeyPaths: [String] {
        left.componentKeyPaths + right.componentKeyPaths
    }

    public var match: InductiveKeyPath.Match {
        .branch
    }

    @_lifetime(borrow ptr)
    public func _makeBorrowedWitness(_ ptr: UnsafeRawPointer) -> SpikeBorrowedElement<Root, Value> {
        spikeBorrowedWitness(for: Self.self, at: ptr)
    }
}

// MARK: - Step 4 — The five call-site patterns, pointed at the generated family

//
// Copies of the five `BorrowedWitnessExamples` call patterns (lines 99/106/116 there, plus the two
// `componentKeyPaths`/`match`/`keyPath` reads inside each), pointed at the spike family. If these
// compile and produce equivalent output, the split delivers the entire existing surface.
//

/// Root fixture for the spike call sites.
private struct SpikeRoot {
    let name: String
    let inner: SpikeInner
}

private struct SpikeInner {
    let count: Int
}

/// Exercises the read-only witness for the linear leaf, linear branch, and multi-recursive node —
/// and the generic `some SpikeInduction` dispatch — mirroring the five production call patterns.
public func runBorrowedWitnessSpike() {
    let root = SpikeRoot(name: "spike", inner: SpikeInner(count: 42))

    let leaf = SpikeLeaf(step: \SpikeRoot.name, name: "name")
    let branch = SpikeBranch(
        step: \SpikeRoot.inner, name: "inner",
        tail: SpikeLeaf(step: \SpikeInner.count, name: "count")
    )
    let node = SpikeTreeNode(
        left: SpikeBranch(
            step: \SpikeRoot.inner, name: "inner",
            tail: SpikeLeaf(step: \SpikeInner.count, name: "count")
        ),
        right: SpikeBranch(
            step: \SpikeRoot.inner, name: "inner2",
            tail: SpikeLeaf(step: \SpikeInner.count, name: "count")
        )
    )

    // Pattern A — direct property reads through the borrowed witness (production lines 99/106).
    leaf.withBorrowedWitness { bw in
        print("  spike leaf   componentKeyPaths: \(bw.componentKeyPaths)")
        print("  spike leaf   match            : \(bw.match)")
        print("  spike leaf   root[keyPath:]   : \(root[keyPath: bw.keyPath])")
    }
    branch.withBorrowedWitness { bw in
        print("  spike branch componentKeyPaths: \(bw.componentKeyPaths)")
        print("  spike branch match            : \(bw.match)")
        print("  spike branch root[keyPath:]   : \(root[keyPath: bw.keyPath])")
    }
    node.withBorrowedWitness { bw in
        print("  spike node   componentKeyPaths: \(bw.componentKeyPaths)")
        print("  spike node   match            : \(bw.match)")
    }

    /// Pattern B — generic `some SpikeInduction` dispatch (production line 116) — no existential box.
    func summarize(_ path: some SpikeInduction) -> String {
        path.withBorrowedWitness { bw in
            let shape = switch bw.match {
                case .leaf: "leaf  "
                case .branch: "branch"
            }
            return "[\(shape)] \(bw.componentKeyPaths.joined(separator: " → "))"
        }
    }
    print("  spike summarize leaf  : \(summarize(leaf))")
    print("  spike summarize branch: \(summarize(branch))")
    print("  spike summarize node  : \(summarize(node))")
}
