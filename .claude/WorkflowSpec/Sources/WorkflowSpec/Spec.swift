import Foundation

/// The decoded spec. Typed rather than a generic tree, so A3's printers walk named fields and the
/// schema check (which runs first) is what catches shape errors.
public struct WorkflowSpec: Sendable, Decodable, Equatable {
    /// The emitter's own version, printed by `workflow-emit --version`.
    ///
    /// It is the *printer's* version, not the schema's: `harness sync` regenerates every
    /// `.rhai` from the specs, so a printer change with no spec change still changes the
    /// generated tree, and `harness doctor --emitter` is where that becomes visible.
    /// Bump it whenever `Emit/` changes what it prints.
    public static let version = "0.1.0"

    public let meta: Meta
    public let args: [Argument]
    public let phases: [Phase]
    public let steps: [Step]
    public let `return`: [String: String]

    enum CodingKeys: String, CodingKey {
        case meta, args, phases, steps, `return`
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        meta = try container.decode(Meta.self, forKey: .meta)
        args = try container.decodeIfPresent([Argument].self, forKey: .args) ?? []
        phases = try container.decode([Phase].self, forKey: .phases)
        steps = try container.decode([Step].self, forKey: .steps)
        `return` = try container.decode([String: String].self, forKey: .return)
    }

    public struct Meta: Sendable, Decodable, Equatable {
        public let name: String
        public let description: String
        public let whenToUse: String?
        public let pack: String?
    }

    public struct Argument: Sendable, Decodable, Equatable {
        public let name: String
        public let type: String
        public let required: Bool?
        /// `default` is schema-typed as "anything", so it is carried as a `JSONValue` rather than
        /// a typed field — A3's printers emit it as a host literal and never inspect it.
        public let `default`: JSONValue?

        enum CodingKeys: String, CodingKey { case name, type, required, `default` }
    }

    public struct Phase: Sendable, Decodable, Equatable {
        public let title: String
        public let detail: String?
    }

    /// The closed primitive set (Rec A). `branch`, `return` and `on_null` are step *fields*, not
    /// kinds — `complete` does not exist.
    public enum Kind: String, Sendable, Decodable, Equatable {
        case script, agent, log, foreach, parallel, pipeline, fragment
    }

    public struct OnNull: Sendable, Decodable, Equatable {
        public let `return`: [String: String]?
        public let value: String?
    }

    public struct Branch: Sendable, Decodable, Equatable {
        public let when: String
        public let `return`: [String: String]?
        public let steps: [Step]?
    }

    public struct Step: Sendable, Decodable, Equatable {
        public let id: String
        public let kind: Kind
        public let phase: String?
        public let label: String?
        public let run: String?
        public let prompt: String?
        public let message: String?
        public let workflow: String?
        public let with: [String: String]?
        public let over: String?
        public let `as`: String?
        public let steps: [Step]?
        public let capability: String?
        public let emits: String?
        public let onNull: OnNull?
        public let branch: [Branch]?
        /// An opaque JSON object handed to the host verbatim. No expression may reference it; the
        /// printers re-print it as a host literal and never read a key out of it.
        public let schema: JSONValue?

        enum CodingKeys: String, CodingKey {
            case id, kind, phase, label, run, prompt, message, workflow, with, over
            case `as`, steps, capability, emits, branch, schema
            case onNull = "on_null"
        }

        /// Templates evaluated *before* the step runs — so they may not reference the step itself.
        public var inboundTemplates: [(field: String, text: String)] {
            var fields: [(String, String)] = []
            if let run {
                fields.append(("run", run))
            }
            if let prompt {
                fields.append(("prompt", prompt))
            }
            if let message {
                fields.append(("message", message))
            }
            if let label {
                fields.append(("label", label))
            }
            for (key, value) in (with ?? [:]).sorted(by: { $0.key < $1.key }) {
                fields.append(("with/\(key)", value))
            }
            return fields
        }
    }
}
