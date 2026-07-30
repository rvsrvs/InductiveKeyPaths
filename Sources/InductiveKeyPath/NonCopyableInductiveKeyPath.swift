import TypeFamilies

// MARK: - NonCopyableKeyPathAccessing

/// The observable operations of the **non-copyable** inductive key-path family — the `~Copyable`
/// sibling of ``KeyPathOperations`` (Plan 3.7 Phase 1).
///
/// This is the `operations:` protocol the generated ``NonCopyableInductiveKeyPath/Induction`` refines.
/// It is `~Copyable & ~Escapable` (Plan 3.1 D2): a `.borrowed`-generated `Induction` is `~Copyable`
/// and may only refine a marker that is itself `~Copyable`. The shipping ``KeyPathOperations`` cannot
/// be reused here because it refines `Sendable, Hashable, Equatable`, all of which pin their
/// conformers to `Copyable` (Plan 3.7 D5); this fresh marker is the single concrete cost of the
/// witness-mode route.
///
/// It declares `keyPath` and `componentKeyPaths` as `borrowing` getters so a `~Copyable` `Branch`
/// can read them off its `tail` without copying the chain; the `match` discriminator and the borrowed
/// read witness come from the `.borrowed` generation itself.
public protocol NonCopyableKeyPathAccessing<Root, Value>: ~Copyable & ~Escapable {
    associatedtype Root
    associatedtype Value

    /// The fully composed key path from `Root` to `Value`.
    var keyPath: KeyPath<Root, Value> { borrowing get }
    #if !EMBEDDED_SWIFT
        /// Property names in root-to-value order; identity hops (`\.self`) are cut-eliminated.
        var componentKeyPaths: [String] {
            borrowing get
        }
    #endif
}

// MARK: - NonCopyableInductiveKeyPath namespace

/// Caseless namespace enum for the **non-copyable** read-only key-path sibling family (Plan 3.7 D1).
///
/// The additive `~Copyable` counterpart to ``InductiveKeyPath``: the shipping `Copyable` family is
/// untouched (it keeps its value-algebra — `~=`, `Hashable`, `Set`/`Dictionary` storage), while a
/// caller who wants a long inductive chain that is never copied wholesale reaches this sibling by
/// naming ``NonCopyableInductiveKeyPath/Leaf``/``NonCopyableInductiveKeyPath/Branch`` directly (the
/// `#inductive` macros cannot produce it — their `any …Element` existential return type requires
/// `Copyable`, Plan 3.7 D5).
///
/// `@GADT(witness: .borrowed)` over the same `Signature` field shape as the shipping family emits the
/// `~Copyable` `Leaf`/`Branch`/`Induction`/`Visitor`/`Match` scaffolding plus the
/// `~Copyable & ~Escapable` borrowed read witness; the domain `keyPath`/`componentKeyPaths`/`get`
/// operations are supplied by the extensions below, exactly as the shipping family completes its own.
public enum NonCopyableInductiveKeyPath {
    /// The ADT spec — a bare case list mirroring ``InductiveKeyPath/Signature``. `leaf` is a single
    /// property access from `Root` to `Value`; `branch` is a first access from `Root` to an
    /// intermediate `Next`, followed by the recursive tail (``TypeFamilies/Inductive``, which `@GADT`
    /// lifts to a constrained generic tail with `Value == Tail.Value`).
    @GADT(namespace: NonCopyableInductiveKeyPath.self, operations: NonCopyableKeyPathAccessing.self, witness: .borrowed)
    public enum Signature<Root, Next, Value> {
        case leaf(step: KeyPath<Root, Value>, name: StaticString)
        case branch(step: KeyPath<Root, Next>, name: StaticString, tail: Inductive<Next, Value>)
    }
}

// MARK: - Leaf domain operations

//
// `@GADT(witness: .borrowed)` generates the `~Copyable` `Leaf`/`Branch` structs (fields, memberwise
// init, `match`/`fold`/`accept`, and the borrowed-witness primitive) and declares their conformance
// to `Induction` — which refines `NonCopyableKeyPathAccessing`. The domain operations that complete
// that conformance are supplied here, in the same module, exactly as the shipping family does in
// `InductiveKeyPath+Conformances.swift`. No `Hashable`/`Equatable`/`Sendable` witnesses are added:
// a `~Copyable` type cannot satisfy them (Plan 3.7 Non-Goal).
//

public extension NonCopyableInductiveKeyPath.Leaf {
    /// The single-hop key path this leaf wraps.
    var keyPath: KeyPath<Root, Value> {
        step
    }

    #if !EMBEDDED_SWIFT
        /// The leaf's own component name, cut-eliminating an identity (`\.self`) hop.
        var componentKeyPaths: [String] {
            name == "self" ? [] : [name.nameString]
        }
    #endif

    /// Reads the focused `Value` out of `root` without copying the chain (a `borrowing` read).
    borrowing func get(_ root: Root) -> Value {
        root[keyPath: keyPath]
    }
}

// MARK: - Branch domain operations

/// The `Tail` generic parameter defaults back to `Copyable` in an extension unless the suppression is
/// restated (SE-0390); `where Tail: ~Copyable` admits the constrained non-copyable tail.
public extension NonCopyableInductiveKeyPath.Branch where Tail: ~Copyable {
    /// The composed key path: this branch's head step appended to its tail's key path.
    var keyPath: KeyPath<Root, Value> {
        step.appending(path: tail.keyPath)
    }

    #if !EMBEDDED_SWIFT
        /// This branch's own component name (identity-eliminated) followed by the tail's components.
        var componentKeyPaths: [String] {
            (name == "self" ? [] : [name.nameString]) + tail.componentKeyPaths
        }
    #endif

    /// Reads the focused `Value` out of `root` without copying the chain (a `borrowing` read).
    borrowing func get(_ root: Root) -> Value {
        root[keyPath: keyPath]
    }
}

// MARK: - NonCopyableInductivePath conformance

//
// The read-only variant conforms to the shared borrowing-comparison bound (Plan 3.7 Phase 1): both
// case structs already expose `componentKeyPaths` through a borrowing getter, so the conformance adds
// no stored state. This is the common bound Phase 4's heterogeneous borrowing `~=` quantifies over,
// and to which the prism (Phase 2) and writable (Phase 3) variants conform as well.
//

extension NonCopyableInductiveKeyPath.Leaf: NonCopyableInductivePath {}

extension NonCopyableInductiveKeyPath.Branch: NonCopyableInductivePath where Tail: ~Copyable {}
