import TypeFamilies

// MARK: - InductiveKeyPathElement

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
