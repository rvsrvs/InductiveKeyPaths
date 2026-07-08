//
//  InductiveTypes.swift
//  InductiveKeyPath
//
//  Created by Van Simmons on 7/3/26.
//

/// A protocol for types that form an **inductive chain**: each conforming
/// type names the type of the next node in the chain via `Next`.
///
/// The chain terminates when `Next` is `Never`. `Never` itself conforms to
/// `InductiveTypes` with `Next = Never`, providing the *base case* of the
/// recursion — the leaf of the chain.
///
/// ### Relationship to other TypeFamilies protocols
///
/// `InductiveTypes` is independent of ``DependentTypes`` and ``OpticTypes``.
/// The `@Inductive` macro synthesises conformances to all four protocols
/// simultaneously, but each captures a distinct aspect:
///
/// | Protocol          | What it contributes            |
/// | :---------------- | :----------------------------- |
/// | `DependentTypes`  | type-level value (`value`)     |
/// | `InductiveTypes`  | chain linkage (`Next`)         |
/// | `OpticTypes`      | traversal source and focus     |
/// | `LensTypes`       | concrete key-path fragments    |
///
/// ### `~Copyable` and `~Escapable`
///
/// Both constraints are suppressed so that move-only or region-isolated
/// types can form inductive chains without modification.
///
/// - SeeAlso: ``DependentTypes``, ``LensTypes``
public protocol InductiveTypes: ~Copyable, ~Escapable {
    /// The `Value` type of the immediately following (child) node.
    ///
    /// Use `Never` to signal a leaf — the end of the inductive chain.
    associatedtype Next
}

extension Never: InductiveTypes {
    public typealias Next = Self
}
