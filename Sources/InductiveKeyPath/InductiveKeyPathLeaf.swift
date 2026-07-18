import TypeFamilies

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
