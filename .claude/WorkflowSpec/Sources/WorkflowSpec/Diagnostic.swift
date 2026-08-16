import Foundation

/// One validation failure. `location` is a JSON-Pointer-ish path into the spec
/// (`/steps/1/branch/0/when`) so a reader can find the offending line without a line number,
/// which YAML round-tripping would not reliably give us.
public struct Diagnostic: Sendable, Equatable, CustomStringConvertible {
    public enum Stage: String, Sendable {
        case parse
        case lexical
        case schema
        case grammar
        case resolve
    }

    public let stage: Stage
    public let location: String
    public let message: String

    public init(stage: Stage, location: String, message: String) {
        self.stage = stage
        self.location = location
        self.message = message
    }

    public var description: String {
        let where_ = location.isEmpty ? "<document>" : location
        return "[\(stage.rawValue)] \(where_): \(message)"
    }
}

/// Thrown when validation produces at least one diagnostic.
public struct ValidationFailure: Error, CustomStringConvertible {
    public let path: String
    public let diagnostics: [Diagnostic]

    public init(path: String, diagnostics: [Diagnostic]) {
        self.path = path
        self.diagnostics = diagnostics
    }

    public var description: String {
        diagnostics.map { "\(path): \($0)" }.joined(separator: "\n")
    }
}
