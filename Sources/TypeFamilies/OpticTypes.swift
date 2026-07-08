//
//  OpticTypes.swift
//  InductiveKeyPath
//
//  Created by Van Simmons on 7/5/26.
//

/// The root protocol of the optic type hierarchy, parameterised over the
/// **source** type (`Root`) and the **focus** type (`Value`).
///
/// An *optic* is a composable, type-safe accessor. `OpticTypes` encodes
/// the minimal two-type signature common to all optics: where traversal
/// starts (`Root`) and where it ends (`Value`), without constraining how
/// the traversal is performed.
///
/// Swift's built-in `KeyPath<Root, Value>` retroactively conforms to
/// `OpticTypes` (see ``LensTypes``), making every standard key path a
/// first-class participant in path algebra.
///
/// ### Subprotocols
///
/// - ``OpticPathTypes`` — adds `Predecessor` for path-relative navigation
/// - ``LensTypes`` — adds `step` and `components` for the algebra operators
///
/// ### `~Copyable` and `~Escapable`
///
/// Both constraints are suppressed so that conforming types are not
/// unnecessarily restricted to heap-allocated or copyable forms.
///
/// - SeeAlso: ``OpticPathTypes``, ``LensTypes``
public protocol OpticTypes<Root, Value>: ~Copyable, ~Escapable {
    associatedtype Root
    associatedtype Value
}
