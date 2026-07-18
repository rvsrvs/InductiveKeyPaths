import InductiveKeyPath

// MARK: - KeyPathRelationship init

public extension KeyPathRelationship {
    /// Classifies how two InductiveKeyPaths from the same Root relate to each other.
    ///
    /// Uses `isSuperpath` symmetrically: if each is a superpath of the other they
    /// encode the same morphism; if only lhs is a superpath, lhs is the ancestor;
    /// if only rhs is, lhs is the descendant; if neither, they are unrelated.
    ///
    /// Works for any pair sharing a Root — Next and Value types may differ.
    init<R>(
        _ lhs: some InductiveKeyPathElement<R, some Any>,
        _ rhs: some InductiveKeyPathElement<R, some Any>
    ) {
        let lIsSuper = lhs.isSuperpath(of: rhs)
        let rIsSuper = rhs.isSuperpath(of: lhs)
        switch (lIsSuper, rIsSuper) {
            case (true, true): self = .equal
            case (true, false): self = .superpath
            case (false, true): self = .subpath
            case (false, false): self = .unrelated
        }
    }
}
