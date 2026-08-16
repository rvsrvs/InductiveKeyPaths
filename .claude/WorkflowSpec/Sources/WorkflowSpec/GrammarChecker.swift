import Foundation

/// Stages 3 and 4 of the front end (Rec J): parse every expression string against the closed
/// grammar, then resolve its paths against the step DAG.
///
/// The two are one walk because they need the same traversal: an expression's *meaning* depends on
/// where it sits — a step's `branch` may name that step, while its `prompt` may not.
public struct GrammarChecker {
    private let spec: WorkflowSpec
    private var diagnostics: [Diagnostic] = []

    /// What a path root may denote. `args` is implicit; the rest are introduced by the walk.
    private enum Root {
        case step(emitsJSON: Bool)
        case binding
    }

    private var scope: [String: Root] = [:]
    private var declaredIDs: Set<String> = []
    private var allIDs: Set<String> = []
    private var phaseTitles: Set<String> = []
    private var argumentTypes: [String: String] = [:]

    public init(spec: WorkflowSpec) {
        self.spec = spec
    }

    public static func check(_ spec: WorkflowSpec) -> [Diagnostic] {
        var checker = GrammarChecker(spec: spec)
        checker.run()
        return checker.diagnostics
    }

    private mutating func run() {
        phaseTitles = Set(spec.phases.map(\.title))
        for argument in spec.args {
            argumentTypes[argument.name] = argument.type
        }
        allIDs = Self.everyID(in: spec.steps)
        walk(steps: spec.steps, at: "/steps")
        checkReturn(spec.return, at: "/return")
    }

    /// Every step id anywhere in the tree, so a *forward* reference can be told apart from a
    /// misspelling — the two want different fixes.
    private static func everyID(in steps: [WorkflowSpec.Step]) -> Set<String> {
        var ids: Set<String> = []
        for step in steps {
            ids.insert(step.id)
            ids.formUnion(everyID(in: step.steps ?? []))
            for branch in step.branch ?? [] {
                ids.formUnion(everyID(in: branch.steps ?? []))
            }
        }
        return ids
    }

    // MARK: - The walk

    private mutating func walk(steps: [WorkflowSpec.Step], at path: String) {
        for (index, step) in steps.enumerated() {
            walk(step: step, at: "\(path)/\(index)")
        }
    }

    private mutating func walk(step: WorkflowSpec.Step, at path: String) {
        walkInbound(step, at: path)
        walkNested(step, at: path)
        scope[step.id] = .step(emitsJSON: step.emits == "json")

        // `branch` and `on_null` are evaluated on the step's own result, so they see it.
        for (index, branch) in (step.branch ?? []).enumerated() {
            walk(branch: branch, at: "\(path)/branch/\(index)")
        }
        if let onNull = step.onNull {
            if let returned = onNull.return {
                checkReturn(returned, at: "\(path)/on_null/return")
            }
            if let value = onNull.value {
                checkTemplate(value, at: "\(path)/on_null/value")
            }
        }
    }

    /// The step's own identity, and the templates evaluated *before* it runs — so the step itself
    /// is not yet in scope, which is what makes a self-reference detectable rather than merely
    /// undefined at runtime.
    private mutating func walkInbound(_ step: WorkflowSpec.Step, at path: String) {
        if !declaredIDs.insert(step.id).inserted {
            record(.resolve, "\(path)/id", "step id '\(step.id)' is declared more than once")
        }
        if let phase = step.phase, !phaseTitles.contains(phase) {
            record(.resolve, "\(path)/phase", "'\(phase)' is not a title declared in phases")
        }
        for (field, text) in step.inboundTemplates {
            checkTemplate(text, at: "\(path)/\(field)")
        }
        if let over = step.over {
            checkCondition(over, at: "\(path)/over", requireBoolean: false)
        }
    }

    /// A `foreach` binding is in scope only inside the loop; a nested step's result does not leak
    /// out of the block, because a printer emits it as a local of that block.
    private mutating func walkNested(_ step: WorkflowSpec.Step, at path: String) {
        let outerScope = scope
        if step.kind == .foreach, let binding = step.as {
            scope[binding] = .binding
        }
        if let nested = step.steps {
            walk(steps: nested, at: "\(path)/steps")
        }
        if step.kind == .foreach, let binding = step.as {
            scope[binding] = outerScope[binding]
            if outerScope[binding] == nil {
                scope.removeValue(forKey: binding)
            }
        }
    }

    private mutating func walk(branch: WorkflowSpec.Branch, at path: String) {
        checkCondition(branch.when, at: "\(path)/when", requireBoolean: true)
        if let returned = branch.return {
            checkReturn(returned, at: "\(path)/return")
        }
        if let nested = branch.steps {
            walk(steps: nested, at: "\(path)/steps")
        }
    }

    private mutating func checkReturn(_ block: [String: String], at path: String) {
        for (key, value) in block.sorted(by: { $0.key < $1.key }) {
            checkTemplate(value, at: "\(path)/\(key)")
        }
    }

    // MARK: - Expressions

    private mutating func checkTemplate(_ text: String, at path: String) {
        do {
            let template = try Template.parse(text)
            for expression in template.expressions {
                resolve(expression, at: path)
            }
        } catch let error as ExpressionParseError {
            record(.grammar, path, error.description)
        } catch {
            record(.grammar, path, "\(error)")
        }
    }

    /// A bare expression field (`when:`, `over:`) — not a template. A `${…}` here is an author
    /// confusing the two forms, and saying so is more useful than a parse error about '$'.
    private mutating func checkCondition(_ text: String, at path: String, requireBoolean: Bool) {
        if text.contains("${") {
            record(.grammar, path, "this field is an expression, not a template — drop the '${…}' wrapper")
            return
        }
        do {
            let expression = try ExpressionParser.parse(text)
            if requireBoolean, case .string = expression {
                record(.grammar, path, "a condition must evaluate to a boolean, not a string literal")
            }
            resolve(expression, at: path)
        } catch let error as ExpressionParseError {
            record(.grammar, path, error.description)
        } catch {
            record(.grammar, path, "\(error)")
        }
    }

    private mutating func resolve(_ expression: Expression, at path: String) {
        for (root, fields) in expression.paths {
            resolvePath(root: root, fields: fields, at: path)
        }
    }

    private mutating func resolvePath(root: String, fields: [String], at path: String) {
        if root == "args" {
            resolveArgument(fields: fields, at: path)
            return
        }
        switch scope[root] {
            case nil:
                record(.resolve, path, outOfScopeMessage(root))
            case let .step(emitsJSON) where !fields.isEmpty && !emitsJSON:
                record(
                    .resolve, path,
                    "'\(root)' does not declare `emits: json`, so '\(root).\(fields[0])' has no field to read"
                )
            case .step, .binding:
                break
        }
    }

    /// A forward reference and a misspelling both leave the root unbound, but they want different
    /// fixes, so they get different messages.
    private func outOfScopeMessage(_ root: String) -> String {
        allIDs.contains(root)
            ? "'\(root)' is referenced before it runs — forward and self references are rejected"
            : "'\(root)' is neither 'args', a prior step id, nor a loop binding"
    }

    /// Production 22's other root. Depth beyond one field is only meaningful for an `object` arg.
    private mutating func resolveArgument(fields: [String], at path: String) {
        guard let first = fields.first else {
            record(.resolve, path, "'args' must name an argument, as args.<name>")
            return
        }
        guard let type = argumentTypes[first] else {
            record(.resolve, path, "'args.\(first)' is not a declared argument")
            return
        }
        if fields.count > 1, type != "object" {
            record(.resolve, path, "'args.\(first)' is a \(type); it has no field '\(fields[1])'")
        }
    }

    private mutating func record(_ stage: Diagnostic.Stage, _ location: String, _ message: String) {
        diagnostics.append(Diagnostic(stage: stage, location: location, message: message))
    }
}
