import TypeFamilies

// MARK: - InductiveCasePathLeaf

/// A single-hop GADT case-path struct: the leaf constructor of the free Kleisli category.
///
/// `InductiveCasePathLeaf<Root, Value>` encodes the base case of an inductive case path —
/// a single enum case projection from `Root` to `Value`. It carries no existential and
/// allocates no heap storage.
///
/// `@unchecked Sendable` is required because `CasePath` storage is not unconditionally Sendable.
// swiftlint:disable:next no_unchecked_sendable
public struct InductiveCasePathLeaf<Root, Value>: @unchecked Sendable, Equatable, Hashable, InductiveCasePathElement {
    public typealias First = Value

    public let casePath: CasePath<Root, Value>
    public let name: String

    public init(casePath: CasePath<Root, Value>, name: String) {
        self.casePath = casePath
        self.name = name
    }

    public var componentKeyPaths: [String] {
        name == "self" ? [] : [name]
    }

    public func hash(into hasher: inout Hasher) {
        for kp in componentKeyPaths {
            hasher.combine(kp)
        }
    }

    public func isEqual(to other: any InductiveCasePathElement<Root, Value>) -> Bool {
        guard let other = other as? Self else { return false }
        return self == other
    }

    public func preview(_ root: Root) -> Value? {
        Case<Value>(casePath)._extract(from: root)
    }

    public func review(_ value: Value) -> Root {
        // swiftlint:disable:next force_cast
        Case<Value>(casePath)._embed(value) as! Root
    }
}
