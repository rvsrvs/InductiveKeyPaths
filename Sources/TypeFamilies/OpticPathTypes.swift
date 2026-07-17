//
//  OpticPathTypes.swift
//  InductiveKeyPath
//
//  Created by Van Simmons on 7/5/26.
//

/// An optic that carries **provenance**: `Predecessor` records the value
/// type of the *parent node* in the traversal path.
///
/// For a **root node** the invariant `Predecessor == Root` holds — traversal
/// has not yet advanced, so the parent is the root itself. For every other
/// node, `Predecessor` is the `Value` type of the immediately preceding step.
///
/// ### Compile-time adjacency enforcement
///
/// `Predecessor` is what lets path-algebra operations enforce parent-child
/// relationships at compile time rather than at runtime. The
/// `isImmediateParent(of:)` extension method in `KeyPathAlgebra` carries a
/// `where Child.Predecessor == Value` constraint:
///
/// ```swift
/// // ✓ Compiles — Region.Predecessor == Division.Value
/// CompanyDivisionRegionHub.Division.isImmediateParent(of: CompanyDivisionRegionHub.Division.Region.self)
///
/// // ✗ Compile error — Hub.Predecessor == Region, not Division
/// CompanyDivisionRegionHub.Division.isImmediateParent(of: CompanyDivisionRegionHub.Division.Region.Hub.self)
/// ```
///
/// Passing a non-adjacent child is a **compile error**, not a runtime `false`.
/// The proof lives entirely in the type signature.
///
/// ### `~Copyable` and `~Escapable`
///
/// Inherited from ``OpticTypes``; preserved here so that move-only or
/// stack-allocated conformers can participate in path trees without
/// restriction.
///
/// - SeeAlso: ``OpticTypes``, ``LensTypes``
public protocol OpticPathTypes: OpticTypes {
    /// Value type of the parent node. For root nodes, `Predecessor == Root`.
    associatedtype Predecessor
    /// Accumulated single-hop component names from Root to Value.
    ///
    /// Each element is the property or case name extracted from Swift syntax at macro
    /// expansion time. Replaces the former `[AnyKeyPath]` representation, which was
    /// unavailable in release builds.
    static var components: [String] { get }
}
