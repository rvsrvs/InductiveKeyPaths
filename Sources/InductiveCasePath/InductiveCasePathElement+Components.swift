// MARK: - componentKeyPaths algebra on InductiveCasePathElement

// Note: the [String]-based algebra used here is incompatible with Embedded Swift targets
// (Array and String heap-allocate). A future plan will replace it with structural recursion
// (_firstComponent, _dropFirstThen, _checkPrefix) per GeneralizedAlgebraicDataTypes.md Part III.

public extension InductiveCasePathElement {
    func isSuperpath(of other: some InductiveCasePathElement<Root, some Any>) -> Bool {
        let lc = componentKeyPaths, rc = other.componentKeyPaths
        guard lc.count <= rc.count else { return false }
        return zip(lc, rc).allSatisfy { $0 == $1 }
    }

    func isSubpath(of other: some InductiveCasePathElement<Root, some Any>) -> Bool {
        other.isSuperpath(of: self)
    }

    static func ~=(lhs: Self, rhs: some InductiveCasePathElement<Root, Value>) -> Bool {
        lhs.componentKeyPaths == rhs.componentKeyPaths
    }
}
