import Foundation

/// The Grok back end — the `.grok/workflows/*.rhai` dialect.
///
/// Two shapes are Rhai's and not the spec's: an agent result arrives wrapped as
/// `#{ success, output }`, and `complete(…)` is the host's terminal form. Everything the emitter
/// cannot express — `parallel`, `pipeline` — degrades to a sequential run and says so in the
/// header, because a silent degradation is exactly the divergence this format removes.
final class RhaiDialect: Dialect {
    let host = WorkflowHost.grok
    let options: EmitOptions
    let renderer: ExpressionRenderer
    let indentUnit = "    "

    init(options: EmitOptions) {
        self.options = options
        renderer = ExpressionRenderer(host: .grok, scope: NameScope())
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
            return "#{ " + parts.joined(separator: ", ") + " },"
        }
        let body = fields.map { "\($0.0): \($0.1)," } + ["phases: ["] + indented(phases, by: indentUnit) + ["],"]
        return ["let meta = #{"] + indented(body, by: indentUnit) + ["};"]
    }

    func argumentPrelude(_ argument: WorkflowSpec.Argument) -> [String] {
        let name = argument.name
        if let fallback = argument.default {
            let literal = renderer.literalLines(fallback, indentUnit: indentUnit).joined()
            return ["let \(name) = if args == () || args.\(name) == () { \(literal) } else { args.\(name) };"]
        }
        let binding = "let \(name) = if args == () { () } else { args.\(name) };"
        guard argument.required == true else { return [binding] }
        let message = renderer.stringLiteral("args.\(name) is required")
        return [binding] + ifBlock(condition: "\(name) == ()", body: ["complete(#{ error: \(message) });"])
    }

    func schemaName(for id: String) -> String {
        id.snakeCased + "_schema"
    }

    func schemaBinding(name: String, value: JSONValue) -> [String] {
        let lines = renderer.literalLines(value, indentUnit: indentUnit)
        guard let first = lines.first, let last = lines.last else { return [] }
        guard lines.count > 1 else { return ["let \(name) = " + first + ";"] }
        return ["let \(name) = " + first] + lines.dropFirst().dropLast() + [last + ";"]
    }

    func phaseCall(_ title: String) -> String {
        "phase(" + renderer.stringLiteral(title) + ");"
    }

    func agentStatement(_ call: AgentCall) -> [String] {
        ["let \(call.id) = agent(\(renderer.render(call.prompt)), #{"]
            + indented(callOptions(call), by: indentUnit)
            + ["});"]
    }

    /// The Grok host's option names. `capability_mode` is why a spec carries `capability:` at all —
    /// the Claude host has no equivalent.
    private func callOptions(_ call: AgentCall) -> [String] {
        var pairs = [(String, String)]()
        if let label = call.label {
            pairs.append(("label", renderer.render(label)))
        }
        if let phase = call.phase {
            pairs.append(("phase", renderer.stringLiteral(phase)))
        }
        if let capability = call.capability {
            pairs.append(("capability_mode", renderer.stringLiteral(capability)))
        }
        if let schemaName = call.schemaName {
            pairs.append(("output_schema", schemaName))
        }
        return pairs.map { "\($0.0): \($0.1)," }
    }

    func logStatement(_ message: String) -> String {
        "log(\(message));"
    }

    func returnStatement(_ pairs: [(String, String)]) -> [String] {
        let object = inlineFields(pairs, open: "#{")
        guard let first = object.first, let last = object.last else { return ["complete(#{});"] }
        guard object.count > 1 else { return ["complete(" + first + ");"] }
        return ["complete(" + first] + object.dropFirst().dropLast() + [last + ");"]
    }

    func ifBlock(condition: String, body: [String]) -> [String] {
        ["if \(condition) {"] + indented(body, by: indentUnit) + ["}"]
    }

    /// A Grok agent result is `#{ success, output }`, so "nothing came back" is three ways of
    /// being empty, not one. The hand-written pilot spelled out the same three.
    func nullCondition(id: String, isAgentResult: Bool) -> String {
        guard isAgentResult else { return "\(id) == ()" }
        return "\(id) == () || !\(id).success || \(id).output == ()"
    }

    func fallbackAssignment(id: String, isAgentResult: Bool, to value: String) -> [String] {
        let replacement = isAgentResult ? "#{ success: true, output: \(value) }" : value
        return ifBlock(
            condition: nullCondition(id: id, isAgentResult: isAgentResult),
            body: ["\(id) = \(replacement);"]
        )
    }

    func forEachBlock(binding: String, over: String, body: [String]) -> [String] {
        ["for \(binding) in \(over) {"] + indented(body, by: indentUnit) + ["}"]
    }

    /// The degradation. Each nested call runs in order and the results are collected into the
    /// array the spec's `parallel` step id denotes; the header records that it happened.
    func parallelBlock(id: String, calls: [AgentCall]) -> [String] {
        calls.flatMap { agentStatement($0) } + ["let \(id) = [" + calls.map(\.id).joined(separator: ", ") + "];"]
    }

    func fragmentStatement(id: String, target: String, with pairs: [(String, String)]) -> [String] {
        let call = "let \(id) = workflow(" + renderer.stringLiteral(target)
        guard !pairs.isEmpty else { return [call + ");"] }
        let arguments = inlineFields(pairs, open: "#{")
        guard let first = arguments.first, let last = arguments.last else { return [call + ");"] }
        guard arguments.count > 1 else { return [call + ", " + first + ");"] }
        return [call + ", " + first] + arguments.dropFirst().dropLast() + [last + ");"]
    }
}
