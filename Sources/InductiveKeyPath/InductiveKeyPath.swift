import TypeFamilies

public protocol InductiveKeyPathElement<
    Root,
    Value
>: Sendable, Hashable, Equatable {
    associatedtype Root
    associatedtype Value

    var keyPath: KeyPath<Root, Value> { get }
    var componentKeyPaths: [String] { get }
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

    public var componentKeyPaths: [String] {
        []
    }
}
