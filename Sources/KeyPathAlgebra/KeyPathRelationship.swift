// MARK: - KeyPathRelationship

/// The four possible relationships between two InductiveKeyPaths that share a Root.
public enum KeyPathRelationship: CustomStringConvertible {
    case superpath   // lhs components are a prefix of rhs components (lhs is an ancestor)
    case subpath     // rhs components are a prefix of lhs components (lhs is a descendant)
    case equal       // both encode the same cut-eliminated morphism
    case unrelated   // neither is a prefix of the other

    public var description: String {
        switch self {
        case .superpath:  return "superpath (ancestor)"
        case .subpath:    return "subpath (descendant)"
        case .equal:      return "equal (same morphism)"
        case .unrelated:  return "unrelated"
        }
    }
}

// MARK: - classify

/// Classifies how two InductiveKeyPaths from the same Root relate to each other.
///
/// Uses `isSuperpath` symmetrically: if each is a superpath of the other they
/// encode the same morphism; if only lhs is a superpath, lhs is the ancestor;
/// if only rhs is, lhs is the descendant; if neither, they are unrelated.
///
/// Works for any pair sharing a Root — Next and Value types may differ.
public func classify<R, N1, V1, N2, V2>(
    _ lhs: InductiveKeyPath<R, N1, V1>,
    _ rhs: InductiveKeyPath<R, N2, V2>
) -> KeyPathRelationship {
    let lIsSuper = lhs.isSuperpath(of: rhs)
    let rIsSuper = rhs.isSuperpath(of: lhs)
    switch (lIsSuper, rIsSuper) {
    case (true,  true):  return .equal
    case (true,  false): return .superpath
    case (false, true):  return .subpath
    case (false, false): return .unrelated
    }
}
