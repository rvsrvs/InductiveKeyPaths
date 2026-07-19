import TypeFamilies

// MARK: - AnyInductiveCasePath

/// A type-erased `InductiveCasePathElement` for heterogeneous storage.
///
/// Wrap an `InductiveCasePath.Leaf` or `InductiveCasePath.Branch` to erase the concrete
/// GADT type. Heap allocation is explicit at the erasure site:
/// `AnyInductiveCasePath(#inductive(\Root.Cases.caseName))`.
/// Equality and hashing are extensional: based on `componentKeyPaths`.
///
/// `@unchecked Sendable` is required because the stored closures are not
/// unconditionally Sendable. Safety is guaranteed by immutability — closures
/// are set once at `init` and are never mutated.
// swiftlint:disable:next no_unchecked_sendable
public struct AnyInductiveCasePath<Root, Value>: Equatable, Hashable, @unchecked Sendable {
    public let componentKeyPaths: [String]
    private let _preview: (Root) -> Value?
    private let _review: (Value) -> Root
    private let _storage: _Storage

    private enum _Storage {
        case leaf(InductiveCasePath.Leaf<Root, Value>)
        case branch
    }

    public init(_ icp: some InductiveCasePathElement<Root, Value>) {
        self.componentKeyPaths = icp.componentKeyPaths
        self._preview = icp.preview
        self._review = icp.review
        self._storage = icp.fold(leaf: { .leaf($0) }, branch: { _ in .branch })
    }

    public func preview(_ root: Root) -> Value? {
        _preview(root)
    }

    public func review(_ value: Value) -> Root {
        _review(value)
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

extension AnyInductiveCasePath: InductiveCasePathElement {
    public typealias First = Value

    /// Returns the match discriminator captured at erasure time, reflecting the original GADT constructor.
    public var match: InductiveCasePath.Match {
        switch _storage {
            case .leaf: .leaf
            case .branch: .branch
        }
    }

    public func fold<R>(
        leaf leafFn: (InductiveCasePath.Leaf<Root, Value>) -> R,
        branch branchFn: (Self) -> R
    ) -> R {
        switch _storage {
            case let .leaf(l): leafFn(l)
            case .branch: branchFn(self)
        }
    }

    /// `accept` for the branch case is unsupported: the concrete Branch type was erased at init.
    /// AnyInductiveCasePath is removed in Phase 3; use the structural fold directly until then.
    public func accept<V: InductiveCasePathVisitor>(_ visitor: inout V) -> V.Result
        where V.Root == Root, V.Value == Value
    {
        switch _storage {
            case let .leaf(l): l.accept(&visitor)
            case .branch:
                preconditionFailure(
                    "accept on AnyInductiveCasePath branch is unsupported: " +
                        "the concrete Branch type was erased at initialisation. " +
                        "Use fold(leaf:branch:) directly. AnyInductiveCasePath is removed in Phase 3."
                )
        }
    }

    public func isEqual(to other: any InductiveCasePathElement<Root, Value>) -> Bool {
        componentKeyPaths == other.componentKeyPaths
    }
}

// MARK: - Cross-type equality

public func == <Root, Value>(
    lhs: AnyInductiveCasePath<Root, Value>,
    rhs: some InductiveCasePathElement<Root, Value>
) -> Bool {
    lhs.componentKeyPaths == rhs.componentKeyPaths
}

public func == <Root, Value>(
    lhs: some InductiveCasePathElement<Root, Value>,
    rhs: AnyInductiveCasePath<Root, Value>
) -> Bool {
    lhs.componentKeyPaths == rhs.componentKeyPaths
}
