//
//  OpticPathAlgebra.swift
//  InductiveKeyPath
//
//  Created by Van Simmons on 7/4/26.
//

import InductiveKeyPath

// MARK: - Adjacent-hop check (zero type erasure)

public extension OpticPathTypes {
    /// Returns true iff Self is the immediate parent of Child.
    /// The `Child.Predecessor == Value` constraint is the compile-time proof;
    /// calling this with a non-adjacent Child is a compile error, not a runtime false.
    static func isImmediateParent<Child: OpticPathTypes>(
        of _: Child.Type = Child.self
    ) -> Bool where Child.Predecessor == Value {
        true
    }
}

// Note: the [String]-based algebra used here is incompatible with Embedded Swift targets
// (Array and String heap-allocate). A future plan will replace it with structural recursion
// per GeneralizedAlgebraicDataTypes.md Part III.

// MARK: - Transitive algebra on LensTypes (metatype overloads)

/// True when L's component sequence is a prefix of R's (L is an ancestor of R).
public func >=~ <L: LensTypes, R: LensTypes>(
    _: L.Type = L.self, _: R.Type = R.self
) -> Bool where L.Root == R.Root {
    let lc = L.components, rc = R.components
    guard lc.count <= rc.count else { return false }
    return zip(lc, rc).allSatisfy { $0 == $1 }
}

public func <=~ <L: LensTypes, R: LensTypes>(
    lhs: L.Type = L.self, rhs: R.Type = R.self
) -> Bool where L.Root == R.Root {
    rhs >=~ lhs
}

public func >~ <L: LensTypes, R: LensTypes>(
    lhs: L.Type = L.self, rhs: R.Type = R.self
) -> Bool where L.Root == R.Root {
    (lhs >=~ rhs) && !(rhs >=~ lhs)
}

public func <~ <L: LensTypes, R: LensTypes>(
    lhs: L.Type = L.self, rhs: R.Type = R.self
) -> Bool where L.Root == R.Root {
    rhs >~ lhs
}

/// Extensional equality: same component sequence regardless of Swift type.
public func ~= <L: LensTypes, R: LensTypes>(
    _: L.Type = L.self, _: R.Type = R.self
) -> Bool where L.Root == R.Root {
    let lc = L.components, rc = R.components
    return lc.count == rc.count && zip(lc, rc).allSatisfy { $0 == $1 }
}

/// Returns the relationship between two LensTypes paths sharing the same Root.
public func classify<L: LensTypes, R: LensTypes>(
    _ lhs: L.Type = L.self, _ rhs: R.Type = R.self
) -> KeyPathRelationship where L.Root == R.Root {
    let lIsSuper = lhs >=~ rhs
    let rIsSuper = rhs >=~ lhs
    switch (lIsSuper, rIsSuper) {
        case (true, true): return .equal
        case (true, false): return .superpath
        case (false, true): return .subpath
        default: return .unrelated
    }
}

// MARK: - Instance-based convenience overloads (forward to metatype primaries)

public func >=~ <L: LensTypes, R: LensTypes>(lhs: L, rhs: R) -> Bool
    where L.Root == R.Root
{
    type(of: lhs) >=~ type(of: rhs)
}

public func <=~ <L: LensTypes, R: LensTypes>(lhs: L, rhs: R) -> Bool
    where L.Root == R.Root
{
    type(of: lhs) <=~ type(of: rhs)
}

public func >~ <L: LensTypes, R: LensTypes>(lhs: L, rhs: R) -> Bool
    where L.Root == R.Root
{
    type(of: lhs) >~ type(of: rhs)
}

public func <~ <L: LensTypes, R: LensTypes>(lhs: L, rhs: R) -> Bool
    where L.Root == R.Root
{
    type(of: lhs) <~ type(of: rhs)
}

public func ~= <L: LensTypes, R: LensTypes>(lhs: L, rhs: R) -> Bool
    where L.Root == R.Root
{
    type(of: lhs) ~= type(of: rhs)
}

// MARK: - Cross-type algebra (InductiveKeyPathElement ↔ LensTypes)

//
// Both systems reduce to [AnyKeyPath] component sequences; the Root type must match.
// Each operator has two orderings: (IKP value, LensTypes metatype) and the reverse.
// The IKP parameter is constrained to InductiveKeyPathElement so these overloads
// accept both concrete InductiveKeyPath values and opaque `some InductiveKeyPathElement`
// values (e.g. from `#inductive` without a Next annotation).

public func >=~ <Root, L: LensTypes>(
    lhs: some InductiveKeyPathElement<Root, some Any>,
    _: L.Type
) -> Bool where L.Root == Root {
    let lc = lhs.componentKeyPaths, rc = L.components
    guard lc.count <= rc.count else { return false }
    return zip(lc, rc).allSatisfy { $0 == $1 }
}

public func >=~ <Root, L: LensTypes>(
    _: L.Type,
    rhs: some InductiveKeyPathElement<Root, some Any>
) -> Bool where L.Root == Root {
    let lc = L.components, rc = rhs.componentKeyPaths
    guard lc.count <= rc.count else { return false }
    return zip(lc, rc).allSatisfy { $0 == $1 }
}

public func <=~ <Root, L: LensTypes>(
    lhs: some InductiveKeyPathElement<Root, some Any>,
    rhs: L.Type
) -> Bool where L.Root == Root {
    rhs >=~ lhs
}

public func <=~ <Root, L: LensTypes>(
    lhs: L.Type,
    rhs: some InductiveKeyPathElement<Root, some Any>
) -> Bool where L.Root == Root {
    rhs >=~ lhs
}

public func >~ <Root, L: LensTypes>(
    lhs: some InductiveKeyPathElement<Root, some Any>,
    rhs: L.Type
) -> Bool where L.Root == Root {
    (lhs >=~ rhs) && !(rhs >=~ lhs)
}

public func >~ <Root, L: LensTypes>(
    lhs: L.Type,
    rhs: some InductiveKeyPathElement<Root, some Any>
) -> Bool where L.Root == Root {
    (lhs >=~ rhs) && !(rhs >=~ lhs)
}

public func <~ <Root, L: LensTypes>(
    lhs: some InductiveKeyPathElement<Root, some Any>,
    rhs: L.Type
) -> Bool where L.Root == Root {
    (rhs >=~ lhs) && !(lhs >=~ rhs)
}

public func <~ <Root, L: LensTypes>(
    lhs: L.Type,
    rhs: some InductiveKeyPathElement<Root, some Any>
) -> Bool where L.Root == Root {
    (rhs >=~ lhs) && !(lhs >=~ rhs)
}

public func ~= <Root, L: LensTypes>(
    lhs: some InductiveKeyPathElement<Root, some Any>,
    _: L.Type
) -> Bool where L.Root == Root {
    lhs.componentKeyPaths == L.components
}

public func ~= <Root, L: LensTypes>(
    _: L.Type,
    rhs: some InductiveKeyPathElement<Root, some Any>
) -> Bool where L.Root == Root {
    L.components == rhs.componentKeyPaths
}

public func classify<Root, L: LensTypes>(
    _ lhs: some InductiveKeyPathElement<Root, some Any>,
    _ rhs: L.Type
) -> KeyPathRelationship where L.Root == Root {
    let lIsSuper = lhs >=~ rhs
    let rIsSuper = rhs >=~ lhs
    switch (lIsSuper, rIsSuper) {
        case (true, true): return .equal
        case (true, false): return .superpath
        case (false, true): return .subpath
        default: return .unrelated
    }
}

public func classify<Root, L: LensTypes>(
    _ lhs: L.Type,
    _ rhs: some InductiveKeyPathElement<Root, some Any>
) -> KeyPathRelationship where L.Root == Root {
    let lIsSuper = lhs >=~ rhs
    let rIsSuper = rhs >=~ lhs
    switch (lIsSuper, rIsSuper) {
        case (true, true): return .equal
        case (true, false): return .superpath
        case (false, true): return .subpath
        default: return .unrelated
    }
}
