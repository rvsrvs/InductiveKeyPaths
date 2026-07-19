import TypeFamilies

// MARK: - AnyInductiveKeyPath

/// A type-erased `InductiveKeyPathElement` for heterogeneous storage.
///
/// Wrap an `InductiveKeyPath.Leaf` or `InductiveKeyPath.Branch` to erase the concrete
/// GADT type. Heap allocation is explicit at the erasure site:
/// `AnyInductiveKeyPath(#inductive(\Root.a.b.c))`.
/// Equality and hashing are extensional: based on `componentKeyPaths`.
///
/// `@unchecked Sendable` is retained because `KeyPath<Root, Value>` is not
/// unconditionally Sendable with unconstrained Root and Value under strict concurrency.
// swiftlint:disable:next no_unchecked_sendable
public struct AnyInductiveKeyPath<Root, Value>: @unchecked Sendable {
    public let keyPath: KeyPath<Root, Value>
    public let componentKeyPaths: [String]
    private let _storage: _Storage

    private enum _Storage {
        case leaf(InductiveKeyPath.Leaf<Root, Value>)
        case branch
    }

    public init(_ ikp: some InductiveKeyPathElement<Root, Value>) {
        self.keyPath = ikp.keyPath
        self.componentKeyPaths = ikp.componentKeyPaths
        self._storage = ikp.fold(leaf: { .leaf($0) }, branch: { _ in .branch })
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

    /// Returns the match discriminator captured at erasure time, reflecting the original GADT constructor.
    public var match: InductiveKeyPath.Match {
        switch _storage {
            case .leaf: .leaf
            case .branch: .branch
        }
    }

    public func fold<R>(
        leaf leafFn: (InductiveKeyPath.Leaf<Root, Value>) -> R,
        branch branchFn: (Self) -> R
    ) -> R {
        switch _storage {
            case let .leaf(l): leafFn(l)
            case .branch: branchFn(self)
        }
    }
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
