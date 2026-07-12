import TypeFamilies

// MARK: - InductiveCasePathElement

public protocol InductiveCasePathElement<Root, Value>: Sendable {
    associatedtype Root
    associatedtype Value
    func isEqual(to other: any InductiveCasePathElement<Root, Value>) -> Bool
}

// MARK: - InductiveCasePath

public enum InductiveCasePath<Root, Next, Value>: @unchecked Sendable, InductiveTypes {
    case leaf(CaseKeyPath<Root, Value>)
    case branch(
        caseKeyPath: CaseKeyPath<Root, Next>,
        child: any InductiveCasePathElement<Next, Value>
    )
}

// MARK: - Leaf initializer

public extension InductiveCasePath where Next == Never {
    init(caseKeyPath: CaseKeyPath<Root, Value>) {
        self = .leaf(caseKeyPath)
    }
}

// MARK: - InductiveCasePathElement conformance

extension InductiveCasePath: InductiveCasePathElement {
    public func isEqual(to other: any InductiveCasePathElement<Root, Value>) -> Bool {
        guard let other = other as? Self else { return false }
        return self == other
    }
}
