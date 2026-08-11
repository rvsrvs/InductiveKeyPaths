import Testing
import TypeFamilies
@testable import TestFixtures

// MARK: - DependentHop protocol unit tests

// `nonisolated(unsafe) static let value` and `@unchecked Sendable` are used in the
// IIFE struct bodies below for the same plan-approved reason documented in
// Sources/TypeFamilies/DependentHop.swift:
//   - The structs are defined locally inside a closure, never stored or shared.
//   - `KeyPath` is a reference type; Swift 6 strict concurrency requires
//     `nonisolated(unsafe)` for static stored properties in this position.
//   - `@unchecked Sendable` is safe because the structs are closure-local, immutable after init.
// Plan: 2026-08-11-inductive-macro-dependent-hop-rewrite (D1/D2 rationale).

/// Verifies that `DependentHop` and `DependentWritableHop` support the associated-type
/// inference chain required by `#inductive` / `#inductiveWritable` macro expansions.
///
/// These tests are compile-time contracts: if `_H0.Value` does not resolve to the expected
/// concrete type, the test body itself will not compile (type mismatch in the assertion).
/// The `#expect` calls confirm the runtime values match as well.
///
/// The IIFE-closure pattern (D1), `KeyPath<Root, _>` wildcard (D2), and associated-type
/// chain hop ID (D3) are all exercised here, mirroring `DependentTypeExperiment.swift`.
@Suite("DependentHop protocol")
struct DependentHopTests {
    // MARK: - DependentHop

    /// Verifies that a struct conforming to `DependentHop` exposes `Value` as an associated
    /// type that the compiler resolves correctly from the `KeyPath<Root, _>` literal.
    ///
    /// Compile-time contract: `_H0.Value` must be inferred as `Base1` (the type of
    /// `\Parent1.base1`). If inference fails, the next line cannot bind `_H1`.
    @Test
    func dependentHop_associatedTypeInference_resolvesCorrectly() {
        // IIFE closure keeps _H0/_H1 out of module scope (D1).
        let result: Int = {
            // swiftlint:disable:next no_unchecked_sendable
            struct _H0: DependentHop, @unchecked Sendable {
                // swiftlint:disable:next no_nonisolated_unsafe
                nonisolated(unsafe) static let value: KeyPath<Parent1, _> = \Parent1.base1
            }
            // _H0.Value resolves to Base1 via associated-type inference (D2).
            // swiftlint:disable:next no_unchecked_sendable
            struct _H1: DependentHop, @unchecked Sendable {
                // swiftlint:disable:next no_nonisolated_unsafe
                nonisolated(unsafe) static let value: KeyPath<_H0.Value, _> = \_H0.Value.i
            }
            // Compose the two steps to read a concrete value.
            let composed: KeyPath<Parent1, Int> = _H0.value.appending(path: _H1.value)
            let parent = Parent1(base1: Base1(i: 42, s: "hello"))
            return parent[keyPath: composed]
        }()
        #expect(result == 42)
    }

    /// Verifies the three-hop chain: `_H0.Value → Parent1`, `_H1.Value → Base1`,
    /// `_H2.Value → Int`.  Each level anchors its `Root` using the prior struct's `.Value`.
    @Test
    func dependentHop_threeHopChain_resolvesCorrectly() {
        let result: Int = {
            // swiftlint:disable:next no_unchecked_sendable
            struct _H0: DependentHop, @unchecked Sendable {
                // swiftlint:disable:next no_nonisolated_unsafe
                nonisolated(unsafe) static let value: KeyPath<GrandParent, _> = \GrandParent.parent1
            }
            // swiftlint:disable:next no_unchecked_sendable
            struct _H1: DependentHop, @unchecked Sendable {
                // swiftlint:disable:next no_nonisolated_unsafe
                nonisolated(unsafe) static let value: KeyPath<_H0.Value, _> = \_H0.Value.base1
            }
            // swiftlint:disable:next no_unchecked_sendable
            struct _H2: DependentHop, @unchecked Sendable {
                // swiftlint:disable:next no_nonisolated_unsafe
                nonisolated(unsafe) static let value: KeyPath<_H1.Value, _> = \_H1.Value.i
            }
            let composed = _H0.value.appending(path: _H1.value).appending(path: _H2.value)
            let gp = GrandParent(
                parent1: Parent1(base1: Base1(i: 99, s: "x"))
            )
            return gp[keyPath: composed]
        }()
        #expect(result == 99)
    }

    // MARK: - DependentWritableHop

    /// Verifies that `DependentWritableHop` exposes `Value` as an associated type and that
    /// the resulting `WritableKeyPath` chain supports mutation.
    @Test
    func dependentWritableHop_associatedTypeInference_resolvesCorrectly() {
        var result = Parent1(base1: Base1(i: 0, s: "start"))
        let newValue: Int = {
            // swiftlint:disable:next no_unchecked_sendable
            struct _H0: DependentWritableHop, @unchecked Sendable {
                // swiftlint:disable:next no_nonisolated_unsafe
                nonisolated(unsafe) static let value: WritableKeyPath<Parent1, _> = \Parent1.base1
            }
            // swiftlint:disable:next no_unchecked_sendable
            struct _H1: DependentWritableHop, @unchecked Sendable {
                // swiftlint:disable:next no_nonisolated_unsafe
                nonisolated(unsafe) static let value: WritableKeyPath<_H0.Value, _> = \_H0.Value.i
            }
            let composed: WritableKeyPath<Parent1, Int> = _H0.value.appending(path: _H1.value)
            result[keyPath: composed] = 77
            return result[keyPath: composed]
        }()
        #expect(newValue == 77)
        #expect(result.base1.i == 77)
    }
}
