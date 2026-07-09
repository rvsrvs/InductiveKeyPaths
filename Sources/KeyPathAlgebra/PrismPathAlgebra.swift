//
//  PrismPathAlgebra.swift
//  InductiveKeyPath
//
//  Created by Van Simmons on 7/9/26.
//

// MARK: - Transitive algebra on PrismTypes (metatype overloads)

/// True when L's component sequence is a prefix of R's (L is an ancestor of R).
public func >=~ <L: PrismTypes, R: PrismTypes>(
    _: L.Type = L.self, _: R.Type = R.self
) -> Bool where L.Root == R.Root {
    let lc = L.components, rc = R.components
    guard lc.count <= rc.count else { return false }
    return zip(lc, rc).allSatisfy { $0 == $1 }
}

public func <=~ <L: PrismTypes, R: PrismTypes>(
    lhs: L.Type = L.self, rhs: R.Type = R.self
) -> Bool where L.Root == R.Root {
    rhs >=~ lhs
}

public func >~ <L: PrismTypes, R: PrismTypes>(
    lhs: L.Type = L.self, rhs: R.Type = R.self
) -> Bool where L.Root == R.Root {
    (lhs >=~ rhs) && !(rhs >=~ lhs)
}

public func <~ <L: PrismTypes, R: PrismTypes>(
    lhs: L.Type = L.self, rhs: R.Type = R.self
) -> Bool where L.Root == R.Root {
    rhs >~ lhs
}

/// Extensional equality: same component sequence.
public func ~= <L: PrismTypes, R: PrismTypes>(
    _: L.Type = L.self, _: R.Type = R.self
) -> Bool where L.Root == R.Root {
    let lc = L.components, rc = R.components
    return lc.count == rc.count && zip(lc, rc).allSatisfy { $0 == $1 }
}

/// Returns the structural relationship between two pure-prism paths.
public func classify<L: PrismTypes, R: PrismTypes>(
    _ lhs: L.Type = L.self, _ rhs: R.Type = R.self
) -> KeyPathRelationship where L.Root == R.Root {
    switch (lhs >=~ rhs, rhs >=~ lhs) {
        case (true, true): .equal
        case (true, false): .superpath
        case (false, true): .subpath
        default: .unrelated
    }
}

// MARK: - Instance-based convenience overloads

public func >=~ <L: PrismTypes, R: PrismTypes>(lhs: L, rhs: R) -> Bool
    where L.Root == R.Root
{
    type(of: lhs) >=~ type(of: rhs)
}

public func <=~ <L: PrismTypes, R: PrismTypes>(lhs: L, rhs: R) -> Bool
    where L.Root == R.Root
{
    type(of: lhs) <=~ type(of: rhs)
}

public func >~ <L: PrismTypes, R: PrismTypes>(lhs: L, rhs: R) -> Bool
    where L.Root == R.Root
{
    type(of: lhs) >~ type(of: rhs)
}

public func <~ <L: PrismTypes, R: PrismTypes>(lhs: L, rhs: R) -> Bool
    where L.Root == R.Root
{
    type(of: lhs) <~ type(of: rhs)
}

public func ~= <L: PrismTypes, R: PrismTypes>(lhs: L, rhs: R) -> Bool
    where L.Root == R.Root
{
    type(of: lhs) ~= type(of: rhs)
}

// MARK: - Mixed-path algebra (Plan 2)

//
// Operators for paths crossing LensTypes and PrismTypes steps will be added in
// Plan 2 as: >=~?, <=~?, >~?, <~? returning Bool?. They are NOT added here to
// avoid overload ambiguity before the full mixed-path type is defined.
