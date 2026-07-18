import TypeFamilies

// MARK: - AnyInductiveKeyPath

/// A type-erased `InductiveKeyPathElement` that drops the `Next` type parameter.
///
/// Use when the intermediate type is irrelevant — e.g. for local bindings via
/// `let x = #inductive(\Root.a.b.c)` without a `Next` annotation.
/// Equality and hashing are extensional: based on `componentKeyPaths`.
///
/// `@unchecked Sendable` is retained because `KeyPath<Root, Value>` is not
/// unconditionally Sendable with unconstrained Root and Value under strict concurrency.
// swiftlint:disable:next no_unchecked_sendable
public struct AnyInductiveKeyPath<Root, Value>: @unchecked Sendable {
    public let keyPath: KeyPath<Root, Value>
    public let componentKeyPaths: [String]

    public init(_ ikp: some InductiveKeyPathElement<Root, Value>) {
        self.keyPath = ikp.keyPath
        self.componentKeyPaths = ikp.componentKeyPaths
    }

    public static func ==(lhs: Self, rhs: Self) -> Bool {
        lhs.componentKeyPaths == rhs.componentKeyPaths
    }

    public func hash(into hasher: inout Hasher) {
        for name in componentKeyPaths {
            hasher.combine(name)
        }
    }
}

extension AnyInductiveKeyPath: InductiveKeyPathElement {
    public typealias First = Value
}

// MARK: - Cross-type equality

public func == <Root, Value>(
    lhs: AnyInductiveKeyPath<Root, Value>,
    rhs: some InductiveKeyPathElement<Root, Value>
) -> Bool {
    lhs.componentKeyPaths == rhs.componentKeyPaths
}

public func == <Root, Value>(
    lhs: some InductiveKeyPathElement<Root, Value>,
    rhs: AnyInductiveKeyPath<Root, Value>
) -> Bool {
    lhs.componentKeyPaths == rhs.componentKeyPaths
}
