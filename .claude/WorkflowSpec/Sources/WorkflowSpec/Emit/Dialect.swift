import Foundation

/// One emitted `agent(…)` call. `kind: script` and `kind: agent` differ only in who wrote the
/// prompt — a workflow host has no shell of its own, so a script step is an agent whose entire job
/// is to run the command and hand back its output (step A1's finding, and the reason Rec J's
/// notional `sh()` is not a primitive of either runtime).
struct AgentCall {
    let id: String
    let prompt: Template
    let label: Template?
    let phase: String?
    let capability: String?
    let schemaName: String?
    /// True when the step has an `on_null: value:` fallback, which reassigns the binding.
    let mutable: Bool
}

/// The per-host printer. Expressions, templates and literals are *not* here — those live in
/// `ExpressionRenderer`, shared, so the two hosts cannot drift on the grammar. What is here is
/// statement syntax, which genuinely differs.
protocol Dialect: AnyObject {
    var host: WorkflowHost { get }
    var options: EmitOptions { get }
    var renderer: ExpressionRenderer { get }
    var indentUnit: String { get }

    func metaBlock(_ spec: WorkflowSpec) -> [String]
    func argumentPrelude(_ argument: WorkflowSpec.Argument) -> [String]
    func schemaBinding(name: String, value: JSONValue) -> [String]
    func schemaName(for id: String) -> String

    func phaseCall(_ title: String) -> String
    func agentStatement(_ call: AgentCall) -> [String]
    func logStatement(_ message: String) -> String
    func returnStatement(_ pairs: [(String, String)]) -> [String]
    func ifBlock(condition: String, body: [String]) -> [String]
    func nullCondition(id: String, isAgentResult: Bool) -> String
    func fallbackAssignment(id: String, isAgentResult: Bool, to value: String) -> [String]
    func forEachBlock(binding: String, over: String, body: [String]) -> [String]
    func parallelBlock(id: String, calls: [AgentCall]) -> [String]
    func fragmentStatement(id: String, target: String, with pairs: [(String, String)]) -> [String]
}

extension Dialect {
    /// Rec J's provenance header, verbatim in shape. Identical on both hosts because
    /// `harness doctor --sync-drift` reads it the same way for both.
    func header(spec: WorkflowSpec, degradations: [String]) -> [String] {
        var fields = ["emitter: \(host.wrapperName) \(EmitOptions.version)"]
        if let pack = spec.meta.pack {
            fields.append("pack: \(pack)")
        }
        fields.append("spec sha: \(options.specSHA)")
        return ["// GENERATED FROM \(options.sourceName) — DO NOT EDIT", "// " + fields.joined(separator: "   ")]
            + degradations.map { "// degraded: \($0)" }
    }

    /// A `{ key: value, … }` / `#{ key: value, … }` list, on one line when it is short enough to
    /// read as one. The threshold is fixed so a golden file is stable.
    func inlineFields(_ pairs: [(String, String)], open: String) -> [String] {
        let body = pairs.map { "\($0.0): \($0.1)" }
        let oneLine = open + " " + body.joined(separator: ", ") + " }"
        if oneLine.count <= 100, !oneLine.contains("\n") {
            return [oneLine]
        }
        return [open] + indented(body.map { $0 + "," }, by: indentUnit) + ["}"]
    }
}
