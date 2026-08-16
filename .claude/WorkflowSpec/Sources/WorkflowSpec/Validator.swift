import Foundation
import Yams

/// The front end, in the order Rec J gives it: parse · lexical · schema · grammar · resolve.
///
/// The stages run in that order and stop at the first one that produces a diagnostic, because a
/// later stage's errors are noise once an earlier stage has failed — a spec that does not satisfy
/// the schema has no meaningful step DAG to resolve against.
public enum Validator {
    public struct Result: Sendable {
        public let spec: WorkflowSpec
        public let document: JSONValue
    }

    public static func validate(contentsOf url: URL, schema schemaURL: URL) throws -> Result {
        let path = url.path
        let text: String
        do {
            text = try String(contentsOf: url, encoding: .utf8)
        } catch {
            throw ValidationFailure(path: path, diagnostics: [
                Diagnostic(stage: .parse, location: "", message: "cannot read the spec: \(error.localizedDescription)"),
            ])
        }
        return try validate(text: text, path: path, schema: schemaURL)
    }

    public static func validate(text: String, path: String, schema schemaURL: URL) throws -> Result {
        let node = try compose(text: text, path: path)
        try stop(at: path, if: plainScalarDiagnostics(node: node, at: ""))

        let document = JSONValue.from(node: node)
        try stop(at: path, if: schemaValidator(at: schemaURL, path: path).validate(document))

        let spec = try decode(text: text, path: path)
        try stop(at: path, if: GrammarChecker.check(spec))

        return Result(spec: spec, document: document)
    }

    /// Stage 1. Composing (rather than decoding straight to the typed tree) is what keeps the
    /// scalar styles, which stage 2 needs.
    private static func compose(text: String, path: String) throws -> Node {
        do {
            guard let composed = try Yams.compose(yaml: text) else {
                throw ValidationFailure(path: path, diagnostics: [
                    Diagnostic(stage: .parse, location: "", message: "the spec is empty"),
                ])
            }
            return composed
        } catch let failure as ValidationFailure {
            throw failure
        } catch {
            throw ValidationFailure(path: path, diagnostics: [
                Diagnostic(stage: .parse, location: "", message: "YAML did not parse: \(error)"),
            ])
        }
    }

    private static func schemaValidator(at schemaURL: URL, path: String) throws -> SchemaValidator {
        do {
            return try SchemaValidator(schemaAt: schemaURL)
        } catch {
            throw ValidationFailure(path: path, diagnostics: [
                Diagnostic(
                    stage: .schema, location: "",
                    message: "cannot read the schema at \(schemaURL.path): \(error.localizedDescription)"
                ),
            ])
        }
    }

    /// Stage 4 — the typed tree the printers walk. The schema has already run, so a failure here
    /// is a gap between the schema and the model rather than an author's mistake.
    private static func decode(text: String, path: String) throws -> WorkflowSpec {
        do {
            return try YAMLDecoder().decode(WorkflowSpec.self, from: text)
        } catch {
            throw ValidationFailure(path: path, diagnostics: [
                Diagnostic(stage: .parse, location: "", message: "the spec did not decode: \(error)"),
            ])
        }
    }

    private static func stop(at path: String, if diagnostics: [Diagnostic]) throws {
        guard diagnostics.isEmpty else {
            throw ValidationFailure(path: path, diagnostics: diagnostics)
        }
    }

    /// Reject a plain scalar carrying a `${…}`. A ternary contains a colon-space, which YAML reads
    /// as a mapping separator in a plain scalar, so the parse would silently mean something else.
    /// Quoted and block scalars both satisfy the rule.
    private static func plainScalarDiagnostics(node: Node, at path: String) -> [Diagnostic] {
        switch node {
            case let .scalar(scalar):
                guard scalar.string.contains("${"), scalar.style == .plain else { return [] }
                return [lexical(path, "an unquoted scalar contains '${…}' — quote it, or use a block scalar (|- or >-)")]
            case let .sequence(sequence):
                return sequence.enumerated().flatMap { plainScalarDiagnostics(node: $1, at: "\(path)/\($0)") }
            case let .mapping(mapping):
                return mapping.flatMap { key, value in
                    plainScalarDiagnostics(node: value, at: "\(path)/\(key.string ?? "?")")
                }
            case .alias:
                // An anchor/alias makes the same subtree mean two things depending on where it is
                // read from, which the resolver cannot check. Say so rather than silently flattening.
                return [lexical(path, "YAML anchors and aliases are not part of the spec format")]
        }
    }

    private static func lexical(_ path: String, _ message: String) -> Diagnostic {
        Diagnostic(stage: .lexical, location: path, message: message)
    }
}
