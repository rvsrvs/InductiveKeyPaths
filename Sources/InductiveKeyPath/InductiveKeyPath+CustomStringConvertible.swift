// MARK: - CustomStringConvertible

extension InductiveKeyPathElement {
    var _inductiveDescription: String {
        guard !componentKeyPaths.isEmpty else { return "\\\(Root.self).self" }
        return "\\\(Root.self).\(componentKeyPaths.joined(separator: "."))"
    }
}

extension InductiveKeyPath: CustomStringConvertible {
    public var description: String {
        _inductiveDescription
    }
}
