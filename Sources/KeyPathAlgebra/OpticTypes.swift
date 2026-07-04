//
//  OpticTypes.swift
//  InductiveKeyPath
//
//  Created by Van Simmons on 7/3/26.
//

public protocol OpticTypes: ~Copyable, ~Escapable {
    associatedtype Root
    associatedtype Value
}

extension KeyPath: OpticTypes { }

public protocol OpticPathTypes: OpticTypes {
    /// Value type of the parent node. For root nodes, Predecessor == Root.
    associatedtype Predecessor
    /// Single incremental KeyPath from the parent's Value to this node's Value.
    static var step: KeyPath<Predecessor, Value> { get }
}

public protocol LensTypes: OpticPathTypes {
    /// Decomposed single-hop components of the full path, each erased to AnyKeyPath.
    /// For a 3-hop path Root→A→B→C: [\Root.a, \A.b, \B.c]
    static var components: [AnyKeyPath] { get }
}
