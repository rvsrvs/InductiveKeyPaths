//
//  MixedPathAlgebra.swift
//  InductiveKeyPath
//
//  Created by Van Simmons on 7/12/26.
//

infix operator >=~?: ComparisonPrecedence
infix operator <=~?: ComparisonPrecedence
infix operator >~?: ComparisonPrecedence
infix operator <~?: ComparisonPrecedence
infix operator ~=?: ComparisonPrecedence

// MARK: - Mixed-path comparison operators

// Returns nil when the comparison cannot be determined; the guard let in each
// operator is forward-compatible scaffolding for future relaxation of the
// root-type constraint when AffineTypes is introduced in Plan 3.

public func classifyMixed<L: OpticPathTypes, R: OpticPathTypes>(
    _: L.Type, _: R.Type
) -> KeyPathRelationship? where L.Root == R.Root {
    let lc = L.components
    let rc = R.components
    if lc == rc {
        return .equal
    }
    if lc.count < rc.count, zip(lc, rc).allSatisfy({ $0 == $1 }) {
        return .superpath
    }
    if rc.count < lc.count, zip(rc, lc).allSatisfy({ $0 == $1 }) {
        return .subpath
    }
    return .unrelated
}

public func >=~? <L: OpticPathTypes, R: OpticPathTypes>(
    lhs: L.Type, rhs: R.Type
) -> Bool where L.Root == R.Root {
    guard let rel = classifyMixed(lhs, rhs) else { return false }
    return rel == .superpath || rel == .equal
}

public func <=~? <L: OpticPathTypes, R: OpticPathTypes>(
    lhs: L.Type, rhs: R.Type
) -> Bool where L.Root == R.Root {
    guard let rel = classifyMixed(lhs, rhs) else { return false }
    return rel == .subpath || rel == .equal
}

public func >~? <L: OpticPathTypes, R: OpticPathTypes>(
    lhs: L.Type, rhs: R.Type
) -> Bool where L.Root == R.Root {
    classifyMixed(lhs, rhs) == .superpath
}

public func <~? <L: OpticPathTypes, R: OpticPathTypes>(
    lhs: L.Type, rhs: R.Type
) -> Bool where L.Root == R.Root {
    classifyMixed(lhs, rhs) == .subpath
}

public func ~=? <L: OpticPathTypes, R: OpticPathTypes>(
    lhs: L.Type, rhs: R.Type
) -> Bool where L.Root == R.Root {
    classifyMixed(lhs, rhs) == .equal
}
