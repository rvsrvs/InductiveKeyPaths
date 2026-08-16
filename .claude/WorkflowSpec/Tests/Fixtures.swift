import Foundation
@testable import WorkflowSpec

/// Where the package's own resources are, relative to this file. The test target has no bundle
/// resources on purpose — `Tests/golden/` is the artifact the emitters' "done when" block diffs
/// against, so the tests must read the same files a reader does.
enum Fixtures {
    /// `.claude/` in the working tree, or `core/` in an installed pack — the directory that holds
    /// `WorkflowSpec/`, `schemas/`, `emitters/` and `workflows/`.
    static let packRoot = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent() // Tests
        .deletingLastPathComponent() // WorkflowSpec
        .deletingLastPathComponent() // .claude

    static let schema = packRoot.appendingPathComponent("schemas/workflow.json")
    static let goldenDirectory = packRoot.appendingPathComponent("WorkflowSpec/Tests/golden")
    static let workflows = packRoot.appendingPathComponent("workflows")

    /// Emit a spec written inline. The whole front end runs first, so a fixture that is not a
    /// legal spec fails as a validation error rather than as odd output.
    static func emit(_ body: String, host: WorkflowHost, meta: String = defaultMeta) throws -> String {
        let text = meta + "\n" + body
        let result = try Validator.validate(text: text, path: "<fixture>", schema: schema)
        let options = EmitOptions(sourceName: "fixture.workflow.yaml", specSHA: "0000000")
        return try Emitter.emit(result.spec, host: host, options: options)
    }

    static let defaultMeta = """
    meta:
      name: fixture
      description: "A spec written inline by the printer tests."
      pack: plan-lifecycle
    args:
      - name: bugId
        type: string
        required: true
    phases:
      - title: Check
    """

    /// A minimal step that emits JSON, so a later step may read its fields.
    static let evaluateStep = """
    steps:
      - id: evaluate
        phase: Check
        kind: script
        run: "scripts/eval.sh ${args.bugId}"
        emits: json
    """
}
