import TypeFamilies

// MARK: - InductiveKeyPathLeaf

/// A single-hop GADT key-path struct: the leaf constructor of the free category over `KeyPath`.
///
/// `InductiveKeyPathLeaf<Root, Value>` encodes the base case of an inductive key path —
/// a single property access from `Root` to `Value`. It carries no existential and
/// allocates no heap storage.
///
/// `typealias First = Value` marks this as a leaf: there is no intermediate step.
// swiftlint:disable:next no_unchecked_sendable
public struct InductiveKeyPathLeaf<Root, Value>: @unchecked Sendable, InductiveKeyPathElement {
    public typealias First = Value
    public let step: KeyPath<Root, Value>
    public let name: String

    public init(step: KeyPath<Root, Value>, name: String) {
        self.step = step
        self.name = name
    }

    public var keyPath: KeyPath<Root, Value> {
        step
    }

    public var componentKeyPaths: [String] {
        name == "self" ? [] : [name]
    }
}
