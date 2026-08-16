import Foundation
import WorkflowSpec

// workflow-emit — the spec front end's command line.
//
// A2 ships `--validate` (and `--selftest`, which is what proves the grammar checker rejects what
// Rec H excludes). A3 adds `--host claude|grok`, printing a dialect from the same validated tree.

let usage = """
usage: workflow-emit --host claude|grok <spec.workflow.yaml> [--schema <workflow.json>]
       workflow-emit --validate <spec.workflow.yaml> [--schema <workflow.json>]
       workflow-emit --selftest [--schema <workflow.json>]

  --host <name>       validate one *.workflow.yaml and print the named host's dialect on stdout:
                      `claude` prints JavaScript, `grok` prints Rhai. Exit 1 with diagnostics on
                      stderr when the spec does not validate or the printer refuses a shape.
  --validate <spec>   parse, schema-check, grammar-check and resolve one *.workflow.yaml.
                      Exit 0 when it is clean; 1 with diagnostics on stderr when it is not.
  --schema <path>     the JSON Schema to validate against. Defaults to $HARNESS_WORKFLOW_SCHEMA,
                      else schemas/workflow.json found by walking up from this binary.
  --selftest          run the built-in accept/reject corpus for the closed grammar.
  --version           print the emitter's version and exit. `harness doctor --emitter`
                      runs this to prove the binary builds before `harness sync` needs it.
"""

/// Locate `schemas/workflow.json`. The wrappers pass `--schema` explicitly; the search exists so
/// the binary is usable by hand, in the tree and from an installed pack alike.
func locateSchema(explicit: String?) -> URL? {
    if let explicit {
        return URL(fileURLWithPath: explicit)
    }
    if let fromEnvironment = ProcessInfo.processInfo.environment["HARNESS_WORKFLOW_SCHEMA"] {
        return URL(fileURLWithPath: fromEnvironment)
    }
    var directory = URL(fileURLWithPath: CommandLine.arguments[0]).resolvingSymlinksInPath()
        .deletingLastPathComponent()
    for _ in 0 ..< 8 {
        let candidate = directory.appendingPathComponent("schemas/workflow.json")
        if FileManager.default.fileExists(atPath: candidate.path) {
            return candidate
        }
        let parent = directory.deletingLastPathComponent()
        if parent.path == directory.path {
            break
        }
        directory = parent
    }
    return nil
}

func report(_ error: any Error) -> Never {
    FileHandle.standardError.write(Data("\(error)\n".utf8))
    exit(1)
}

var arguments = Array(CommandLine.arguments.dropFirst())
var mode: String?
var specPath: String?
var schemaPath: String?
var hostName: String?

while !arguments.isEmpty {
    let argument = arguments.removeFirst()
    switch argument {
        case "--validate":
            mode = "validate"
            guard !arguments.isEmpty else {
                FileHandle.standardError.write(Data("workflow-emit: --validate needs a spec path\n\(usage)\n".utf8))
                exit(2)
            }
            specPath = arguments.removeFirst()
        case "--selftest":
            mode = "selftest"
        case "--schema":
            guard !arguments.isEmpty else {
                FileHandle.standardError.write(Data("workflow-emit: --schema needs a path\n\(usage)\n".utf8))
                exit(2)
            }
            schemaPath = arguments.removeFirst()
        case "--host":
            mode = "host"
            guard arguments.count >= 2 else {
                FileHandle.standardError.write(
                    Data("workflow-emit: --host needs a host and a spec path\n\(usage)\n".utf8)
                )
                exit(2)
            }
            hostName = arguments.removeFirst()
            specPath = arguments.removeFirst()
        case "-V", "--version":
            // `harness doctor --emitter` asserts this: `harness sync` shells out to the
            // emitter, so "it builds, and it says which one it is" is the precondition
            // sync has no way to check for itself once it is mid-run (Rec J, B6).
            print("workflow-emit \(WorkflowSpec.version)")
            exit(0)
        case "-h", "--help":
            print(usage)
            exit(0)
        default:
            FileHandle.standardError.write(Data("workflow-emit: unknown argument '\(argument)'\n\(usage)\n".utf8))
            exit(2)
    }
}

guard let mode else {
    FileHandle.standardError.write(Data("\(usage)\n".utf8))
    exit(2)
}

guard let schemaURL = locateSchema(explicit: schemaPath) else {
    FileHandle.standardError.write(
        Data("workflow-emit: cannot locate schemas/workflow.json — pass --schema\n".utf8)
    )
    exit(2)
}

switch mode {
    case "validate":
        guard let specPath else { exit(2) }
        do {
            let result = try Validator.validate(contentsOf: URL(fileURLWithPath: specPath), schema: schemaURL)
            print("ok: \(specPath) — \(result.spec.meta.name), \(result.spec.steps.count) step(s)")
        } catch {
            report(error)
        }
    case "host":
        guard let specPath, let hostName else { exit(2) }
        guard let host = WorkflowHost(rawValue: hostName) else {
            let names = WorkflowHost.allCases.map(\.rawValue).joined(separator: "|")
            FileHandle.standardError.write(Data("workflow-emit: unknown host '\(hostName)' — expected \(names)\n".utf8))
            exit(2)
        }
        do {
            let text = try Emitter.emit(
                contentsOf: URL(fileURLWithPath: specPath), host: host, schema: schemaURL
            )
            FileHandle.standardOutput.write(Data(text.utf8))
        } catch {
            report(error)
        }
    case "selftest":
        let failures = SelfTest.run(schema: schemaURL)
        for failure in failures {
            FileHandle.standardError.write(Data("FAIL: \(failure)\n".utf8))
        }
        if failures.isEmpty {
            print("ok: \(SelfTest.caseCount) grammar and schema cases")
            exit(0)
        }
        exit(1)
    default:
        exit(2)
}
