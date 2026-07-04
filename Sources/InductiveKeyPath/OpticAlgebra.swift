//
//  OpticAlgebra.swift
//  InductiveKeyPath
//
//  Created by Van Simmons on 7/4/26.
//

// MARK: - Adjacent-hop check (zero type erasure)

extension OpticPathTypes {
    /// Returns true iff Self is the immediate parent of Child.
    /// The `Child.Predecessor == Value` constraint is the compile-time proof;
    /// calling this with a non-adjacent Child is a compile error, not a runtime false.
    public static func isImmediateParent<Child: OpticPathTypes>(
        of child: Child.Type = Child.self
    ) -> Bool where Child.Predecessor == Value {
        return true
    }
}

// MARK: - Transitive algebra on LensTypes (metatype overloads)

/// True when L's component sequence is a prefix of R's (L is an ancestor of R).
public func >=~ <L: LensTypes, R: LensTypes>(
    lhs: L.Type = L.self, rhs: R.Type = R.self
) -> Bool where L.Root == R.Root {
    let lc = L.components, rc = R.components
    guard lc.count <= rc.count else { return false }
    return zip(lc, rc).allSatisfy { $0 == $1 }
}

public func <=~ <L: LensTypes, R: LensTypes>(
    lhs: L.Type = L.self, rhs: R.Type = R.self
) -> Bool where L.Root == R.Root { rhs >=~ lhs }

public func >~ <L: LensTypes, R: LensTypes>(
    lhs: L.Type = L.self, rhs: R.Type = R.self
) -> Bool where L.Root == R.Root { (lhs >=~ rhs) && !(rhs >=~ lhs) }

public func <~ <L: LensTypes, R: LensTypes>(
    lhs: L.Type = L.self, rhs: R.Type = R.self
) -> Bool where L.Root == R.Root { rhs >~ lhs }

/// Extensional equality: same component sequence regardless of Swift type.
public func ~= <L: LensTypes, R: LensTypes>(
    lhs: L.Type = L.self, rhs: R.Type = R.self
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
    case (true,  true):  return .equal
    case (true,  false): return .superpath
    case (false, true):  return .subpath
    default:             return .unrelated
    }
}

// MARK: - Instance-based convenience overloads (forward to metatype primaries)

public func >=~ <L: LensTypes, R: LensTypes>(lhs: L, rhs: R) -> Bool
    where L.Root == R.Root { type(of: lhs) >=~ type(of: rhs) }

public func <=~ <L: LensTypes, R: LensTypes>(lhs: L, rhs: R) -> Bool
    where L.Root == R.Root { type(of: lhs) <=~ type(of: rhs) }

public func >~ <L: LensTypes, R: LensTypes>(lhs: L, rhs: R) -> Bool
    where L.Root == R.Root { type(of: lhs) >~ type(of: rhs) }

public func <~ <L: LensTypes, R: LensTypes>(lhs: L, rhs: R) -> Bool
    where L.Root == R.Root { type(of: lhs) <~ type(of: rhs) }

public func ~= <L: LensTypes, R: LensTypes>(lhs: L, rhs: R) -> Bool
    where L.Root == R.Root { type(of: lhs) ~= type(of: rhs) }
