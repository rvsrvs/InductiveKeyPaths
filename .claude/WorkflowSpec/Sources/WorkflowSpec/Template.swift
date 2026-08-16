import Foundation

/// A string-valued spec field, split into literal text and `${…}` interpolations — Rec H
/// productions 26 and 27.
public struct Template: Sendable, Equatable {
    public enum Segment: Sendable, Equatable {
        case text(String)
        case interpolation(Expression)
    }

    public let segments: [Segment]

    public var expressions: [Expression] {
        segments.compactMap {
            if case let .interpolation(expression) = $0 {
                expression
            } else {
                nil
            }
        }
    }

    /// True when the field is pure text — the case a printer can emit as a plain string literal.
    public var isLiteral: Bool {
        expressions.isEmpty
    }

    public static func parse(_ text: String) throws -> Template {
        var segments: [Segment] = []
        var literal = ""
        let characters = Array(text)
        var index = 0

        while index < characters.count {
            guard startsInterpolation(characters, at: index) else {
                literal.append(characters[index])
                index += 1
                continue
            }
            append(text: literal, to: &segments)
            literal = ""
            let (body, next) = try scanInterpolation(characters, from: index)
            try segments.append(.interpolation(ExpressionParser.parse(body)))
            index = next
        }
        append(text: literal, to: &segments)
        return Template(segments: segments)
    }

    private static func startsInterpolation(_ characters: [Character], at index: Int) -> Bool {
        characters[index] == "$" && index + 1 < characters.count && characters[index + 1] == "{"
    }

    private static func append(text literal: String, to segments: inout [Segment]) {
        guard !literal.isEmpty else { return }
        segments.append(.text(literal))
    }

    /// Scan from `${` to its closing `}`. Single-quoted string literals are respected so a `}`
    /// inside one does not close the interpolation; a nested `${` is rejected outright, because
    /// Rec H excludes it (unparseable without a real lexer, and no corpus site needs it).
    private static func scanInterpolation(_ characters: [Character], from start: Int) throws -> (String, Int) {
        var index = start + 2
        var body = ""
        var inString = false

        while index < characters.count {
            let character = characters[index]
            if character == "'" {
                inString.toggle()
            }
            if !inString {
                if character == "}" {
                    return (body, index + 1)
                }
                try rejectNesting(characters, at: index, from: start)
            }
            body.append(character)
            index += 1
        }
        throw ExpressionParseError(message: "unterminated '${' interpolation", offset: 0)
    }

    private static func rejectNesting(_ characters: [Character], at index: Int, from start: Int) throws {
        guard characters[index] == "$", index + 1 < characters.count, characters[index + 1] == "{" else { return }
        throw ExpressionParseError(
            message: "nested '${' is not in the grammar — restructure the step",
            offset: index - start
        )
    }
}
