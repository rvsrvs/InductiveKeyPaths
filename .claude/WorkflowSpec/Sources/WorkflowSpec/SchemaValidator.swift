import Foundation

/// A validator for the subset of JSON Schema that `.claude/schemas/workflow.json` uses.
///
/// The subset is deliberate, not a shortcut: §5.1 approves exactly one SwiftPM dependency (Yams),
/// so a general schema library is out, and the schema is ours — it only ever uses what is
/// implemented here. Anything the schema uses that this validator does not understand is reported
/// as a diagnostic rather than silently ignored, so the two cannot drift apart unnoticed.
public struct SchemaValidator: Sendable {
    private let root: JSONValue

    private static let supportedKeywords: Set = [
        "$schema", "$id", "$ref", "$defs", "title", "description",
        "type", "required", "properties", "additionalProperties", "items",
        "enum", "const", "pattern", "minLength", "minItems", "minProperties",
        "allOf", "anyOf", "oneOf", "not", "if", "then", "else",
    ]

    public init(schema: JSONValue) {
        root = schema
    }

    public init(schemaAt url: URL) throws {
        try self.init(schema: JSONValue.decode(jsonData: Data(contentsOf: url)))
    }

    public func validate(_ instance: JSONValue) -> [Diagnostic] {
        check(instance, against: root, at: "")
    }

    // MARK: - The walk

    private func check(_ instance: JSONValue, against schema: JSONValue, at path: String) -> [Diagnostic] {
        guard case let .object(keywords) = schema else {
            // A boolean schema; `true` accepts anything, and the workflow schema never writes `false`.
            return []
        }
        if let reference = keywords["$ref"] {
            guard case let .string(pointer) = reference, let target = resolve(pointer: pointer) else {
                return [fail(path, "unresolvable $ref in the schema")]
            }
            return check(instance, against: target, at: path)
        }

        var diagnostics: [Diagnostic] = []
        for keyword in keywords.keys where !Self.supportedKeywords.contains(keyword) {
            diagnostics.append(fail(path, "schema keyword '\(keyword)' is not implemented by this validator"))
        }
        diagnostics += checkType(instance, keywords, path)
        diagnostics += checkValueConstraints(instance, keywords, path)
        diagnostics += checkObject(instance, keywords, path)
        diagnostics += checkArray(instance, keywords, path)
        diagnostics += checkCombinators(instance, keywords, path)
        return diagnostics
    }

    private func checkType(_ instance: JSONValue, _ keywords: [String: JSONValue], _ path: String) -> [Diagnostic] {
        guard let declared = keywords["type"] else { return [] }
        let names: [String]
        switch declared {
            case let .string(name): names = [name]
            case let .array(values): names = values.compactMap {
                    if case let .string(n) = $0 {
                        n
                    } else {
                        nil
                    }
                }
            default: return [fail(path, "schema 'type' must be a string or an array of strings")]
        }
        guard names.contains(where: instance.matches(type:)) else {
            return [fail(path, "expected \(names.joined(separator: " or ")), found \(instance.typeName)")]
        }
        return []
    }

    private func checkValueConstraints(
        _ instance: JSONValue, _ keywords: [String: JSONValue], _ path: String
    ) -> [Diagnostic] {
        var diagnostics: [Diagnostic] = []
        if case let .array(allowed)? = keywords["enum"], !allowed.contains(instance) {
            diagnostics.append(fail(path, "value is not one of \(describe(allowed))"))
        }
        if let expected = keywords["const"], instance != expected {
            diagnostics.append(fail(path, "value must be \(describe([expected]))"))
        }
        if case let .string(text) = instance {
            if case let .string(pattern)? = keywords["pattern"], !matches(text, pattern) {
                diagnostics.append(fail(path, "'\(text)' does not match \(pattern)"))
            }
            if case let .number(minimum)? = keywords["minLength"], Double(text.count) < minimum {
                diagnostics.append(fail(path, "string is shorter than the required \(Int(minimum)) characters"))
            }
        }
        return diagnostics
    }

    private func checkObject(
        _ instance: JSONValue, _ keywords: [String: JSONValue], _ path: String
    ) -> [Diagnostic] {
        guard case let .object(members) = instance else { return [] }
        var diagnostics: [Diagnostic] = []
        if case let .array(names)? = keywords["required"] {
            for case let .string(name) in names where members[name] == nil {
                diagnostics.append(fail(path, "missing required key '\(name)'"))
            }
        }
        if case let .number(minimum)? = keywords["minProperties"], Double(members.count) < minimum {
            diagnostics.append(fail(path, "expected at least \(Int(minimum)) key(s), found \(members.count)"))
        }
        for (name, value) in members.sorted(by: { $0.key < $1.key }) {
            diagnostics += checkMember(name: name, value: value, keywords, path)
        }
        return diagnostics
    }

    private func checkMember(
        name: String, value: JSONValue, _ keywords: [String: JSONValue], _ path: String
    ) -> [Diagnostic] {
        var declared: [String: JSONValue] = [:]
        if case let .object(properties)? = keywords["properties"] {
            declared = properties
        }
        if let subschema = declared[name] {
            return check(value, against: subschema, at: "\(path)/\(name)")
        }
        guard let additional = keywords["additionalProperties"] else { return [] }
        if case .bool(false) = additional {
            return [fail(path, "key '\(name)' is not permitted here")]
        }
        return check(value, against: additional, at: "\(path)/\(name)")
    }

    private func checkArray(
        _ instance: JSONValue, _ keywords: [String: JSONValue], _ path: String
    ) -> [Diagnostic] {
        guard case let .array(elements) = instance else { return [] }
        var diagnostics: [Diagnostic] = []
        if case let .number(minimum)? = keywords["minItems"], Double(elements.count) < minimum {
            diagnostics.append(fail(path, "expected at least \(Int(minimum)) item(s), found \(elements.count)"))
        }
        if let subschema = keywords["items"] {
            for (index, element) in elements.enumerated() {
                diagnostics += check(element, against: subschema, at: "\(path)/\(index)")
            }
        }
        return diagnostics
    }

    private func checkCombinators(
        _ instance: JSONValue, _ keywords: [String: JSONValue], _ path: String
    ) -> [Diagnostic] {
        var diagnostics: [Diagnostic] = []
        if case let .array(branches)? = keywords["allOf"] {
            for branch in branches {
                diagnostics += check(instance, against: branch, at: path)
            }
        }
        if case let .array(branches)? = keywords["anyOf"],
           !branches.contains(where: { check(instance, against: $0, at: path).isEmpty })
        {
            diagnostics.append(fail(path, "value satisfies none of the anyOf branches"))
        }
        if case let .array(branches)? = keywords["oneOf"] {
            let satisfied = branches.filter { check(instance, against: $0, at: path).isEmpty }.count
            if satisfied != 1 {
                diagnostics.append(fail(path, "value satisfies \(satisfied) oneOf branches, expected exactly 1"))
            }
        }
        diagnostics += checkConditionals(instance, keywords, path)
        return diagnostics
    }

    /// `not` and the `if`/`then`/`else` triple. The schema uses `if`/`then` on `kind` to give each
    /// primitive its own required-field set without an unreadable `oneOf`.
    private func checkConditionals(
        _ instance: JSONValue, _ keywords: [String: JSONValue], _ path: String
    ) -> [Diagnostic] {
        var diagnostics: [Diagnostic] = []
        if let negated = keywords["not"], check(instance, against: negated, at: path).isEmpty {
            diagnostics.append(fail(path, "value matches a schema it must not match"))
        }
        if let condition = keywords["if"] {
            let taken = check(instance, against: condition, at: path).isEmpty ? "then" : "else"
            if let consequent = keywords[taken] {
                diagnostics += check(instance, against: consequent, at: path)
            }
        }
        return diagnostics
    }

    // MARK: - Helpers

    private func resolve(pointer: String) -> JSONValue? {
        guard pointer.hasPrefix("#/") else { return nil }
        var current = root
        for rawToken in pointer.dropFirst(2).split(separator: "/") {
            let token = rawToken.replacingOccurrences(of: "~1", with: "/")
                .replacingOccurrences(of: "~0", with: "~")
            guard case let .object(members) = current, let next = members[token] else { return nil }
            current = next
        }
        return current
    }

    private func matches(_ text: String, _ pattern: String) -> Bool {
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return false }
        let range = NSRange(text.startIndex ..< text.endIndex, in: text)
        return regex.firstMatch(in: text, range: range) != nil
    }

    private func describe(_ values: [JSONValue]) -> String {
        values.map { value in
            switch value {
                case let .string(text): "'\(text)'"
                case let .number(number): number.rounded() == number ? "\(Int(number))" : "\(number)"
                case let .bool(flag): "\(flag)"
                case .null: "null"
                case .array, .object: value.typeName
            }
        }.joined(separator: ", ")
    }

    private func fail(_ path: String, _ message: String) -> Diagnostic {
        Diagnostic(stage: .schema, location: path, message: message)
    }
}
