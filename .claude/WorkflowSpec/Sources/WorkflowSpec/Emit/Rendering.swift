import Foundation

/// Prints expressions and templates for either host.
///
/// One renderer rather than one per dialect on purpose: JS and Rhai share the whole of Rec H's
/// operator set *and* its precedence table, so two copies of this table would be exactly the
/// hand-ported divergence (F2) that the spec format exists to remove. The two places they differ —
/// `===` versus `==`, and Rhai having no ternary *operator* — are the two switches below.
final class ExpressionRenderer {
    let host: WorkflowHost
    var scope: NameScope
    /// Lines the caller must emit *before* the statement being rendered. Rhai fills this with the
    /// `let` bindings that stand in for ternaries.
    private(set) var prelude: [String] = []
    private var hoistCount = 0
    /// Rendered `if … { … } else { … }` body → the name it was bound to, so a ternary that appears
    /// twice in one statement (a label and the prompt it labels) is computed once.
    private var hoisted: [String: String] = [:]

    init(host: WorkflowHost, scope: NameScope) {
        self.host = host
        self.scope = scope
    }

    /// Take the pending prelude lines and reset. Called by the walker before each statement.
    /// The memo is cleared with the prelude: a hoist emitted inside a nested block is not in scope
    /// after it, so reusing its name across statements would be a genuine bug rather than tidiness.
    func drainPrelude() -> [String] {
        defer {
            prelude = []
            hoisted = [:]
        }
        return prelude
    }

    // MARK: - Precedence

    /// Rec H's productions 3–14, loosest binding first, as a number: higher binds tighter.
    private static let precedences: [String: Int] = [
        "||": 1, "&&": 2, "==": 3, "!=": 3, "<": 4, ">": 4, "<=": 4, ">=": 4,
        "+": 5, "-": 5, "*": 6, "/": 6,
    ]

    private static let ternaryPrecedence = 0
    private static let atomPrecedence = 8

    private func precedence(of expression: Expression) -> Int {
        switch expression {
            case let .binary(op, _, _): Self.precedences[op] ?? Self.atomPrecedence
            case .ternary: Self.ternaryPrecedence
            case .unary: 7
            default: Self.atomPrecedence
        }
    }

    // MARK: - Expressions

    func render(_ expression: Expression) -> String {
        switch expression {
            case let .string(literal): stringLiteral(literal)
            case let .number(value): numberLiteral(value)
            case let .boolean(value): value ? "true" : "false"
            case .null: host == .claude ? "null" : "()"
            case let .path(root, fields): path(root: root, fields: fields)
            case let .unary(op, operand): op + wrapped(operand, tighterThan: 7)
            case let .binary(op, lhs, rhs): binary(op: op, lhs: lhs, rhs: rhs)
            case let .ternary(condition, whenTrue, whenFalse):
                ternary(condition: condition, whenTrue: whenTrue, whenFalse: whenFalse)
            case let .group(inner): "(" + render(inner) + ")"
        }
    }

    private func binary(op: String, lhs: Expression, rhs: Expression) -> String {
        let level = Self.precedences[op] ?? Self.atomPrecedence
        let printed = printedOperator(op)
        return wrapped(lhs, tighterThan: level) + " \(printed) " + wrapped(rhs, tighterThan: level + 1)
    }

    /// The one operator that is spelled differently. JavaScript's `==` coerces, which is not what
    /// production 7 means, so the Claude printer emits the strict form.
    private func printedOperator(_ op: String) -> String {
        guard host == .claude else { return op }
        switch op {
            case "==": return "==="
            case "!=": return "!=="
            default: return op
        }
    }

    private func wrapped(_ expression: Expression, tighterThan level: Int) -> String {
        let text = render(expression)
        return precedence(of: expression) < level ? "(" + text + ")" : text
    }

    /// Production 3. Rhai has an `if` *expression* but no `?:`, and an `if` expression is not
    /// accepted everywhere an operand is (inside a `#{}` value, inside a `+` chain), so the Rhai
    /// printer hoists it to a `let` and uses the name. That keeps the emitted Rhai naive.
    private func ternary(condition: Expression, whenTrue: Expression, whenFalse: Expression) -> String {
        let parts = (render(condition), render(whenTrue), render(whenFalse))
        guard host == .grok else {
            return wrapped(condition, tighterThan: 1) + " ? " + parts.1 + " : " + parts.2
        }
        let body = "if \(parts.0) { \(parts.1) } else { \(parts.2) }"
        if let existing = hoisted[body] {
            return existing
        }
        hoistCount += 1
        let name = "select_\(hoistCount)"
        hoisted[body] = name
        prelude.append("let \(name) = \(body);")
        return name
    }

    // MARK: - Paths

    private func path(root: String, fields: [String]) -> String {
        // `args.bugId` is spelled `bugId` in both dialects: the prologue binds every declared
        // argument to a local of its own name, so the `args` root never survives into the output.
        if root == "args" {
            return fields.joined(separator: ".")
        }
        var head = root
        if host == .grok, scope.kind(of: root) == .agentResult {
            head += ".output"
        }
        return ([head] + fields).joined(separator: ".")
    }

    // MARK: - Literals

    func stringLiteral(_ text: String) -> String {
        host == .claude ? "'" + escaped(text, quote: "'") + "'" : "\"" + escaped(text, quote: "\"") + "\""
    }

    private func escaped(_ text: String, quote: Character) -> String {
        var result = ""
        for character in text {
            switch character {
                case "\\": result += "\\\\"
                case quote: result += "\\\(quote)"
                case "\n": result += "\\n"
                case "\t": result += "\\t"
                default: result.append(character)
            }
        }
        return result
    }

    func numberLiteral(_ value: Double) -> String {
        value.rounded() == value && abs(value) < 1e15 ? String(Int(value)) : String(value)
    }

    // MARK: - Templates

    /// Production 27. JavaScript has a native template literal; Rhai composes with `+`.
    func render(_ rawTemplate: Template) -> String {
        let template = Template(segments: Self.merged(rawTemplate.segments))
        if template.isLiteral {
            return literalTemplate(template)
        }
        // A field whose whole value is one `${…}` is the expression, not a string built from it —
        // wrapping it would stringify a boolean (`labelWritten`) or a number on both hosts.
        if case let .interpolation(expression) = template.segments.first, template.segments.count == 1 {
            return render(expression)
        }
        return host == .claude ? javaScriptTemplate(template) : rhaiTemplate(template)
    }

    /// A script step's prompt is built by splicing the author's `run:` between two fixed pieces of
    /// prose, which leaves adjacent text segments. Merging them keeps the Rhai from concatenating
    /// two literals that were never two things.
    private static func merged(_ segments: [Template.Segment]) -> [Template.Segment] {
        var result: [Template.Segment] = []
        for segment in segments {
            if case let .text(chunk) = segment, case let .text(previous) = result.last {
                result[result.count - 1] = .text(previous + chunk)
            } else {
                result.append(segment)
            }
        }
        return result
    }

    private func literalTemplate(_ template: Template) -> String {
        var text = ""
        for case let .text(chunk) in template.segments {
            text += chunk
        }
        if host == .claude, text.contains("\n") {
            return "`" + backtickEscaped(text) + "`"
        }
        return stringLiteral(text)
    }

    private func javaScriptTemplate(_ template: Template) -> String {
        var body = ""
        for segment in template.segments {
            switch segment {
                case let .text(chunk): body += backtickEscaped(chunk)
                case let .interpolation(expression): body += "${" + render(expression) + "}"
            }
        }
        return "`" + body + "`"
    }

    private func backtickEscaped(_ text: String) -> String {
        text.replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "`", with: "\\`")
            .replacingOccurrences(of: "${", with: "\\${")
    }

    // MARK: - Opaque JSON

    /// A step's `schema:` is handed to the host verbatim, so it is re-printed as a host literal
    /// rather than interpreted. Keys are emitted in sorted order — the spec's mapping is a
    /// dictionary by the time it reaches here, and a golden file needs one fixed order.
    func literalLines(_ value: JSONValue, indentUnit: String) -> [String] {
        let compact = compactLiteral(value)
        if compact.count <= 100 {
            return [compact]
        }
        switch value {
            case let .object(fields) where !fields.isEmpty:
                let body = fields.sorted { $0.key < $1.key }.flatMap { key, item in
                    prefixed(key: objectKey(key) + ": ", literalLines(item, indentUnit: indentUnit))
                }
                return [objectOpen] + indented(body, by: indentUnit) + ["}"]
            case let .array(items) where !items.isEmpty:
                let body = items.flatMap { prefixed(key: "", literalLines($0, indentUnit: indentUnit)) }
                return ["["] + indented(body, by: indentUnit) + ["]"]
            default:
                return [scalarLiteral(value)]
        }
    }

    /// The one-line form, used when it fits. A `schema:` is mostly one- and two-key objects, and
    /// exploding each of those over three lines makes the generated file unreadable for no gain.
    private func compactLiteral(_ value: JSONValue) -> String {
        switch value {
            case let .object(fields) where !fields.isEmpty:
                let body = fields.sorted { $0.key < $1.key }
                    .map { objectKey($0.key) + ": " + compactLiteral($0.value) }
                return objectOpen + " " + body.joined(separator: ", ") + " }"
            case let .array(items) where !items.isEmpty:
                return "[" + items.map { compactLiteral($0) }.joined(separator: ", ") + "]"
            default:
                return scalarLiteral(value)
        }
    }

    /// Glue a key onto a rendered value's first line and a trailing comma onto its last.
    private func prefixed(key: String, _ lines: [String]) -> [String] {
        guard var first = lines.first else { return [] }
        first = key + first
        guard lines.count > 1 else { return [first + ","] }
        return [first] + lines.dropFirst().dropLast() + [(lines.last ?? "") + ","]
    }

    private var objectOpen: String {
        host == .claude ? "{" : "#{"
    }

    /// JavaScript leaves an identifier-shaped key bare; Rhai's map syntax takes it quoted, which is
    /// also what the hand-written pilot did.
    private func objectKey(_ key: String) -> String {
        guard host == .claude, !key.isEmpty else { return stringLiteral(key) }
        let identifier = key.allSatisfy { $0.isLetter || $0.isNumber || $0 == "_" }
        return identifier && !(key.first?.isNumber ?? true) ? key : stringLiteral(key)
    }

    private func scalarLiteral(_ value: JSONValue) -> String {
        switch value {
            case .null: host == .claude ? "null" : "()"
            case let .bool(flag): flag ? "true" : "false"
            case let .number(number): numberLiteral(number)
            case let .string(text): stringLiteral(text)
            case .array: "[]"
            case .object: host == .claude ? "{}" : "#{}"
        }
    }

    private func rhaiTemplate(_ template: Template) -> String {
        let parts: [String] = template.segments.map { segment in
            switch segment {
                case let .text(chunk): stringLiteral(chunk)
                case let .interpolation(expression): render(expression)
            }
        }
        return parts.joined(separator: " + ")
    }
}
