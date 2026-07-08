//
//  LensTypes.swift
//  InductiveKeyPath
//
//  Created by Van Simmons on 7/3/26.
//

extension KeyPath: OpticTypes { }

/// A concrete optic path that exposes its key-path fragments for use in
/// the path-algebra operators defined in `KeyPathAlgebra`.
///
/// `LensTypes` extends ``OpticPathTypes`` with two static properties:
///
/// - ``step`` — the **single-hop** `KeyPath` from `Predecessor` to `Value`
///   (the one edge this node contributes to the traversal).
/// - ``components`` — the **full accumulated sequence** of single-hop key
///   paths from `Root` to `Value`, each type-erased to `AnyKeyPath`.
///
/// Every path-algebra operator (`>=~`, `<=~`, `>~`, `<~`, `~=`, `classify`)
/// in `KeyPathAlgebra` reduces to a prefix comparison of `components` arrays.
/// Because both properties are `static`, comparisons operate on metatypes —
/// no instances are required.
///
/// ### Example
///
/// For a node representing `Company → Division → Region → Hub` (3 hops):
///
/// ```swift
/// CompanyToHub.Division.Region.Hub.step
///     // == \Region.hub
/// CompanyToHub.Division.Region.Hub.components
///     // == [\Company.division, \Division.region, \Region.hub]
/// ```
///
/// ### `KeyPath` retroactive conformance to `OpticTypes`
///
/// The `extension KeyPath: OpticTypes {}` declaration at the top of this
/// file makes every standard Swift key path a first-class participant in
/// mixed-type algebra expressions alongside `LensTypes` conformers.
///
/// ### `~Copyable` and `~Escapable`
///
/// Inherited from ``OpticPathTypes``; preserved here so that adopters are
/// not constrained to heap-allocated types.
///
/// - SeeAlso: ``OpticPathTypes``, ``DependentTypes``
public protocol LensTypes: OpticPathTypes {
    /// Single incremental KeyPath from the parent's Value to this node's Value.
    static var step: KeyPath<Predecessor, Value> { get }
    /// Decomposed single-hop components of the full path, each erased to AnyKeyPath.
    /// For a 3-hop path Root→A→B→C: [\Root.a, \A.b, \B.c]
    static var components: [AnyKeyPath] { get }
}
