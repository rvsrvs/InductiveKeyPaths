import TypeFamilies

// MARK: - InductiveCasePathElement

/// Base protocol for a sum-type inductive case path from `Root` to `Value`.
///
/// Conforming types represent a morphism in the free Kleisli category — a partial
/// function built from one or more composable enum case projections. Extraction
/// may return `nil` when the enum is in a different case.
public protocol InductiveCasePathElement<Root, Value>: Sendable {
    associatedtype Root
    associatedtype Value
    associatedtype First
    /// Case names extracted from Swift syntax at macro expansion time,
    /// in root-to-value order. Identity hops are cut-eliminated.
    var componentKeyPaths: [String] { get }
    func isEqual(to other: any InductiveCasePathElement<Root, Value>) -> Bool
    /// Attempts to extract a `Value` from `root`, returning `nil` if the enum is in a different case.
    func preview(_ root: Root) -> Value?
    /// Embeds `value` into the `Root` enum by constructing the matching case.
    func review(_ value: Value) -> Root
}

public extension InductiveCasePathElement {
    var componentKeyPaths: [String] {
        []
    }
}

// MARK: - InductiveCasePath

/// A type-safe, inductively-defined case path from `Root` to `Value` through an
/// intermediate type `Next`.
///
/// `InductiveCasePath` is the sum-type parallel to `InductiveKeyPath`: each hop is a
/// `CasePath<Root, Next>` (a partial function) rather than a `KeyPath<Root, Next>`.
/// Extraction may return `nil` when the enum is in a different case. The type models
/// a morphism in the free Kleisli category of `Optional`.
///
/// - Note: `CasePath` stored properties do not conform to `Sendable`, so this type is
///   marked `@unchecked Sendable`. Concurrency safety is guaranteed by the immutability
///   of `CasePath` values once constructed.
// swiftlint:disable:next no_unchecked_sendable
public enum InductiveCasePath<Root, Next, Value>: @unchecked Sendable, InductiveTypes {
    case leaf(CasePath<Root, Value>, name: String)
    case branch(
        casePath: CasePath<Root, Next>,
        name: String,
        child: any InductiveCasePathElement<Next, Value>
    )
}

// MARK: - Leaf initializer

public extension InductiveCasePath where Next == Never {
    /// Creates a single-hop leaf case path.
    ///
    /// - Parameters:
    ///   - casePath: The case path from `Root` to `Value`.
    ///   - name: The case name; must match the enum case referenced by `casePath`.
    init(casePath: CasePath<Root, Value>, name: String) {
        self = .leaf(casePath, name: name)
    }
}

// MARK: - Composing initializers

public extension InductiveCasePath {
    typealias Leaf = InductiveCasePath<Next, Never, Value>
    init(
        _ cp1: CasePath<Root, Next>,
        name headName: String,
        _ cp2: CasePath<Next, Value>,
        name tailName: String
    ) {
        self = .branch(casePath: cp1, name: headName, child: Leaf(casePath: cp2, name: tailName))
    }

    init(
        _ cp1: CasePath<Root, Next>,
        name headName: String,
        _ tail: InductiveCasePath<Next, some Any, Value>
    ) {
        self = .branch(casePath: cp1, name: headName, child: tail)
    }
}

// MARK: - InductiveCasePathElement conformance

extension InductiveCasePath: InductiveCasePathElement {
    public typealias First = Next

    public func isEqual(to other: any InductiveCasePathElement<Root, Value>) -> Bool {
        guard let other = other as? Self else { return false }
        return self == other
    }

    public func preview(_ root: Root) -> Value? {
        switch self {
            case let .leaf(ck, _):
                return Case<Value>(ck)._extract(from: root)
            case let .branch(ck, _, child):
                guard let next = Case<Next>(ck)._extract(from: root) else { return nil }
                return child.preview(next)
        }
    }

    public func review(_ value: Value) -> Root {
        switch self {
            case let .leaf(ck, _):
                // swiftlint:disable:next force_cast
                return Case<Value>(ck)._embed(value) as! Root
            case let .branch(ck, _, child):
                let next = child.review(value)
                // swiftlint:disable:next force_cast
                return Case<Next>(ck)._embed(next) as! Root
        }
    }
}
