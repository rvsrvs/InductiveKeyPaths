//
//  MixedPathAlgebra.swift
//  InductiveKeyPath
//
//  Created by Van Simmons on 7/12/26.
//

import KeyPathAlgebra

infix operator >=~?: ComparisonPrecedence
infix operator <=~?: ComparisonPrecedence
infix operator >~?: ComparisonPrecedence
infix operator <~?: ComparisonPrecedence
infix operator ~=?: ComparisonPrecedence

// MARK: - Mixed-path comparison operators

/// Returns the structural relationship between two optic paths of any mix of lens and prism steps.
public func classifyMixed<L: OpticPathTypes, R: OpticPathTypes>(
    _: L.Type, _: R.Type
) -> KeyPathRelationship where L.Root == R.Root {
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

/// True when L's component sequence is a prefix of R's across any mix of lens and prism steps.
public func >=~? <L: OpticPathTypes, R: OpticPathTypes>(
    lhs: L.Type, rhs: R.Type
) -> Bool where L.Root == R.Root {
    let rel = classifyMixed(lhs, rhs)
    return rel == .superpath || rel == .equal
}

public func <=~? <L: OpticPathTypes, R: OpticPathTypes>(
    lhs: L.Type, rhs: R.Type
) -> Bool where L.Root == R.Root {
    let rel = classifyMixed(lhs, rhs)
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

/// Extensional equality: same component sequence regardless of lens/prism step origin.
public func ~=? <L: OpticPathTypes, R: OpticPathTypes>(
    lhs: L.Type, rhs: R.Type
) -> Bool where L.Root == R.Root {
    classifyMixed(lhs, rhs) == .equal
}
