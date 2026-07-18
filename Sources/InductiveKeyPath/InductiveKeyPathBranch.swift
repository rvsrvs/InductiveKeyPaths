import TypeFamilies

// MARK: - InductiveKeyPathBranch

/// A multi-hop GADT key-path struct: the branch constructor of the free category over `KeyPath`.
///
/// `InductiveKeyPathBranch<Root, Next, Tail>` encodes the recursive case of an inductive
/// key path — a first property access from `Root` to `Next`, followed by the remaining path
/// `Tail` from `Next` to `Value`. No existential is stored; `Tail` is a concrete type
/// parameter, so the full path is stack-allocated.
///
/// `typealias First = Next` distinguishes a branch from a leaf: the first step leads to
/// an intermediate type, not directly to `Value`.
// swiftlint:disable:next no_unchecked_sendable
public struct InductiveKeyPathBranch<Root, Next, Tail: InductiveKeyPathElement>: @unchecked Sendable, InductiveKeyPathElement
    where Tail.Root == Next
{
    public typealias Value = Tail.Value
    public typealias First = Next
    public let step: KeyPath<Root, Next>
    public let name: String
    public let tail: Tail

    public init(step: KeyPath<Root, Next>, name: String, tail: Tail) {
        self.step = step
        self.name = name
        self.tail = tail
    }

    public var keyPath: KeyPath<Root, Tail.Value> {
        step.appending(path: tail.keyPath)
    }

    public var componentKeyPaths: [String] {
        (name == "self" ? [] : [name]) + tail.componentKeyPaths
    }
}
