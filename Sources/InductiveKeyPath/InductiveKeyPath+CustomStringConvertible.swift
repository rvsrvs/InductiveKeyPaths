// MARK: - CustomStringConvertible

extension InductiveKeyPathElement {
    var _inductiveDescription: String {
        guard !componentKeyPaths.isEmpty else { return "\\\(Root.self).self" }
        return "\\\(Root.self).\(componentKeyPaths.joined(separator: "."))"
    }
}

extension InductiveKeyPathLeaf: CustomStringConvertible {
    public var description: String {
        _inductiveDescription
    }
}

extension InductiveKeyPathBranch: CustomStringConvertible {
    public var description: String {
        _inductiveDescription
    }
}
