import TypeFamilies

// MARK: - AnyInductiveKeyPath

/// A type-erased `InductiveKeyPathElement` that drops the `Next` type parameter.
///
/// Use when the intermediate type is irrelevant — e.g. for local bindings via
/// `let x = #inductive(\Root.a.b.c)` without a `Next` annotation.
/// Equality and hashing are extensional: based on `componentKeyPaths`.
public struct AnyInductiveKeyPath<Root, Value>: @unchecked Sendable {
    public let keyPath: KeyPath<Root, Value>
    public let componentKeyPaths: [AnyKeyPath]

    public init(_ ikp: some InductiveKeyPathElement<Root, Value>) {
        self.keyPath = ikp.keyPath
        self.componentKeyPaths = ikp.componentKeyPaths
    }

    public static func ==(lhs: Self, rhs: Self) -> Bool {
        lhs.componentKeyPaths == rhs.componentKeyPaths
    }

    public func hash(into hasher: inout Hasher) {
        for kp in componentKeyPaths {
            hasher.combine(kp)
        }
    }
}

extension AnyInductiveKeyPath: InductiveKeyPathElement {}

// MARK: - Cross-type equality

public func == <Root, Value>(
    lhs: AnyInductiveKeyPath<Root, Value>,
    rhs: InductiveKeyPath<Root, some Any, Value>
) -> Bool {
    lhs.componentKeyPaths == rhs.componentKeyPaths
}

public func == <Root, Value>(
    lhs: InductiveKeyPath<Root, some Any, Value>,
    rhs: AnyInductiveKeyPath<Root, Value>
) -> Bool {
    lhs.componentKeyPaths == rhs.componentKeyPaths
}
