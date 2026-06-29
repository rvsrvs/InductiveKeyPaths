public protocol InductiveKeyPathElement<
    Root,
    Value
>: Hashable, Equatable {
    associatedtype Root
    associatedtype Value

    var keyPath: KeyPath<Root, Value> { get }
}

// MARK: - Protocol defaults
extension InductiveKeyPathElement {
    public func isEqual(to other: any InductiveKeyPathElement) -> Bool {
        guard let other = other as? Self else { return false }
        return self == other
    }
}

// MARK: - InductiveKeyPath

/// A type-safe, inductively-defined key path from `Root` to `Value` through an
/// intermediate type `Next`.
///
/// ## Why is there `any InductiveKeyPathElement<Next, Value>` in the
/// `branch` case?
///
/// In a language with Generalized Algebraic Data Types (GADTs), the `branch`
/// case could introduce its own generic parameter for the child's internal
/// intermediate type — call it `ChildNext` — scoped only to that case:
///
/// ```
/// // Hypothetical GADT syntax — not valid Swift
/// case branch<ChildNext>(
///     keyPath: KeyPath<Root, Next>,
///     child:   InductiveKeyPath<Next, ChildNext, Value>
/// )
/// ```
///
/// Swift enum cases cannot introduce per-case generic parameters, so `ChildNext`
/// cannot be scoped to `branch` alone. The existential
/// `any InductiveKeyPathElement<Next, Value>` is the idiomatic workaround:
/// it erases `ChildNext` while preserving the two constraints that matter —
/// the child's root equals `Next`, and the child's value equals `Value`.
public enum InductiveKeyPath<Root, Next, Value>: @unchecked Sendable {
    case branch(
        keyPath: KeyPath<Root, Next>,
        child: any InductiveKeyPathElement<Next, Value>
    )
    case leaf(KeyPath<Root, Value>)
}

extension KeyPath: InductiveKeyPathElement {
    typealias Next = Never
    public var keyPath: Self { self }
}

// MARK: - Leaf Initializers
public extension InductiveKeyPath where Next == Never {
    init(keyPath: KeyPath<Root, Value>) {
        self = .leaf(keyPath)
    }
}

// MARK: - Composing initializers
public extension InductiveKeyPath {
    init(
        _ kp1: KeyPath<Root, Next>,
        _ kp2: KeyPath<Next, Value>
    ) {
        self = .branch(keyPath: kp1, child: InductiveKeyPath<_, Never, _>(keyPath: kp2))
    }

    init<TailNext>(
        _ kp1: KeyPath<Root, Next>,
        _ tail: InductiveKeyPath<Next, TailNext, Value>
    ) {
        self = .branch(keyPath: kp1, child: tail)
    }
}

extension InductiveKeyPath: InductiveKeyPathElement {
    public var keyPath: KeyPath<Root, Value> {
        switch self {
            case .leaf(let kp):
                return kp
            case .branch(let kp, let child):
                return kp.appending(path: child.keyPath)
        }
    }
}

extension InductiveKeyPath: Hashable, Equatable {
    // Hash is aligned with ~= (extensional equality): determined by the
    // cut-eliminated component sequence, not the structural representation.
    // Paths that differ only by identity hops hash identically.
    public func hash(into hasher: inout Hasher) {
        for kp in componentKeyPaths { hasher.combine(kp) }
    }

    public static func == (lhs: Self, rhs: Self) -> Bool {
        switch (lhs, rhs) {
        case (.leaf(let l), .leaf(let r)):
            return l == r
        case (.branch(let lkp, let lchild), .branch(let rkp, let rchild)):
            return lkp == rkp && lchild.isEqual(to: rchild)
        default:
            return false
        }
    }

    public func isEqual(to other: Self) -> Bool {
        return self == other
    }

    public func isSuperpath<N, OtherValue>(of other: InductiveKeyPath<Root, N, OtherValue>) -> Bool {
        let mine   = componentKeyPaths
        let theirs = other.componentKeyPaths
        guard mine.count <= theirs.count else { return false }
        return zip(mine, theirs).allSatisfy { $0 == $1 }
    }

    public func isSubpath<N, OtherValue>(of other: InductiveKeyPath<Root, N, OtherValue>) -> Bool {
        other.isSuperpath(of: self)
    }

    public static func >= <N, OtherValue>(lhs: Self, rhs: InductiveKeyPath<Root, N, OtherValue>) -> Bool {
        lhs.isSuperpath(of: rhs)
    }

    public static func <= <N, OtherValue>(lhs: Self, rhs: InductiveKeyPath<Root, N, OtherValue>) -> Bool {
        lhs.isSubpath(of: rhs)
    }

    public static func > <N, OtherValue>(lhs: Self, rhs: InductiveKeyPath<Root, N, OtherValue>) -> Bool {
        lhs.isSuperpath(of: rhs) && !rhs.isSuperpath(of: lhs)
    }

    public static func < <N, OtherValue>(lhs: Self, rhs: InductiveKeyPath<Root, N, OtherValue>) -> Bool {
        lhs.isSubpath(of: rhs) && !rhs.isSubpath(of: lhs)
    }
}

@_spi(Internals)
public protocol _InductiveKeyPathComponents {
    var componentKeyPaths: [AnyKeyPath] { get }
}

// Conformance declaration — SPI-gated so external modules can downcast to
// `any _InductiveKeyPathComponents` when they import with the SPI token.
@_spi(Internals)
extension InductiveKeyPath: _InductiveKeyPathComponents {
    /// The flat sequence of single-hop key paths that make up this path.
    ///
    /// The identity path (`#inductive(\Root.self)`) yields an empty sequence,
    /// making it the maximum element under the superpath partial order.
    public var componentKeyPaths: [AnyKeyPath] {
        switch self {
        case .leaf(let kp):
            // \Root.self is the root anchor: zero hops, prefix of every path from Root.
            if let kpRR = kp as? KeyPath<Root, Root> {
                let identity: KeyPath<Root, Root> = \.self
                if kpRR == identity { return [] }
            }
            return [kp]
        case .branch(let kp, let child):
            let childComponents = (child as? any _InductiveKeyPathComponents)?.componentKeyPaths
                ?? [child.keyPath]
            // Cut-eliminate identity hops in branch position (Next == Root means kp is \.self).
            if let kpSelf = kp as? KeyPath<Root, Root> {
                let identity: KeyPath<Root, Root> = \.self
                if kpSelf == identity { return childComponents }
            }
            return [kp] + childComponents
        }
    }
}
