// MARK: - CustomStringConvertible

extension InductiveKeyPathElement {
    var _inductiveDescription: String {
        let components = componentKeyPaths
        guard let first = components.first else {
            // Identity path: componentKeyPaths is empty for \.self
            return "\\\(Root.self).self"
        }
        var result = first.debugDescription // e.g. \GrandParent.parent1
        for component in components.dropFirst() {
            let desc = component.debugDescription // e.g. \Parent1.base1
            if let dot = desc.firstIndex(of: ".") {
                result += desc[dot...] // append .base1
            }
        }
        return result
    }
}

extension InductiveKeyPath: CustomStringConvertible {
    public var description: String {
        _inductiveDescription
    }
}
