// MARK: - componentKeyPaths algebra on InductiveCasePathElement

// The [String]-based algebra here is incompatible with Embedded Swift (Array and String
// heap-allocate), so the whole extension is gated `#if !EMBEDDED_SWIFT` (Plan
// `2026-07-28-existential-free-zero-heap-gadt-specification-erased-walk`, D3). The embedded path uses
// the structural peel recursion (_firstComponent, _dropFirstThen, _checkPrefix) in
// `InductiveCasePath+PeelAlgebra.swift` instead.

#if !EMBEDDED_SWIFT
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
#endif
