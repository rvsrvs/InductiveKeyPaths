import TypeFamilies

// MARK: - InductiveCasePathElement

public protocol InductiveCasePathElement<Root, Value>: Sendable {
    associatedtype Root
    associatedtype Value
    func isEqual(to other: any InductiveCasePathElement<Root, Value>) -> Bool
    func preview(_ root: Root) -> Value?
    func review(_ value: Value) -> Root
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

    public func preview(_ root: Root) -> Value? {
        switch self {
            case let .leaf(ck):
                return Case<Value>(ck)._extract(from: root)
            case let .branch(ck, child):
                guard let next = Case<Next>(ck)._extract(from: root) else { return nil }
                return child.preview(next)
        }
    }

    public func review(_ value: Value) -> Root {
        switch self {
            case let .leaf(ck):
                // swiftlint:disable:next force_cast
                return Case<Value>(ck)._embed(value) as! Root
            case let .branch(ck, child):
                let next = child.review(value)
                // swiftlint:disable:next force_cast
                return Case<Next>(ck)._embed(next) as! Root
        }
    }
}
