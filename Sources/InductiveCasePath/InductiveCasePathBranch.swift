import TypeFamilies

// MARK: - InductiveCasePathBranch

/// A multi-hop GADT case-path struct: the branch constructor of the free Kleisli category.
///
/// `InductiveCasePathBranch<Root, Next, Tail>` encodes the recursive case of an inductive
/// case path — a first case-hop from `Root` to `Next`, followed by the remaining path
/// `Tail` from `Next` to `Value`. No existential is stored; `Tail` is a concrete type
/// parameter, giving stack-allocation with no heap cost.
///
/// `@unchecked Sendable` is required because `CasePath` storage is not unconditionally Sendable.
// swiftlint:disable:next no_unchecked_sendable
public struct InductiveCasePathBranch<Root, Next, Tail: InductiveCasePathElement>: @unchecked Sendable, Equatable, Hashable, InductiveCasePathElement
    where Tail.Root == Next
{
    public typealias Value = Tail.Value
    public typealias First = Next

    public let casePath: CasePath<Root, Next>
    public let name: String
    public let tail: Tail

    public init(casePath: CasePath<Root, Next>, name: String, tail: Tail) {
        self.casePath = casePath
        self.name = name
        self.tail = tail
    }

    public var componentKeyPaths: [String] {
        (name == "self" ? [] : [name]) + tail.componentKeyPaths
    }

    public static func ==(lhs: Self, rhs: Self) -> Bool {
        lhs.name == rhs.name && lhs.casePath == rhs.casePath && lhs.tail.isEqual(to: rhs.tail)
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
        guard let next = Case<Next>(casePath)._extract(from: root) else { return nil }
        return tail.preview(next)
    }

    public func review(_ value: Value) -> Root {
        let next = tail.review(value)
        // swiftlint:disable:next force_cast
        return Case<Next>(casePath)._embed(next) as! Root
    }
}
