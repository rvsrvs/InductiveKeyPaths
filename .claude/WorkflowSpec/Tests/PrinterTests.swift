import Foundation
import Testing
@testable import WorkflowSpec

/// The per-primitive table in Rec J, one test per row it is possible to reach from a spec the
/// schema accepts. The pilot exercises `script`, `agent`, `branch`, `on_null` and `return`; these
/// cover the rest, so A4 does not discover an unimplemented primitive one workflow at a time.
struct PrinterTests {
    // MARK: - Expressions

    @Test
    func javaScriptUsesStrictEqualityAndKeepsPrecedence() throws {
        let emitted = try Fixtures.emit(Fixtures.evaluateStep + "\n" + """
            branch:
              - when: "evaluate.state == 'x' && evaluate.n + 1 > 2"
                return: { ok: "yes" }
        return:
          ok: "no"
        """, host: .claude)
        #expect(emitted.contains("if (evaluate.state === 'x' && evaluate.n + 1 > 2) return { ok: 'yes' }"))
    }

    @Test
    func rhaiReadsAnAgentResultThroughOutput() throws {
        let emitted = try Fixtures.emit(Fixtures.evaluateStep + "\n" + """
        return:
          reason: "${evaluate.reason}"
        """, host: .grok)
        #expect(emitted.contains("complete(#{ reason: evaluate.output.reason });"))
    }

    /// Rhai has no `?:`, and an `if` expression is not accepted inside a `#{}` value, so the
    /// printer hoists. The JavaScript printer must *not* hoist — that is the one shape difference.
    @Test
    func rhaiHoistsATernaryAndJavaScriptDoesNot() throws {
        let body = Fixtures.evaluateStep + "\n" + """
        return:
          action: "${evaluate.state == 'compliant' ? 'compliant' : 'flagged'}"
        """
        let rhai = try Fixtures.emit(body, host: .grok)
        #expect(rhai.contains("let select_1 = if evaluate.output.state == \"compliant\""))
        #expect(rhai.contains("complete(#{ action: select_1 });"))
        let javaScript = try Fixtures.emit(body, host: .claude)
        #expect(javaScript.contains("return { action: evaluate.state === 'compliant' ? 'compliant' : 'flagged' }"))
        #expect(!javaScript.contains("select_1"))
    }

    /// A field whose whole value is one interpolation is the value, not a string built from it.
    @Test
    func aWholeFieldInterpolationKeepsItsType() throws {
        let body = Fixtures.evaluateStep + "\n" + """
        return:
          flag: "${evaluate.hasOwner}"
        """
        #expect(try Fixtures.emit(body, host: .claude).contains("return { flag: evaluate.hasOwner }"))
        #expect(try Fixtures.emit(body, host: .grok).contains("complete(#{ flag: evaluate.output.hasOwner });"))
    }

    // MARK: - Primitives

    private static let loopSpec = """
    steps:
      - id: items
        phase: Check
        kind: script
        run: "scripts/list.sh"
        emits: json
      - id: loop
        phase: Check
        kind: foreach
        over: "items.rows"
        as: row
        steps:
          - id: say
            phase: Check
            kind: log
            message: "row ${row.id}"
    return:
      ok: "done"
    """

    @Test
    func logAndForeachEmitOnBothHosts() throws {
        let body = Self.loopSpec
        #expect(try Fixtures.emit(body, host: .claude).contains("for (const row of items.rows) {"))
        #expect(try Fixtures.emit(body, host: .grok).contains("for row in items.output.rows {"))
        #expect(try Fixtures.emit(body, host: .claude).contains("log(`row ${row.id}`)"))
        #expect(try Fixtures.emit(body, host: .grok).contains("log(\"row \" + row.id);"))
    }

    private static let fanOutSpec = """
    steps:
      - id: fan
        phase: Check
        kind: parallel
        steps:
          - id: one
            phase: Check
            kind: agent
            prompt: "first"
          - id: two
            phase: Check
            kind: agent
            prompt: "second"
    return:
      ok: "done"
    """

    /// The one degradation Rec J names. It must be in the header, by name, and only on Grok.
    @Test
    func parallelDegradesOnGrokAndSaysSo() throws {
        let body = Self.fanOutSpec
        let rhai = try Fixtures.emit(body, host: .grok)
        #expect(rhai.contains("// degraded: parallel → sequential (Rhai has no parallel primitive)"))
        #expect(rhai.contains("let fan = [one, two];"))
        let javaScript = try Fixtures.emit(body, host: .claude)
        #expect(javaScript.contains("const fan = await parallel(["))
        #expect(!javaScript.contains("// degraded:"))
    }

    /// A shape the printer cannot express is a spec bug, not something to invent a form for.
    @Test
    func aNonAgentStepInsideParallelIsRefused() throws {
        let body = """
        steps:
          - id: fan
            phase: Check
            kind: pipeline
            steps:
              - id: say
                phase: Check
                kind: log
                message: "nope"
        return:
          ok: "done"
        """
        #expect(throws: EmitError.self) {
            _ = try Fixtures.emit(body, host: .claude)
        }
    }

    @Test
    func aFragmentIsQualifiedWithTheOwningPack() throws {
        let body = """
        steps:
          - id: triage
            phase: Check
            kind: fragment
            workflow: issue-triage
            with:
              bugId: "${args.bugId}"
        return:
          ok: "done"
        """
        #expect(try Fixtures.emit(body, host: .claude)
            .contains("const triage = await workflow('plan-lifecycle:issue-triage', { bugId: bugId })"))
        #expect(try Fixtures.emit(body, host: .grok)
            .contains("let triage = workflow(\"plan-lifecycle:issue-triage\", #{ bugId: bugId });"))
    }

    // MARK: - Step modifiers

    @Test
    func onNullValueRebindsRatherThanReturning() throws {
        let body = """
        steps:
          - id: evaluate
            phase: Check
            kind: agent
            prompt: "anything"
            on_null:
              value: "none"
        return:
          ok: "${evaluate}"
        """
        #expect(try Fixtures.emit(body, host: .claude).contains("let evaluate = await agent("))
        #expect(try Fixtures.emit(body, host: .claude).contains("if (!evaluate) evaluate = 'none'"))
        #expect(try Fixtures.emit(body, host: .grok)
            .contains("evaluate = #{ success: true, output: \"none\" };"))
    }

    // MARK: - Arguments

    private static let defaultedMeta = """
    meta:
      name: fixture
      description: "A spec with a defaulted argument."
    args:
      - name: vault
        type: string
        default: "."
    phases:
      - title: Check
    """

    private static let saySpec = """
    steps:
      - id: say
        phase: Check
        kind: log
        message: "at ${args.vault}"
    return:
      ok: "done"
    """

    @Test
    func anArgumentDefaultIsEmittedAsAHostLiteral() throws {
        let (body, meta) = (Self.saySpec, Self.defaultedMeta)
        #expect(try Fixtures.emit(body, host: .claude, meta: meta)
            .contains("const vault = (args && args.vault) ?? '.'"))
        #expect(try Fixtures.emit(body, host: .grok, meta: meta)
            .contains("let vault = if args == () || args.vault == () { \".\" } else { args.vault };"))
    }
}
