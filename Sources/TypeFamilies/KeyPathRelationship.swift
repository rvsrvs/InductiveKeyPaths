// MARK: - KeyPathRelationship

/// The four possible relationships between two optic paths that share a Root.
public enum KeyPathRelationship: CustomStringConvertible {
    case superpath // lhs components are a prefix of rhs components (lhs is an ancestor)
    case subpath // rhs components are a prefix of lhs components (lhs is a descendant)
    case equal // both encode the same cut-eliminated morphism
    case unrelated // neither is a prefix of the other

    public var description: String {
        switch self {
            case .superpath: "superpath (ancestor)"
            case .subpath: "subpath (descendant)"
            case .equal: "equal (same morphism)"
            case .unrelated: "unrelated"
        }
    }
}
