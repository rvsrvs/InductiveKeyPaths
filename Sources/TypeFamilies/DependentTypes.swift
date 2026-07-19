//
//  DependentTypes.swift
//  InductiveKeyPath
//
//  Created by Van Simmons on 6/29/26.
//

/// A protocol that encodes a Swift approximation of *dependent types*: the
/// conforming type acts as the **index** into a type family, and `value`
/// is the unique element of `D` selected by that index.
///
/// In a full dependent-type system a type can depend on a value. Swift does
/// not support this direction natively, but `DependentTypes` approximates it
/// by making each distinct conforming *type* select a distinct compile-time
/// *value* of `D` through the static `value` property.
///
/// Because `value` is **static**, the selection is resolved entirely by the
/// type system — no instances are required and no dynamic dispatch occurs.
/// The conforming struct's *name* is the type-level index; its `value` is
/// the element of `D` that index denotes.
///
/// ### Usage with `@Lens`
///
/// The `@Lens` macro synthesises a `DependentTypes` conformance where `D` is the
/// concrete GADT type — `InductiveKeyPath.Leaf` for single-hop paths, or
/// `InductiveKeyPath.Branch<Root, Next, Tail>` for multi-hop paths:
///
/// ```swift
/// @Lens(keyPath: \Company.division.region)
/// public struct CompanyToRegion {}
/// // CompanyToRegion.D == InductiveKeyPath.Branch<Company, Division, InductiveKeyPath.Leaf<Division, Region>>
/// // CompanyToRegion.value.keyPath == \Company.division.region
/// // CompanyToRegion.value.componentKeyPaths == ["division", "region"]
/// ```
///
/// Two structs synthesised from different key paths produce different `D`
/// types and different `value` properties; the Swift type-checker enforces
/// their distinctness at every call site.
///
/// ### `~Copyable` and `~Escapable`
///
/// Both copyability and escapability are suppressed so that move-only
/// (`~Copyable`) or region-isolated (`~Escapable`) types can adopt this
/// protocol without modification, keeping the abstraction maximally general.
public protocol DependentTypes<D>: ~Copyable, ~Escapable {
    associatedtype D
    static var value: D { get }
}

public extension DependentTypes {
    var value: D {
        Self.value
    }
}
