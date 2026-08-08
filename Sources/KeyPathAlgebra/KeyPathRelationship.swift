import InductiveKeyPath

// MARK: - KeyPathRelationship init

public extension KeyPathRelationship {
    /// Classifies how two read-only key paths from the same Root relate to each other.
    ///
    /// Uses `isSuperpath` symmetrically: if each is a superpath of the other they
    /// encode the same morphism; if only lhs is a superpath, lhs is the ancestor;
    /// if only rhs is, lhs is the descendant; if neither, they are unrelated.
    init<R>(
        _ lhs: some KeyPathOperations<R, some Any>,
        _ rhs: some KeyPathOperations<R, some Any>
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

    /// Classifies how two writable key paths from the same Root relate to each other.
    ///
    /// Uses `isSuperpath` symmetrically: if each is a superpath of the other they
    /// encode the same morphism; if only lhs is a superpath, lhs is the ancestor;
    /// if only rhs is, lhs is the descendant; if neither, they are unrelated.
    init<R>(
        _ lhs: some WritableKeyPathOperations<R, some Any>,
        _ rhs: some WritableKeyPathOperations<R, some Any>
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

    /// Classifies how a read-only and a writable key path from the same Root relate to each other.
    ///
    /// Uses `isSuperpath` symmetrically via cross-family comparison on shared hop-ID sequences.
    init<R>(
        _ lhs: some KeyPathOperations<R, some Any>,
        _ rhs: some WritableKeyPathOperations<R, some Any>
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

    /// Classifies how a writable and a read-only key path from the same Root relate to each other.
    init<R>(
        _ lhs: some WritableKeyPathOperations<R, some Any>,
        _ rhs: some KeyPathOperations<R, some Any>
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
