import InductiveKeyPath
import TypeFamilies

// MARK: - DependentHop Design Verification Experiments

//
// This file documents three experimentally verified properties (D1–D3) that
// underpin the IIFE-closure code-generation strategy for `#inductive`:
//
//   D1 — `DependentHop<Root, Value>` protocol: a `static var value: KeyPath<Root, Value>`
//        allows closure-local structs (_H0, _H1, …) to expose their `Value` associated type
//        so subsequent structs can anchor their `Root` without naming intermediate types.
//
//   D2 — `KeyPath<Blog, _>` wildcard annotation: the `_` placeholder lets the compiler infer
//        `Value` from the right-hand literal, keeping macro-generated code free of explicit
//        intermediate type names.
//
//   D3 — `_H{i-1}.Value.XxxHop.self` resolves via the associated-type chain to the same
//        `ObjectIdentifier` as the module-scope token (e.g., `Author.ProfileHop.self`),
//        making hop IDs macro-derivable from syntax alone without naming intermediate types.
//
// IIFE closure strategy: wrapping all _H{i} structs inside an immediately-invoked closure
// keeps their names out of module scope, preventing collisions across multiple `#inductive`
// call sites in the same file.
//
// `nonisolated(unsafe) static let value` is used inside IIFE closure bodies because:
//   - The struct is defined locally inside a closure, never stored or shared across threads.
//   - `KeyPath` instances are immutable reference types after construction.
//   - Swift 6 strict-concurrency requires `nonisolated(unsafe)` for static stored properties
//     that cannot be proven `Sendable` by the compiler in this position.
// `@unchecked Sendable` is safe here for the same reasons: closure-local, immutable after init.

// MARK: - Experiment namespace

private enum DependentTypeVerifications {
    // MARK: - D1: IIFE closure with local hop structs (verifies the IIFE pattern compiles)

    /// Verifies D1: hop structs can be local to a closure, making the expansion self-contained.
    static var verifyLocalIIFEClosurePattern: Void {
        let bioPath = {
            struct _H0: DependentHop, @unchecked Sendable { nonisolated(unsafe) static let value: KeyPath<Blog, _> = \Blog.owner }
            struct _H1: DependentHop, @unchecked Sendable { nonisolated(unsafe) static let value: KeyPath<_H0.Value, _> = \_H0.Value.profile }
            struct _H2: DependentHop, @unchecked Sendable { nonisolated(unsafe) static let value: KeyPath<_H1.Value, _> = \_H1.Value.bio }
            return InductiveKeyPath.Branch(
                step: _H0.value,
                hopID: PathHopID(_H0.self),
                tail: InductiveKeyPath.Branch(
                    step: _H1.value,
                    hopID: PathHopID(_H1.self),
                    tail: InductiveKeyPath.Leaf(
                        step: _H2.value,
                        hopID: PathHopID(_H2.self)
                    )
                )
            )
        }()
        _ = bioPath
    }

    // MARK: - D2: KeyPath ObjectIdentifier on instances (verifies D2 — `_` wildcard inference)

    /// Verifies D2: `KeyPath` instance `ObjectIdentifier` can serve as a hop ID, confirming
    /// the `_` wildcard inference works for `static let value: KeyPath<Root, _>`.
    ///
    /// `DependentHop` is still needed for `.Value` chaining — `_H0.value` is a value, not a type,
    /// so `KeyPath<_H0.value, _>` doesn't work. The protocol's associated type is the only
    /// way to name the intermediate type without knowing it at macro expansion time.
    static var verifyObjectIDOnKeyPathInstance: Void {
        let bioPath = {
            struct _H0: DependentHop, @unchecked Sendable { nonisolated(unsafe) static let value: KeyPath<Blog, _> = \Blog.owner }
            struct _H1: DependentHop, @unchecked Sendable { nonisolated(unsafe) static let value: KeyPath<_H0.Value, _> = \_H0.Value.profile }
            struct _H2: DependentHop, @unchecked Sendable { nonisolated(unsafe) static let value: KeyPath<_H1.Value, _> = \_H1.Value.bio }
            return InductiveKeyPath.Branch(
                step: _H0.value,
                hopID: PathHopID(_H0.value),
                tail: InductiveKeyPath.Branch(
                    step: _H1.value,
                    hopID: PathHopID(_H1.value),
                    tail: InductiveKeyPath.Leaf(
                        step: _H2.value,
                        hopID: PathHopID(_H2.value)
                    )
                )
            )
        }()
        _ = bioPath
    }

    // MARK: - D3: Shared hop ID via associated-type chain (verifies cross-path comparability)

    /// Verifies D3: `_H0.Value.ProfileHop.self` resolves to the same `ObjectIdentifier` as
    /// `Author.ProfileHop.self`, so `#inductive` can produce cross-path-comparable hop IDs
    /// without naming `Author` at macro expansion time.
    static var verifySharedHopIDViaAssociatedTypeChain: Void {
        let bioPath = {
            struct _H0: DependentHop, @unchecked Sendable { nonisolated(unsafe) static let value: KeyPath<Blog, _> = \Blog.owner }
            struct _H1: DependentHop, @unchecked Sendable { nonisolated(unsafe) static let value: KeyPath<_H0.Value, _> = \_H0.Value.profile }
            struct _H2: DependentHop, @unchecked Sendable { nonisolated(unsafe) static let value: KeyPath<_H1.Value, _> = \_H1.Value.bio }
            // Use _H0.Value.ProfileHop.self for the intermediate hop ID — macro-derivable from syntax alone.
            // Verify D3: _H0.Value.ProfileHop.self must resolve to the same ObjectIdentifier as Author.ProfileHop.self.
            assert(PathHopID(_H0.Value.ProfileHop.self) == PathHopID(Author.ProfileHop.self))
            return InductiveKeyPath.Branch(
                step: _H0.value,
                hopID: PathHopID(Blog.OwnerHop.self),
                tail: InductiveKeyPath.Branch(
                    step: _H1.value,
                    hopID: PathHopID(_H0.Value.ProfileHop.self),
                    tail: InductiveKeyPath.Leaf(
                        step: _H2.value,
                        hopID: PathHopID(_H1.Value.BioHop.self)
                    )
                )
            )
        }()
        _ = bioPath
    }
}
