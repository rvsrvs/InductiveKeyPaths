import SwiftSyntax

// MARK: - BorrowedWitness `#if` evaluation (pure / injectable)

// Pinned policy for `@BorrowedWitness` protocol-member collection (plan D1):
// supported condition AST is only bare `true`/`false`, identifier `EMBEDDED_SWIFT`,
// and prefix-`!` of that identifier. Unknown / compound conditions are **inactive**.
// Production expansion passes `activeFlags` from the expansion unit when available;
// full-Swift package builds default to `[]` (`EMBEDDED_SWIFT` unset).

/// Whether a single `#if` / `#elseif` condition is active under `activeFlags`.
/// - Parameter condition: Clause condition; `nil` means `#else` (always active when reached).
public func isIfConfigConditionActive(
    _ condition: ExprSyntax?,
    activeFlags: Set<String>
) -> Bool {
    guard let condition else {
        // `#else` — selected only when prior clauses were inactive (caller walks in order).
        return true
    }
    return isSupportedConditionActive(condition.trimmed, activeFlags: activeFlags)
}

/// First-active clause members (source order), recursing into nested `IfConfigDecl`.
public func activeDeclsFromMemberBlock(
    _ members: MemberBlockItemListSyntax,
    activeFlags: Set<String>
) -> [DeclSyntax] {
    var result: [DeclSyntax] = []
    for item in members {
        appendActiveDecls(from: item.decl, activeFlags: activeFlags, into: &result)
    }
    return result
}

// MARK: - Internals

private func appendActiveDecls(
    from decl: DeclSyntax,
    activeFlags: Set<String>,
    into result: inout [DeclSyntax]
) {
    if let ifConfig = decl.as(IfConfigDeclSyntax.self) {
        for clause in ifConfig.clauses
            where isIfConfigConditionActive(clause.condition, activeFlags: activeFlags)
        {
            if let elements = clause.elements?.as(MemberBlockItemListSyntax.self) {
                for nested in elements {
                    appendActiveDecls(from: nested.decl, activeFlags: activeFlags, into: &result)
                }
            }
            return
        }
        return
    }
    result.append(decl)
}

/// Evaluate a non-nil condition under the supported AST only.
private func isSupportedConditionActive(_ condition: ExprSyntax, activeFlags: Set<String>) -> Bool {
    // Boolean literals: `true` / `false`
    if let boolLit = condition.as(BooleanLiteralExprSyntax.self) {
        return boolLit.literal.tokenKind == .keyword(.true)
    }

    // Bare identifier: `EMBEDDED_SWIFT` (or legacy `true`/`false` as DeclReference)
    if let ref = condition.as(DeclReferenceExprSyntax.self) {
        let name = ref.baseName.text
        if name == "true" {
            return true
        }
        if name == "false" {
            return false
        }
        if name == "EMBEDDED_SWIFT" {
            return activeFlags.contains("EMBEDDED_SWIFT")
        }
        // Unknown identifier → inactive
        return false
    }

    // Prefix `!EMBEDDED_SWIFT` (and `!true` / `!false` if written that way)
    if let prefix = condition.as(PrefixOperatorExprSyntax.self),
       prefix.operator.text == "!"
    {
        let inner = prefix.expression.trimmed
        if let ref = inner.as(DeclReferenceExprSyntax.self) {
            let name = ref.baseName.text
            if name == "true" {
                return false
            }
            if name == "false" {
                return true
            }
            if name == "EMBEDDED_SWIFT" {
                return !activeFlags.contains("EMBEDDED_SWIFT")
            }
        }
        if let boolLit = inner.as(BooleanLiteralExprSyntax.self) {
            let isTrue = boolLit.literal.tokenKind == .keyword(.true)
            return !isTrue
        }
        // Unsupported operand of `!` → inactive
        return false
    }

    // Compound / unsupported (&&, ||, os(...), parenthesized forms, …) → inactive
    return false
}
