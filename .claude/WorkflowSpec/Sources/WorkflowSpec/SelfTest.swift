import Foundation

/// The accept/reject corpus for the front end, runnable as `workflow-emit --selftest`.
///
/// It lives in the library rather than in a SwiftPM test target on purpose: this project's build
/// rules route every `swift build` / `swift test` through the Xcode MCP tools, and a check nobody
/// can run from `spec-gate.sh` is a check that rots. A3 adds the golden-file suite alongside the
/// printers, where a real test target earns its keep.
///
/// Every rejected case below is a row of Rec H's Excluded table or one of its lexical rules — the
/// half people forget to test.
public enum SelfTest {
    public static var caseCount: Int {
        cases.count
    }

    public static func run(schema schemaURL: URL) -> [String] {
        cases.compactMap { testCase in
            let text = spec(testCase.body)
            do {
                _ = try Validator.validate(text: text, path: "<selftest:\(testCase.name)>", schema: schemaURL)
                return testCase.accepts ? nil : "\(testCase.name): expected rejection, but it validated"
            } catch let failure as ValidationFailure {
                guard testCase.accepts else { return nil }
                return "\(testCase.name): expected acceptance, got \(failure.diagnostics)"
            } catch {
                return "\(testCase.name): unexpected error \(error)"
            }
        }
    }

    private struct Case {
        let name: String
        let accepts: Bool
        /// The `steps:`/`return:` tail of a spec; the header is constant.
        let body: String
    }

    private static func spec(_ body: String) -> String {
        """
        meta:
          name: selftest
          description: "A minimal spec used by workflow-emit --selftest."
        args:
          - name: bugId
            type: string
            required: true
        phases:
          - title: Check
        \(body)
        """
    }

    /// The step every case builds on: a script step that emits JSON, so field access is legal.
    private static let evaluateStep = """
    steps:
      - id: evaluate
        phase: Check
        kind: script
        run: "scripts/eval.sh ${args.bugId}"
        emits: json
    """

    private static func returning(_ expression: String) -> String {
        "\(evaluateStep)\nreturn:\n  action: \"\(expression)\"\n"
    }

    private static let cases: [Case] = [
        // Accepted — the productions, exercised one clause at a time.
        Case(name: "field access", accepts: true, body: returning("${evaluate.state}")),
        Case(name: "argument access", accepts: true, body: returning("${args.bugId}")),
        Case(name: "comparison", accepts: true, body: returning("${evaluate.count > 2}")),
        Case(name: "boolean composition", accepts: true, body: returning("${!evaluate.ok && evaluate.n <= 3}")),
        Case(name: "arithmetic", accepts: true, body: returning("${evaluate.n + 1 - 2 * 3 / 4}")),
        Case(name: "string concatenation", accepts: true, body: returning("${'bug ' + args.bugId}")),
        Case(name: "ternary", accepts: true, body: returning("${evaluate.state == 'ok' ? 'yes' : 'no'}")),
        Case(name: "nested ternary in a branch", accepts: true, body: returning(
            "${evaluate.a ? (evaluate.b ? 'x' : 'y') : 'z'}"
        )),
        Case(name: "literal text with no interpolation", accepts: true, body: returning("plain text")),
        Case(name: "parenthesised grouping", accepts: true, body: returning("${(evaluate.a || evaluate.b) && true}")),
        Case(name: "block scalar carrying an interpolation", accepts: true, body: """
        steps:
          - id: evaluate
            phase: Check
            kind: script
            run: "scripts/eval.sh"
            emits: json
          - id: write_label
            phase: Check
            kind: agent
            prompt: |-
              Write ${evaluate.state == 'compliant' ? 'compliance-ok' : 'needs-actionability'}
              and report the outcome.
            emits: json
        return:
          ok: "${write_label.ok}"
        """),
        Case(name: "branch may name its own step", accepts: true, body: """
        steps:
          - id: evaluate
            phase: Check
            kind: script
            run: "scripts/eval.sh"
            emits: json
            branch:
              - when: "evaluate.state == 'error'"
                return:
                  action: error
            on_null:
              return:
                action: error
        return:
          action: "${evaluate.state}"
        """),

        // Rejected — Rec H's Excluded table, one row at a time.
        Case(name: "hyphenated step id", accepts: false, body: """
        steps:
          - id: eval-uate
            phase: Check
            kind: script
            run: "scripts/eval.sh"
            emits: json
        return:
          action: done
        """),
        Case(name: "misspelled kind", accepts: false, body: """
        steps:
          - id: evaluate
            phase: Check
            kind: sriptc
            run: "scripts/eval.sh"
        return:
          action: done
        """),
        Case(name: "unquoted plain scalar with an interpolation", accepts: false, body: """
        steps:
          - id: evaluate
            phase: Check
            kind: script
            run: scripts/eval.sh ${args.bugId}
            emits: json
        return:
          action: done
        """),
        Case(name: "function call", accepts: false, body: returning("${length(evaluate.state)}")),
        Case(name: "indexing", accepts: false, body: returning("${evaluate.items[0]}")),
        Case(name: "null coalescing", accepts: false, body: returning("${evaluate.state ?? 'x'}")),
        Case(name: "modulo", accepts: false, body: returning("${evaluate.n % 2}")),
        Case(name: "assignment", accepts: false, body: returning("${evaluate.n = 2}")),
        Case(name: "double-quoted string literal in an expression", accepts: false, body: """
        \(evaluateStep)
        return:
          action: >-
            ${evaluate.state == "ok"}
        """),
        Case(name: "nested interpolation", accepts: false, body: returning("${evaluate.${args.bugId}}")),
        Case(name: "undeclared argument", accepts: false, body: returning("${args.nope}")),
        Case(name: "unknown root", accepts: false, body: returning("${env.HOME}")),
        Case(name: "undeclared phase", accepts: false, body: """
        steps:
          - id: evaluate
            phase: Nowhere
            kind: script
            run: "scripts/eval.sh"
            emits: json
        return:
          action: done
        """),
        Case(name: "duplicate step id", accepts: false, body: """
        steps:
          - id: evaluate
            phase: Check
            kind: script
            run: "scripts/a.sh"
            emits: json
          - id: evaluate
            phase: Check
            kind: script
            run: "scripts/b.sh"
            emits: json
        return:
          action: done
        """),
        Case(name: "forward reference", accepts: false, body: """
        steps:
          - id: first
            phase: Check
            kind: script
            run: "scripts/a.sh ${second.value}"
            emits: json
          - id: second
            phase: Check
            kind: script
            run: "scripts/b.sh"
            emits: json
        return:
          action: done
        """),
        Case(name: "self reference in an inbound template", accepts: false, body: """
        steps:
          - id: evaluate
            phase: Check
            kind: script
            run: "scripts/a.sh ${evaluate.state}"
            emits: json
        return:
          action: done
        """),
        Case(name: "field access on a step that emits text", accepts: false, body: """
        steps:
          - id: evaluate
            phase: Check
            kind: agent
            prompt: "Summarise the bug."
            emits: text
        return:
          action: "${evaluate.state}"
        """),
        Case(name: "script step with no run", accepts: false, body: """
        steps:
          - id: evaluate
            phase: Check
            kind: script
            emits: json
        return:
          action: done
        """),
        Case(name: "unknown step key", accepts: false, body: """
        steps:
          - id: evaluate
            phase: Check
            kind: script
            run: "scripts/a.sh"
            retries: 3
        return:
          action: done
        """),
        Case(name: "empty return block", accepts: false, body: "\(evaluateStep)\nreturn: {}\n"),
    ]
}
