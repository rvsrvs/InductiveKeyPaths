import Foundation

/// The one tree walk. Both hosts get the same traversal, the same order and the same decisions
/// about what a step *means*; only the statement syntax comes from the dialect. That is the whole
/// of Rec J's "one front end, two back ends", and it is why a printer change cannot make the two
/// dialects disagree about control flow.
final class Walker {
    private let spec: WorkflowSpec
    private let dialect: Dialect
    private let options: EmitOptions
    private var lines: [String] = []
    private var currentPhase: String?
    private var degradations: [String] = []
    private var agentResults: Set<String> = []

    init(spec: WorkflowSpec, dialect: Dialect, options: EmitOptions) {
        self.spec = spec
        self.dialect = dialect
        self.options = options
    }

    func run() throws -> String {
        declareScope()
        append(dialect.metaBlock(spec), blankLineBefore: true)
        emitArguments()
        emitSchemas()
        try emitSteps(spec.steps)
        try emitReturn()
        let head = dialect.header(spec: spec, degradations: degradations)
        return (head + lines).joined(separator: "\n") + "\n"
    }

    // MARK: - Scope

    /// Every root, declared up front. The grammar checker has already rejected forward and self
    /// references, so nothing is lost by not tracking the scope incrementally here.
    private func declareScope() {
        for argument in spec.args {
            dialect.renderer.scope.declare(argument.name, as: .argument)
        }
        declare(steps: spec.steps)
    }

    private func declare(steps: [WorkflowSpec.Step]) {
        for step in steps {
            let isAgent = [WorkflowSpec.Kind.script, .agent, .fragment].contains(step.kind)
            if isAgent {
                agentResults.insert(step.id)
            }
            dialect.renderer.scope.declare(step.id, as: isAgent ? .agentResult : .plain)
            if let binding = step.as {
                dialect.renderer.scope.declare(binding, as: .plain)
            }
            declare(steps: step.steps ?? [])
            for branch in step.branch ?? [] {
                declare(steps: branch.steps ?? [])
            }
        }
    }

    // MARK: - Prelude and buffering

    private func append(_ statement: [String], blankLineBefore: Bool = true) {
        let prelude = dialect.renderer.drainPrelude()
        if blankLineBefore, !lines.isEmpty {
            lines.append("")
        }
        lines += prelude + statement
    }

    /// Run `body` into a fresh line buffer and hand back what it produced — how a nested block
    /// (a branch arm, a loop body) gets its own preludes in the right place.
    private func capture(_ body: () throws -> Void) rethrows -> [String] {
        let saved = lines
        lines = []
        defer { lines = saved }
        try body()
        return lines
    }

    // MARK: - Prologue

    private func emitArguments() {
        for argument in spec.args {
            append(dialect.argumentPrelude(argument))
        }
    }

    private func emitSchemas() {
        for step in everyStep(spec.steps) {
            guard let schema = step.schema else { continue }
            append(dialect.schemaBinding(name: dialect.schemaName(for: step.id), value: schema))
        }
    }

    private func everyStep(_ steps: [WorkflowSpec.Step]) -> [WorkflowSpec.Step] {
        steps.flatMap { step -> [WorkflowSpec.Step] in
            [step] + everyStep(step.steps ?? []) + everyStep((step.branch ?? []).flatMap { $0.steps ?? [] })
        }
    }

    // MARK: - Steps

    private func emitSteps(_ steps: [WorkflowSpec.Step]) throws {
        for step in steps {
            try emitStep(step)
        }
    }

    private func emitStep(_ step: WorkflowSpec.Step) throws {
        emitPhase(step)
        switch step.kind {
            case .script: try emitAgent(step, prompt: scriptPrompt(step))
            case .agent: try emitAgent(step, prompt: parse(step.prompt, "prompt", step.id))
            case .log: try append(
                    [dialect.logStatement(dialect.renderer.render(parse(step.message, "message", step.id)))]
                )
            case .foreach: try emitForEach(step)
            case .parallel, .pipeline: try emitFanOut(step)
            case .fragment: try emitFragment(step)
        }
        try emitOnNull(step)
        try emitBranches(step)
    }

    private func emitPhase(_ step: WorkflowSpec.Step) {
        guard let phase = step.phase, phase != currentPhase else { return }
        currentPhase = phase
        append([dialect.phaseCall(phase)])
    }

    private func emitAgent(_ step: WorkflowSpec.Step, prompt: Template) throws {
        let label = try step.label.map { try parse($0, "label", step.id) }
            ?? Template(segments: [.text(step.id)])
        append(dialect.agentStatement(call(step, prompt: prompt, label: label)))
    }

    private func call(_ step: WorkflowSpec.Step, prompt: Template, label: Template) -> AgentCall {
        AgentCall(
            id: step.id,
            prompt: prompt,
            label: label,
            phase: step.phase,
            capability: step.capability,
            schemaName: step.schema == nil ? nil : dialect.schemaName(for: step.id),
            mutable: step.onNull?.value != nil
        )
    }

    /// A `kind: script` step's prompt is the emitter's, not the author's: the author wrote a
    /// pack-relative command line, and this is the one place that decides how a host runs it.
    private func scriptPrompt(_ step: WorkflowSpec.Step) throws -> Template {
        let run = try parse(step.run, "run", step.id)
        let opening = "Run exactly this command:\n\n/opt/homebrew/bin/bash -c 'cd \"\(options.packRoot)\" && "
        let tail = step.emits == "json"
            ? "It prints one JSON object on stdout. Return that object unchanged. Do not decide "
            + "anything yourself, do not re-read any source, and do not repair or reinterpret any field."
            : "Return its output unchanged. Do not decide anything yourself and do not reinterpret it."
        return Template(segments: [.text(opening)] + run.segments + [.text("'\n\n" + tail)])
    }

    private func emitForEach(_ step: WorkflowSpec.Step) throws {
        guard let binding = step.as, let nested = step.steps else {
            throw EmitError(location: step.id, message: "a foreach step needs `as:` and `steps:`")
        }
        let over = try dialect.renderer.render(parseExpression(step.over, "over", step.id))
        let prelude = dialect.renderer.drainPrelude()
        let body = try capture { try emitSteps(nested) }
        lines += [""] + prelude + dialect.forEachBlock(binding: binding, over: over, body: trimmed(body))
    }

    /// `parallel` and `pipeline` fan out over a fixed list of agent calls. Anything else in the
    /// nested list is refused rather than guessed at — Rec J's discipline is that a shape the
    /// printer cannot express is a spec bug, not a feature to invent.
    private func emitFanOut(_ step: WorkflowSpec.Step) throws {
        let nested = step.steps ?? []
        let calls = try nested.map { child -> AgentCall in
            guard child.kind == .agent || child.kind == .script else {
                throw EmitError(
                    location: "\(step.id)/steps/\(child.id)",
                    message: "a \(step.kind.rawValue) step's nested steps must be `agent` or `script`"
                )
            }
            let prompt = try child.kind == .script ? scriptPrompt(child) : parse(child.prompt, "prompt", child.id)
            let label = try child.label.map { try parse($0, "label", child.id) }
                ?? Template(segments: [.text(child.id)])
            return call(child, prompt: prompt, label: label)
        }
        if dialect.host == .grok {
            degradations.append("\(step.kind.rawValue) → sequential (Rhai has no \(step.kind.rawValue) primitive)")
        }
        append(dialect.parallelBlock(id: step.id, calls: calls))
    }

    private func emitFragment(_ step: WorkflowSpec.Step) throws {
        guard let workflow = step.workflow else {
            throw EmitError(location: step.id, message: "a fragment step needs `workflow:`")
        }
        let target = spec.meta.pack.map { "\($0):\(workflow)" } ?? workflow
        let pairs = try templatePairs(step.with ?? [:], at: step.id)
        append(dialect.fragmentStatement(id: step.id, target: target, with: pairs))
    }

    // MARK: - Guards and arms

    private func emitOnNull(_ step: WorkflowSpec.Step) throws {
        guard let onNull = step.onNull else { return }
        let isAgent = agentResults.contains(step.id)
        if let block = onNull.return {
            let body = try dialect.returnStatement(templatePairs(block, at: "\(step.id)/on_null"))
            let condition = dialect.nullCondition(id: step.id, isAgentResult: isAgent)
            append(dialect.ifBlock(condition: condition, body: body), blankLineBefore: false)
        }
        if let value = onNull.value {
            let rendered = try dialect.renderer.render(parse(value, "on_null/value", step.id))
            append(
                dialect.fallbackAssignment(id: step.id, isAgentResult: isAgent, to: rendered),
                blankLineBefore: false
            )
        }
    }

    private func emitBranches(_ step: WorkflowSpec.Step) throws {
        for (index, branch) in (step.branch ?? []).enumerated() {
            let condition = try dialect.renderer.render(
                parseExpression(branch.when, "branch/\(index)/when", step.id)
            )
            let prelude = dialect.renderer.drainPrelude()
            let body = try branchBody(branch, at: "\(step.id)/branch/\(index)")
            lines += prelude + dialect.ifBlock(condition: condition, body: body)
        }
    }

    private func branchBody(_ branch: WorkflowSpec.Branch, at location: String) throws -> [String] {
        if let block = branch.return {
            return try dialect.returnStatement(templatePairs(block, at: location))
        }
        return try trimmed(capture { try emitSteps(branch.steps ?? []) })
    }

    private func emitReturn() throws {
        try append(dialect.returnStatement(templatePairs(spec.return, at: "return")))
    }

    // MARK: - Helpers

    private func templatePairs(_ block: [String: String], at location: String) throws -> [(String, String)] {
        try block.sorted { $0.key < $1.key }.map { key, value in
            try (key, dialect.renderer.render(parse(value, key, location)))
        }
    }

    private func trimmed(_ block: [String]) -> [String] {
        var body = block
        while body.first?.isEmpty == true {
            body.removeFirst()
        }
        return body
    }

    private func parse(_ text: String?, _ field: String, _ id: String) throws -> Template {
        guard let text else {
            throw EmitError(location: "\(id)/\(field)", message: "the step has no `\(field):`")
        }
        do {
            return try Template.parse(text)
        } catch {
            throw EmitError(location: "\(id)/\(field)", message: "\(error)")
        }
    }

    private func parseExpression(_ text: String?, _ field: String, _ id: String) throws -> Expression {
        guard let text else {
            throw EmitError(location: "\(id)/\(field)", message: "the step has no `\(field):`")
        }
        do {
            return try ExpressionParser.parse(text)
        } catch {
            throw EmitError(location: "\(id)/\(field)", message: "\(error)")
        }
    }
}
