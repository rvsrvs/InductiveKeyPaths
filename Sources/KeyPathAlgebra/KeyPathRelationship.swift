import InductiveKeyPath
import TypeFamilies

// MARK: - KeyPathRelationship init

public extension KeyPathRelationship {
    /// Classifies how two optic paths from the same Root relate to each other.
    ///
    /// Uses `isSuperpath` symmetrically: if each is a superpath of the other they
    /// encode the same morphism; if only lhs is a superpath, lhs is the ancestor;
    /// if only rhs is, lhs is the descendant; if neither, they are unrelated.
    ///
    /// Defined over ``ComponentPathReflecting`` (Plan 3 D4), so it works for any pair sharing a Root
    /// across the read-only and writable key-path families — Next and Value types may differ.
    init<R>(
        _ lhs: some ComponentPathReflecting<R, some Any>,
        _ rhs: some ComponentPathReflecting<R, some Any>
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
