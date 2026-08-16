import Foundation
import Yams

/// A host-independent JSON value. The schema validator works over this rather than over the
/// typed spec, so a shape error is reported as a schema violation instead of surfacing as a
/// `Decodable` failure with no path in it.
public enum JSONValue: Sendable, Equatable {
    case null
    case bool(Bool)
    case number(Double)
    case string(String)
    case array([JSONValue])
    case object([String: JSONValue])

    /// The JSON Schema `type` name of this value. Integral doubles report `integer` as well as
    /// `number`, which is why membership is tested with `matches(type:)` rather than by equality.
    public var typeName: String {
        switch self {
            case .null: "null"
            case .bool: "boolean"
            case .number: "number"
            case .string: "string"
            case .array: "array"
            case .object: "object"
        }
    }

    public func matches(type name: String) -> Bool {
        if name == "integer", case let .number(value) = self {
            return value.rounded() == value
        }
        return name == typeName
    }
}

/// Decoding is `Decodable` rather than `JSONSerialization` so no value in this file is ever
/// type-erased to `Any` — the project's lint rules prohibit it, and the typed form is shorter.
extension JSONValue: Decodable {
    public init(from decoder: any Decoder) throws {
        let container = try decoder.singleValueContainer()
        if container.decodeNil() {
            self = .null
        } else if let bool = try? container.decode(Bool.self) {
            self = .bool(bool)
        } else if let number = try? container.decode(Double.self) {
            self = .number(number)
        } else if let string = try? container.decode(String.self) {
            self = .string(string)
        } else if let array = try? container.decode([JSONValue].self) {
            self = .array(array)
        } else {
            self = try .object(container.decode([String: JSONValue].self))
        }
    }

    /// Decode from JSON data — used for the schema document itself.
    public static func decode(jsonData: Data) throws -> JSONValue {
        try JSONDecoder().decode(JSONValue.self, from: jsonData)
    }
}

extension JSONValue {
    /// Convert a composed Yams node. Tag resolution has already happened, so an unquoted `true`
    /// arrives tagged `bool` while a quoted `"true"` arrives tagged `str` — which is what lets the
    /// schema distinguish them.
    public static func from(node: Node) -> JSONValue {
        switch node {
            case .scalar:
                return fromScalar(node)
            case let .sequence(sequence):
                return .array(sequence.map(from(node:)))
            case let .mapping(mapping):
                var object: [String: JSONValue] = [:]
                for (key, value) in mapping {
                    object[key.string ?? ""] = from(node: value)
                }
                return .object(object)
            case .alias:
                // Anchors and aliases are rejected before this point; see Validator.
                return .null
        }
    }

    /// `node.tag` on a scalar is the *resolved* tag, so an unquoted `true` arrives as `bool` while
    /// a quoted `"true"` arrives as `str` — which is what lets the schema tell them apart.
    private static func fromScalar(_ node: Node) -> JSONValue {
        switch Tag.Name(rawValue: node.tag.rawValue) {
            case .null:
                .null
            case .bool:
                .bool(node.bool ?? false)
            case .int, .float:
                .number(node.int.map(Double.init) ?? node.float ?? 0)
            default:
                .string(node.string ?? "")
        }
    }
}
