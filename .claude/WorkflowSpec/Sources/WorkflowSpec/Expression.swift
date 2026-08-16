import Foundation

/// The parsed form of a spec expression — Rec H productions 1–25.
///
/// There is deliberately no node here that the closed production list does not name: no call, no
/// index, no assignment. Adding one is an edit to Rec H, the schema and both printers, in that
/// order (Rec H, "This list is closed").
public indirect enum Expression: Sendable, Equatable {
    case string(String)
    case number(Double)
    case boolean(Bool)
    case null
    /// Production 21: `Root ( "." Field )*`.
    case path(root: String, fields: [String])
    /// Production 14: `"!" Unary | "-" Unary`.
    case unary(op: String, operand: Expression)
    /// Productions 4–13, all left-associative.
    case binary(op: String, lhs: Expression, rhs: Expression)
    /// Production 3, right-associative.
    case ternary(condition: Expression, whenTrue: Expression, whenFalse: Expression)
    /// Production 15: `"(" Expression ")"`, kept so a printer can reproduce the author's grouping.
    case group(Expression)

    /// Every `Path` in the tree, in source order — what the resolver checks against the step DAG.
    public var paths: [(root: String, fields: [String])] {
        switch self {
            case .string, .number, .boolean, .null:
                []
            case let .path(root, fields):
                [(root, fields)]
            case let .unary(_, operand):
                operand.paths
            case let .binary(_, lhs, rhs):
                lhs.paths + rhs.paths
            case let .ternary(condition, whenTrue, whenFalse):
                condition.paths + whenTrue.paths + whenFalse.paths
            case let .group(inner):
                inner.paths
        }
    }
}

/// A parse failure carrying the offset into the expression text, so a caller can point at it.
public struct ExpressionParseError: Error, CustomStringConvertible {
    public let message: String
    public let offset: Int
    public var description: String {
        "\(message) (at offset \(offset))"
    }
}

// MARK: - Lexer

struct Token: Equatable {
    enum Kind: Equatable {
        case identifier(String)
        case number(Double)
        case string(String)
        case symbol(String)
    }

    let kind: Kind
    let offset: Int
}

enum ExpressionLexer {
    /// The whole of the permitted operator set (Rec H): fourteen operators and one accessor.
    /// Two-character forms are listed first so the longest match wins.
    static let symbols = ["==", "!=", "<=", ">=", "&&", "||", "<", ">", "!", "+", "-", "*", "/", "?", ":", ".", "(", ")"]

    static func tokenize(_ text: String) throws -> [Token] {
        let characters = Array(text)
        var tokens: [Token] = []
        var index = 0

        while index < characters.count {
            if characters[index].isWhitespace {
                index += 1
                continue
            }
            let (token, next) = try scanToken(characters, at: index)
            tokens.append(token)
            index = next
        }
        return tokens
    }

    /// One token, and the index just past it. Every branch is a production of Rec H's lexical
    /// layer; the final `throw` is what makes the operator set closed rather than merely stated.
    private static func scanToken(_ characters: [Character], at index: Int) throws -> (Token, Int) {
        let character = characters[index]
        if character == "'" {
            let (literal, next) = try scanString(characters, from: index)
            return (Token(kind: .string(literal), offset: index), next)
        }
        if character.isNumber {
            let (value, next) = try scanNumber(characters, from: index)
            return (Token(kind: .number(value), offset: index), next)
        }
        if isIdentifierStart(character) {
            let end = endOfIdentifier(characters, from: index)
            return (Token(kind: .identifier(String(characters[index ..< end])), offset: index), end)
        }
        guard let symbol = symbols.first(where: { matches(characters, at: index, $0) }) else {
            throw outsideOperatorSet(character, at: index)
        }
        return (Token(kind: .symbol(symbol), offset: index), index + symbol.count)
    }

    private static func outsideOperatorSet(_ character: Character, at index: Int) -> ExpressionParseError {
        ExpressionParseError(
            message: "'\(character)' is outside the closed operator set "
                + "(== != < > <= >= && || ! + - * / ?: and .)",
            offset: index
        )
    }

    /// Production 25: Identifier → [A-Za-z_][A-Za-z0-9_]*
    private static func isIdentifierStart(_ character: Character) -> Bool {
        character.isLetter || character == "_"
    }

    private static func endOfIdentifier(_ characters: [Character], from start: Int) -> Int {
        var end = start
        while end < characters.count, characters[end].isLetter || characters[end].isNumber || characters[end] == "_" {
            end += 1
        }
        return end
    }

    private static func matches(_ characters: [Character], at index: Int, _ symbol: String) -> Bool {
        let wanted = Array(symbol)
        guard index + wanted.count <= characters.count else { return false }
        return Array(characters[index ..< (index + wanted.count)]) == wanted
    }

    /// Production 17 — single quotes only; the outer YAML scalar owns the double quotes, and there
    /// is no escape sequence, because a second quoting layer is a second thing to get wrong.
    private static func scanString(_ characters: [Character], from start: Int) throws -> (String, Int) {
        var index = start + 1
        var literal = ""
        while index < characters.count, characters[index] != "'" {
            literal.append(characters[index])
            index += 1
        }
        guard index < characters.count else {
            throw ExpressionParseError(message: "unterminated string literal", offset: start)
        }
        return (literal, index + 1)
    }

    /// Production 18. A leading `-` is unary minus (14), not part of the literal, so it is not
    /// scanned here — that keeps `1-2` from lexing as `1` followed by `-2`.
    private static func scanNumber(_ characters: [Character], from start: Int) throws -> (Double, Int) {
        var index = start
        while index < characters.count, characters[index].isNumber {
            index += 1
        }
        if index < characters.count, characters[index] == ".",
           index + 1 < characters.count, characters[index + 1].isNumber
        {
            index += 1
            while index < characters.count, characters[index].isNumber {
                index += 1
            }
        }
        let text = String(characters[start ..< index])
        guard let value = Double(text) else {
            throw ExpressionParseError(message: "'\(text)' is not a number literal", offset: start)
        }
        return (value, index)
    }
}

// MARK: - Parser

/// A recursive-descent parser whose functions are Rec H's productions, one for one, in the order
/// the list gives them — which is also the precedence table.
public struct ExpressionParser {
    private let tokens: [Token]
    private var index = 0

    public static func parse(_ text: String) throws -> Expression {
        var parser = try ExpressionParser(tokens: ExpressionLexer.tokenize(text))
        guard !parser.tokens.isEmpty else {
            throw ExpressionParseError(message: "empty expression", offset: 0)
        }
        let expression = try parser.parseExpression()
        if parser.index < parser.tokens.count {
            throw ExpressionParseError(
                message: "unexpected trailing input",
                offset: parser.tokens[parser.index].offset
            )
        }
        return expression
    }

    /// 2. Expression → Ternary
    private mutating func parseExpression() throws -> Expression {
        try parseTernary()
    }

    /// 3. Ternary → Or | Or "?" Expression ":" Expression   (right-associative)
    private mutating func parseTernary() throws -> Expression {
        let condition = try parseBinary(level: 0)
        guard consume(symbol: "?") else { return condition }
        let whenTrue = try parseExpression()
        guard consume(symbol: ":") else {
            throw ExpressionParseError(message: "expected ':' to complete the ternary", offset: currentOffset)
        }
        let whenFalse = try parseExpression()
        return .ternary(condition: condition, whenTrue: whenTrue, whenFalse: whenFalse)
    }

    /// Productions 4–13. The table *is* the precedence table, loosest binding first.
    private static let levels: [[String]] = [
        ["||"], ["&&"], ["==", "!="], ["<=", ">=", "<", ">"], ["+", "-"], ["*", "/"],
    ]

    private mutating func parseBinary(level: Int) throws -> Expression {
        guard level < Self.levels.count else { return try parseUnary() }
        var lhs = try parseBinary(level: level + 1)
        while let op = peekSymbol(in: Self.levels[level]) {
            index += 1
            let rhs = try parseBinary(level: level + 1)
            lhs = .binary(op: op, lhs: lhs, rhs: rhs)
        }
        return lhs
    }

    /// 14. Unary → Primary | "!" Unary | "-" Unary
    private mutating func parseUnary() throws -> Expression {
        if let op = peekSymbol(in: ["!", "-"]) {
            index += 1
            return try .unary(op: op, operand: parseUnary())
        }
        return try parsePrimary()
    }

    /// 15. Primary → Literal | Path | "(" Expression ")"
    private mutating func parsePrimary() throws -> Expression {
        guard index < tokens.count else {
            throw ExpressionParseError(message: "expression ends early", offset: currentOffset)
        }
        let token = tokens[index]
        switch token.kind {
            case let .string(literal):
                index += 1
                return .string(literal)
            case let .number(value):
                index += 1
                return .number(value)
            case let .identifier(name):
                index += 1
                return try parseIdentifier(name)
            case let .symbol(symbol) where symbol == "(":
                index += 1
                return try .group(parseGroupBody())
            case let .symbol(symbol):
                throw ExpressionParseError(message: "'\(symbol)' cannot start an expression", offset: token.offset)
        }
    }

    /// Productions 19 and 20 — the three keyword literals are lexically identifiers, so they are
    /// separated from a `Path` root here rather than in the lexer.
    private mutating func parseIdentifier(_ name: String) throws -> Expression {
        switch name {
            case "true": .boolean(true)
            case "false": .boolean(false)
            case "null": .null
            default: try parsePath(root: name)
        }
    }

    /// The tail of production 15's `"(" Expression ")"`, with the opening paren already consumed.
    private mutating func parseGroupBody() throws -> Expression {
        let inner = try parseExpression()
        guard consume(symbol: ")") else {
            throw ExpressionParseError(message: "expected ')'", offset: currentOffset)
        }
        return inner
    }

    /// 21–24. Path → Root ( "." Field )* — dotted access only, never [...].
    private mutating func parsePath(root: String) throws -> Expression {
        var fields: [String] = []
        while consume(symbol: ".") {
            guard index < tokens.count, case let .identifier(field) = tokens[index].kind else {
                throw ExpressionParseError(message: "expected a field name after '.'", offset: currentOffset)
            }
            index += 1
            fields.append(field)
        }
        return .path(root: root, fields: fields)
    }

    // MARK: - Token helpers

    private var currentOffset: Int {
        index < tokens.count ? tokens[index].offset : (tokens.last.map { $0.offset + 1 } ?? 0)
    }

    private func peekSymbol(in candidates: [String]) -> String? {
        guard index < tokens.count, case let .symbol(symbol) = tokens[index].kind,
              candidates.contains(symbol) else { return nil }
        return symbol
    }

    private mutating func consume(symbol: String) -> Bool {
        guard peekSymbol(in: [symbol]) != nil else { return false }
        index += 1
        return true
    }
}
