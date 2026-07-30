import TypeFamilies

// MARK: - NonCopyableWritableKeyPathAccessing

/// The observable operations of the **non-copyable** inductive writable key-path family — the
/// `~Copyable` sibling of the shipping ``WritableKeyPathOperations`` (Plan 3.7 Phase 3).
///
/// This is the `operations:` protocol the generated ``NonCopyableInductiveWritableKeyPath/Induction``
/// refines. It is `~Copyable & ~Escapable` (Plan 3.1 D2): a `.borrowed`-generated `Induction` is
/// `~Copyable` and may only refine a marker that is itself `~Copyable`. The shipping
/// ``WritableKeyPathOperations`` cannot be reused here because it refines `Sendable, Hashable,
/// Equatable`, all of which pin their conformers to `Copyable` (Plan 3.7 D5); this fresh marker is the
/// single concrete cost of the witness-mode route.
///
/// It declares the composed `keyPath` and `componentKeyPaths` as `borrowing` getters so a `~Copyable`
/// `Branch` can read them off its `tail` without copying the chain. The write-side `set`/`modify` take
/// `inout Root` and so cannot appear on a borrowed *read* witness (a borrowed witness holds an
/// immutable pointer, Plan 3 rationale); they are supplied as `borrowing` domain methods on the
/// generated `Leaf`/`Branch` below.
public protocol NonCopyableWritableKeyPathAccessing<Root, Value>: ~Copyable & ~Escapable {
    associatedtype Root
    associatedtype Value

    /// The fully composed writable key path from `Root` to `Value`.
    var keyPath: WritableKeyPath<Root, Value> { borrowing get }
    #if !EMBEDDED_SWIFT
        /// Property names in root-to-value order; identity hops (`\.self`) are cut-eliminated.
        var componentKeyPaths: [String] {
            borrowing get
        }
    #endif
}

// MARK: - NonCopyableInductiveWritableKeyPath namespace

/// Caseless namespace enum for the **non-copyable** writable-lens sibling family (Plan 3.7 D1).
///
/// The additive `~Copyable` counterpart to the shipping ``InductiveWritableKeyPath``: the shipping
/// `Copyable` family is untouched (it keeps its value-algebra — `~=`, `Hashable`, `Set`/`Dictionary`
/// storage), while a caller who wants a long inductive writable chain that is never copied wholesale
/// reaches this sibling by naming ``NonCopyableInductiveWritableKeyPath/Leaf``/
/// ``NonCopyableInductiveWritableKeyPath/Branch`` directly (the `#inductiveWritable` macro cannot
/// produce it — its `any …Element` existential return type requires `Copyable`, Plan 3.7 D5).
///
/// `@GADT(witness: .borrowed)` over the same `Signature` field shape as the shipping family (a
/// `WritableKeyPath<Root, …>` step instead of a `KeyPath<Root, …>` step) emits the `~Copyable`
/// `Leaf`/`Branch`/`Induction`/`Visitor`/`Match` scaffolding plus the `~Copyable & ~Escapable` borrowed
/// read witness; the domain `keyPath`/`componentKeyPaths`/`get`/`set`/`modify` operations are supplied
/// by the extensions below, exactly as the shipping family completes its own.
public enum NonCopyableInductiveWritableKeyPath {
    /// The ADT spec — a bare case list mirroring ``InductiveWritableKeyPath/Signature``. `leaf` is a
    /// single writable-property access from `Root` to `Value`; `branch` is a first writable access from
    /// `Root` to an intermediate `Next`, followed by the recursive tail (``TypeFamilies/Inductive``,
    /// which `@GADT` lifts to a constrained generic tail with `Value == Tail.Value`).
    @GADT(
        namespace: NonCopyableInductiveWritableKeyPath.self,
        operations: NonCopyableWritableKeyPathAccessing.self,
        witness: .borrowed
    )
    public enum Signature<Root, Next, Value> {
        case leaf(step: WritableKeyPath<Root, Value>, name: StaticString)
        case branch(step: WritableKeyPath<Root, Next>, name: StaticString, tail: Inductive<Next, Value>)
    }
}

// MARK: - Leaf domain operations

//
// `@GADT(witness: .borrowed)` generates the `~Copyable` `Leaf`/`Branch` structs (fields, memberwise
// init, `match`/`fold`/`accept`, and the borrowed-witness primitive) and declares their conformance to
// `Induction` — which refines `NonCopyableWritableKeyPathAccessing`. The domain operations that
// complete that conformance are supplied here, in the same module, exactly as the shipping family does
// in `InductiveWritableKeyPath+Conformances.swift`. No `Hashable`/`Equatable`/`Sendable` witnesses are
// added: a `~Copyable` type cannot satisfy them (Plan 3.7 Non-Goal). `set`/`modify` take `inout Root`
// and mutate through the composed `WritableKeyPath`; they are `borrowing` on `self` so the path chain
// is read, never copied (Plan 3 rationale: a shared read witness cannot hold `inout Root`).
//

public extension NonCopyableInductiveWritableKeyPath.Leaf {
    /// The single-hop writable key path this leaf wraps.
    var keyPath: WritableKeyPath<Root, Value> {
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

    /// Writes `value` into `root` along this leaf's writable key path without copying the chain.
    borrowing func set(_ root: inout Root, to value: Value) {
        root[keyPath: keyPath] = value
    }

    /// Applies `f` to the focused `Value` in place without copying the chain.
    borrowing func modify(_ root: inout Root, _ f: (inout Value) -> Void) {
        f(&root[keyPath: keyPath])
    }
}

// MARK: - Branch domain operations

/// The `Tail` generic parameter defaults back to `Copyable` in an extension unless the suppression is
/// restated (SE-0390); `where Tail: ~Copyable` admits the constrained non-copyable tail.
public extension NonCopyableInductiveWritableKeyPath.Branch where Tail: ~Copyable {
    /// The composed writable key path: this branch's head step appended to its tail's key path.
    /// The composed `WritableKeyPath` is writable iff every hop is writable.
    var keyPath: WritableKeyPath<Root, Value> {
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

    /// Writes `value` into `root` along this branch's composed writable key path without copying the
    /// chain.
    borrowing func set(_ root: inout Root, to value: Value) {
        root[keyPath: keyPath] = value
    }

    /// Applies `f` to the focused `Value` in place without copying the chain.
    borrowing func modify(_ root: inout Root, _ f: (inout Value) -> Void) {
        f(&root[keyPath: keyPath])
    }
}

// MARK: - NonCopyableInductivePath conformance

//
// The writable variant conforms to the shared borrowing-comparison bound (Plan 3.7 Phase 1): both case
// structs already expose `componentKeyPaths` through a borrowing getter, so the conformance adds no
// stored state. This completes the shared bound across all three variants (read-only Phase 1, prism
// Phase 2, writable here), so Phase 4's heterogeneous borrowing `~=` is total over them.
//

extension NonCopyableInductiveWritableKeyPath.Leaf: NonCopyableInductivePath {}

extension NonCopyableInductiveWritableKeyPath.Branch: NonCopyableInductivePath where Tail: ~Copyable {}
