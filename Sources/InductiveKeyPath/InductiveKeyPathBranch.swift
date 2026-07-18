import TypeFamilies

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
