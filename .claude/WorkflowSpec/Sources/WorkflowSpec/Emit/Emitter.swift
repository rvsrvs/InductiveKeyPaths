import CryptoKit
import Foundation

/// The two back ends. Steps 1–4 of Rec J's pipeline are shared (`Validator`); this is step 5.
public enum WorkflowHost: String, Sendable, CaseIterable {
    case claude
    case grok

    /// The extension of the file this host reads.
    public var fileExtension: String {
        switch self {
            case .claude: "js"
            case .grok: "rhai"
        }
    }

    /// The wrapper that drives this back end, for the provenance header.
    public var wrapperName: String {
        switch self {
            case .claude: "claude.sh"
            case .grok: "grok.sh"
        }
    }
}

/// What the provenance header records, plus the one piece of host-independent policy the printers
/// need: where a `kind: script` step's `run:` is rooted.
public struct EmitOptions: Sendable {
    /// The shell expression the emitted command `cd`s into before running `run:`. `run:` is
    /// pack-relative (schema), so this is the pack root as the *generated file* must compute it.
    public static let defaultPackRoot = "$(git rev-parse --show-toplevel)/.claude"

    /// The emitter's own version, printed in the header. Bump it when a printer's output changes.
    public static let version = "0.1.0"

    public var sourceName: String
    public var specSHA: String
    public var packRoot: String

    public init(sourceName: String, specSHA: String, packRoot: String = EmitOptions.defaultPackRoot) {
        self.sourceName = sourceName
        self.specSHA = specSHA
        self.packRoot = packRoot
    }

    /// The header's `spec sha` — the first seven hex digits of the SHA-256 of the spec's bytes.
    /// Seven because that is what `harness doctor --sync-drift` compares and what git-shaped ids
    /// read as; the full digest is one `shasum` away when a collision ever matters.
    public static func shortSHA(of data: Data) -> String {
        let digest = SHA256.hash(data: data)
        return String(digest.map { String(format: "%02x", $0) }.joined().prefix(7))
    }
}

/// A shape the printers decline rather than guess at. Every case names the spec construct and what
/// to do instead, because "the emitter refused" is only useful if it says what would be accepted.
public struct EmitError: Error, CustomStringConvertible {
    public let location: String
    public let message: String

    public var description: String {
        "cannot emit \(location): \(message)"
    }
}

public enum Emitter {
    /// Print one validated spec for one host.
    public static func emit(_ spec: WorkflowSpec, host: WorkflowHost, options: EmitOptions) throws -> String {
        let dialect: Dialect = switch host {
            case .claude: JavaScriptDialect(options: options)
            case .grok: RhaiDialect(options: options)
        }
        return try Walker(spec: spec, dialect: dialect, options: options).run()
    }

    /// Validate and print in one call — the whole of Rec J's front end plus one back end.
    public static func emit(contentsOf url: URL, host: WorkflowHost, schema schemaURL: URL) throws -> String {
        let data = try Data(contentsOf: url)
        let result = try Validator.validate(contentsOf: url, schema: schemaURL)
        let options = EmitOptions(
            sourceName: url.lastPathComponent,
            specSHA: EmitOptions.shortSHA(of: data)
        )
        return try emit(result.spec, host: host, options: options)
    }
}
