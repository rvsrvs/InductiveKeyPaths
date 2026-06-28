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

public enum InductiveKeyPath<Root, Next, Value>: @unchecked Sendable {
    case branch(
        keyPath: KeyPath<Root, Next>,
        child: any InductiveKeyPathElement<Next, Value>
    )
    case leaf(KeyPath<Root, Value>)
}

// MARK: - Initializers
public extension InductiveKeyPath {
    init<NextNext>(
        keyPath: KeyPath<Root, Next>,
        child: InductiveKeyPath<Next, NextNext, Value>
    ) {
        self = .branch(keyPath: keyPath, child: child)
    }
}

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
        let leaf = InductiveKeyPath<Next, Never, Value>(keyPath: kp2)
        self = .branch(keyPath: kp1, child: leaf)
    }

    init<A: Sendable, TailNext: Sendable>(
        _ kp1: KeyPath<Root, Next>,
        _ kp2: KeyPath<Next, A>,
        _ tail: InductiveKeyPath<A, TailNext, Value>
    ) {
        let inner = InductiveKeyPath<Next, A, Value>(keyPath: kp2, child: tail)
        self = .branch(keyPath: kp1, child: inner)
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
    public func hash(into hasher: inout Hasher) {
        switch self {
        case .leaf(let kp):
            hasher.combine(kp)
        case .branch(let kp, let child):
            hasher.combine(kp)
            child.hash(into: &hasher)
        }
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
extension InductiveKeyPath: _InductiveKeyPathComponents {}

extension InductiveKeyPath {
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
            return [kp] + childComponents
        }
    }
}
