import TypeFamilies

public protocol InductiveKeyPathElement<
    Root,
    Value
>: Sendable, Hashable, Equatable {
    associatedtype Root
    associatedtype Value
    associatedtype First

    var keyPath: KeyPath<Root, Value> { get }
    /// Property names extracted from Swift syntax at macro expansion time,
    /// in root-to-value order. Identity hops (`\.self`) are cut-eliminated.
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
// swiftlint:disable:next no_unchecked_sendable
public enum InductiveKeyPath<Root, Next, Value>: @unchecked Sendable, InductiveTypes {
    case branch(
        keyPath: KeyPath<Root, Next>,
        name: String,
        child: any InductiveKeyPathElement<Next, Value>
    )
    case leaf(KeyPath<Root, Value>, name: String)
}

// MARK: - Leaf Initializers

public extension InductiveKeyPath where Next == Never {
    /// Creates a single-hop leaf path.
    ///
    /// - Parameters:
    ///   - keyPath: The key path from `Root` to `Value`.
    ///   - name: The property name; must match the property referenced by `keyPath`.
    init(keyPath: KeyPath<Root, Value>, name: String) {
        self = .leaf(keyPath, name: name)
    }
}

// MARK: - Composing initializers

public extension InductiveKeyPath {
    typealias Leaf = InductiveKeyPath<Next, Never, Value>
    init(
        _ kp1: KeyPath<Root, Next>,
        name headName: String,
        _ kp2: KeyPath<Next, Value>,
        name tailName: String
    ) {
        self = .branch(keyPath: kp1, name: headName, child: Leaf(keyPath: kp2, name: tailName))
    }

    init(
        _ kp1: KeyPath<Root, Next>,
        name headName: String,
        _ tail: InductiveKeyPath<Next, some Any, Value>
    ) {
        self = .branch(keyPath: kp1, name: headName, child: tail)
    }
}

extension InductiveKeyPath: InductiveKeyPathElement {
    public typealias First = Next

    public var keyPath: KeyPath<Root, Value> {
        switch self {
            case let .leaf(kp, _):
                kp
            case let .branch(kp, _, child):
                kp.appending(path: child.keyPath)
        }
    }

    public var componentKeyPaths: [String] {
        switch self {
            case let .leaf(_, name):
                name == "self" ? [] : [name]
            case let .branch(_, name, child):
                (name == "self" ? [] : [name]) + child.componentKeyPaths
        }
    }
}
