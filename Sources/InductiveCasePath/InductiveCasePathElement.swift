import TypeFamilies

// MARK: - InductiveCasePathElement

/// Base protocol for GADT-style case-path constructors.
///
/// Both concrete constructors (`InductiveCasePath.Leaf` and `InductiveCasePath.Branch`)
/// and the type-erased wrapper (`AnyInductiveCasePath`) conform to this protocol.
/// Equality is heterogeneous: `isEqual(to:)` permits cross-constructor comparison.
public protocol InductiveCasePathElement<Root, Value> {
    associatedtype Root
    associatedtype Value
    associatedtype First

    var componentKeyPaths: [String] { get }

    func isEqual(to other: any InductiveCasePathElement<Root, Value>) -> Bool

    func preview(_ root: Root) -> Value?

    func review(_ value: Value) -> Root
}
