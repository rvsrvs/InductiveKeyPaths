public extension String {
    /// Converts the string to UpperCamelCase, handling underscore-separated words.
    var upperCamelCased: String {
        guard !isEmpty else { return self }
        if contains("_") {
            return split(separator: "_")
                .map { $0.prefix(1).uppercased() + $0.dropFirst() }
                .joined()
        }
        return prefix(1).uppercased() + dropFirst()
    }

    /// Returns a short generated variable name (`a`, `b`, …, `_v8`, …) for tuple-pattern bindings.
    static func tupleVar(at index: Int) -> String {
        let letters = ["a", "b", "c", "d", "e", "f", "g", "h"]
        return index < letters.count ? letters[index] : "_v\(index)"
    }
}
