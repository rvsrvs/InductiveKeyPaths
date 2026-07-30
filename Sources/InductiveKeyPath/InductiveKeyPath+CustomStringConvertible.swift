// MARK: - CustomStringConvertible

// The `\Root.path` rendering rides the `[String]` `componentKeyPaths` normal form, so it is gated
// `#if !EMBEDDED_SWIFT` (Plan
// `2026-07-28-existential-free-zero-heap-gadt-specification-erased-walk`, D3): `String` interpolation
// and `joined` heap-allocate.

#if !EMBEDDED_SWIFT
    extension InductiveKeyPathElement {
        var _inductiveDescription: String {
            guard !componentKeyPaths.isEmpty else { return "\\\(Root.self).self" }
            return "\\\(Root.self).\(componentKeyPaths.joined(separator: "."))"
        }
    }

    extension InductiveKeyPath.Leaf: CustomStringConvertible {
        public var description: String {
            _inductiveDescription
        }
    }

    extension InductiveKeyPath.Branch: CustomStringConvertible {
        public var description: String {
            _inductiveDescription
        }
    }
#endif
