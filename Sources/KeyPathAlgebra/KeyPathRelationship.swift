import InductiveKeyPath

// MARK: - classify

/// Classifies how two InductiveKeyPaths from the same Root relate to each other.
///
/// Uses `isSuperpath` symmetrically: if each is a superpath of the other they
/// encode the same morphism; if only lhs is a superpath, lhs is the ancestor;
/// if only rhs is, lhs is the descendant; if neither, they are unrelated.
///
/// Works for any pair sharing a Root — Next and Value types may differ.
public func classify<R>(
    _ lhs: some InductiveKeyPathElement<R, some Any>,
    _ rhs: some InductiveKeyPathElement<R, some Any>
) -> KeyPathRelationship {
    let lIsSuper = lhs.isSuperpath(of: rhs)
    let rIsSuper = rhs.isSuperpath(of: lhs)
    switch (lIsSuper, rIsSuper) {
        case (true, true): return .equal
        case (true, false): return .superpath
        case (false, true): return .subpath
        case (false, false): return .unrelated
    }
}
