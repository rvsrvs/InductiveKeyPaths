import TypeFamilies

public protocol InductiveKeyPathElement<
    Root,
    Value
>: Sendable, Hashable, Equatable {
    associatedtype Root
    associatedtype Value

    var keyPath: KeyPath<Root, Value> { get }
}

// MARK: - Protocol defaults

public extension InductiveKeyPathElement {
    func isEqual(to other: any InductiveKeyPathElement) -> Bool {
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
public enum InductiveKeyPath<Root, Next, Value>: @unchecked Sendable, InductiveTypes {
    case branch(
        keyPath: KeyPath<Root, Next>,
        child: any InductiveKeyPathElement<Next, Value>
    )
    case leaf(KeyPath<Root, Value>)
}

// MARK: - Leaf Initializers

public extension InductiveKeyPath where Next == Never {
    init(keyPath: KeyPath<Root, Value>) {
        self = .leaf(keyPath)
    }
}

// MARK: - Composing initializers

public extension InductiveKeyPath {
    typealias Leaf = InductiveKeyPath<Next, Never, Value>
    init(
        _ kp1: KeyPath<Root, Next>,
        _ kp2: KeyPath<Next, Value>
    ) {
        self = .branch(keyPath: kp1, child: Leaf(keyPath: kp2))
    }

    init(
        _ kp1: KeyPath<Root, Next>,
        _ tail: InductiveKeyPath<Next, some Any, Value>
    ) {
        self = .branch(keyPath: kp1, child: tail)
    }
}

extension InductiveKeyPath: InductiveKeyPathElement {
    public var keyPath: KeyPath<Root, Value> {
        switch self {
            case let .leaf(kp):
                kp
            case let .branch(kp, child):
                kp.appending(path: child.keyPath)
        }
    }
}

@_spi(Internals)
public protocol _InductiveKeyPathComponents {
    var componentKeyPaths: [AnyKeyPath] { get }
}

/// Conformance declaration — SPI-gated so external modules can downcast to
/// `any _InductiveKeyPathComponents` when they import with the SPI token.
@_spi(Internals)
extension InductiveKeyPath: _InductiveKeyPathComponents {
    /// The flat sequence of single-hop key paths that make up this path.
    ///
    /// The identity path (`#inductive(\Root.self)`) yields an empty sequence,
    /// making it the maximum element under the superpath partial order.
    public var componentKeyPaths: [AnyKeyPath] {
        switch self {
            case let .leaf(kp):
                // \Root.self is the root anchor: zero hops, prefix of every path from Root.
                if let kpRR = kp as? KeyPath<Root, Root> {
                    let identity: KeyPath<Root, Root> = \.self
                    if kpRR == identity {
                        return []
                    }
                }
                return [kp]
            case let .branch(kp, child):
                let childComponents = (child as? any _InductiveKeyPathComponents)?.componentKeyPaths
                    ?? [child.keyPath]
                // Cut-eliminate identity hops in branch position (Next == Root means kp is \.self).
                if let kpSelf = kp as? KeyPath<Root, Root> {
                    let identity: KeyPath<Root, Root> = \.self
                    if kpSelf == identity {
                        return childComponents
                    }
                }
                return [kp] + childComponents
        }
    }
}
