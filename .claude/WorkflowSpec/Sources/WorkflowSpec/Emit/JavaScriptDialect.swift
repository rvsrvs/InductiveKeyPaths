import Foundation

/// The Claude back end — the `.claude/workflows/*.js` dialect the `Workflow` tool runs.
final class JavaScriptDialect: Dialect {
    let host = WorkflowHost.claude
    let options: EmitOptions
    let renderer: ExpressionRenderer
    let indentUnit = "  "

    init(options: EmitOptions) {
        self.options = options
        renderer = ExpressionRenderer(host: .claude, scope: NameScope())
    }

    func metaBlock(_ spec: WorkflowSpec) -> [String] {
        var fields = [
            ("name", renderer.stringLiteral(spec.meta.name)),
            ("description", renderer.stringLiteral(spec.meta.description)),
        ]
        if let whenToUse = spec.meta.whenToUse {
            fields.append(("whenToUse", renderer.stringLiteral(whenToUse)))
        }
        let phases = spec.phases.map { phase -> String in
            var parts = ["title: " + renderer.stringLiteral(phase.title)]
            if let detail = phase.detail {
                parts.append("detail: " + renderer.stringLiteral(detail))
            }
            return "{ " + parts.joined(separator: ", ") + " },"
        }
        let body = fields.map { "\($0.0): \($0.1)," } + ["phases: ["] + indented(phases, by: indentUnit) + ["],"]
        return ["export const meta = {"] + indented(body, by: indentUnit) + ["}"]
    }

    func argumentPrelude(_ argument: WorkflowSpec.Argument) -> [String] {
        let name = argument.name
        let read = "args && args.\(name)"
        guard let fallback = argument.default else {
            let binding = "const \(name) = \(read)"
            guard argument.required == true else { return [binding] }
            let message = renderer.stringLiteral("args.\(name) is required")
            return [binding, "if (!\(name)) return { error: \(message) }"]
        }
        return ["const \(name) = (\(read)) ?? \(renderer.literalLines(fallback, indentUnit: indentUnit).joined())"]
    }

    func schemaName(for id: String) -> String {
        id.snakeCased.uppercased() + "_SCHEMA"
    }

    func schemaBinding(name: String, value: JSONValue) -> [String] {
        let lines = renderer.literalLines(value, indentUnit: indentUnit)
        guard let first = lines.first else { return [] }
        return ["const \(name) = " + first] + lines.dropFirst()
    }

    func phaseCall(_ title: String) -> String {
        "phase(" + renderer.stringLiteral(title) + ")"
    }

    func agentStatement(_ call: AgentCall) -> [String] {
        let keyword = call.mutable ? "let" : "const"
        let promptLines = renderer.render(call.prompt).components(separatedBy: "\n")
        let head = indented([promptLines.first ?? ""], by: indentUnit) + promptLines.dropFirst()
        return ["\(keyword) \(call.id) = await agent("]
            + head.enumerated().map { $0.offset == head.count - 1 ? $0.element + "," : $0.element }
            + indented(callOptions(call), by: indentUnit)
            + [")"]
    }

    /// The Claude host takes `label`, `phase` and `schema`; it has no capability argument, so a
    /// spec's `capability:` is Grok-only information and is dropped here rather than faked.
    private func callOptions(_ call: AgentCall) -> [String] {
        var pairs = [(String, String)]()
        if let label = call.label {
            pairs.append(("label", renderer.render(label)))
        }
        if let phase = call.phase {
            pairs.append(("phase", renderer.stringLiteral(phase)))
        }
        if let schemaName = call.schemaName {
            pairs.append(("schema", schemaName))
        }
        return pairs.isEmpty ? ["{}"] : inlineFields(pairs, open: "{")
    }

    func logStatement(_ message: String) -> String {
        "log(\(message))"
    }

    func returnStatement(_ pairs: [(String, String)]) -> [String] {
        let object = inlineFields(pairs, open: "{")
        guard let first = object.first else { return ["return {}"] }
        return ["return " + first] + object.dropFirst()
    }

    func ifBlock(condition: String, body: [String]) -> [String] {
        if body.count == 1, let only = body.first, !only.contains("\n") {
            return ["if (\(condition)) \(only)"]
        }
        return ["if (\(condition)) {"] + indented(body, by: indentUnit) + ["}"]
    }

    func nullCondition(id: String, isAgentResult _: Bool) -> String {
        "!\(id)"
    }

    func fallbackAssignment(id: String, isAgentResult: Bool, to value: String) -> [String] {
        ifBlock(condition: nullCondition(id: id, isAgentResult: isAgentResult), body: ["\(id) = \(value)"])
    }

    func forEachBlock(binding: String, over: String, body: [String]) -> [String] {
        ["for (const \(binding) of \(over)) {"] + indented(body, by: indentUnit) + ["}"]
    }

    func parallelBlock(id: String, calls: [AgentCall]) -> [String] {
        let thunks = calls.flatMap { call -> [String] in
            let lines = agentStatement(call)
            let expression = lines.dropFirst().dropLast()
            return ["() => agent("] + expression + ["),"]
        }
        return ["const \(id) = await parallel(["] + indented(thunks, by: indentUnit) + ["])"]
    }

    func fragmentStatement(id: String, target: String, with pairs: [(String, String)]) -> [String] {
        let call = "const \(id) = await workflow(" + renderer.stringLiteral(target)
        guard !pairs.isEmpty else { return [call + ")"] }
        let arguments = inlineFields(pairs, open: "{")
        guard let first = arguments.first, let last = arguments.last else { return [call + ")"] }
        guard arguments.count > 1 else { return [call + ", " + first + ")"] }
        return [call + ", " + first] + arguments.dropFirst().dropLast() + [last + ")"]
    }
}
