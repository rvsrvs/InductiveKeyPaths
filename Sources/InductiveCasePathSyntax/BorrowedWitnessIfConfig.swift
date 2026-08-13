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
    if let literal = condition.booleanLiteralActivity {
        return literal
    }
    if let named = condition.identifierFlagActivity(activeFlags: activeFlags) {
        return named
    }
    if let negated = condition.negatedFlagActivity(activeFlags: activeFlags) {
        return negated
    }
    return false
}

private extension ExprSyntax {
    var booleanLiteralActivity: Bool? {
        guard let boolLit = self.as(BooleanLiteralExprSyntax.self) else { return nil }
        return boolLit.literal.tokenKind == .keyword(.true)
    }

    func identifierFlagActivity(activeFlags: Set<String>) -> Bool? {
        guard let ref = self.as(DeclReferenceExprSyntax.self) else { return nil }
        switch ref.baseName.text {
            case "true": return true
            case "false": return false
            case "EMBEDDED_SWIFT": return activeFlags.contains("EMBEDDED_SWIFT")
            default: return false
        }
    }

    func negatedFlagActivity(activeFlags: Set<String>) -> Bool? {
        guard let prefix = self.as(PrefixOperatorExprSyntax.self), prefix.operator.text == "!" else {
            return nil
        }
        let inner = prefix.expression.trimmed
        if let named = inner.identifierFlagActivity(activeFlags: activeFlags) {
            return !named
        }
        if let literal = inner.booleanLiteralActivity {
            return !literal
        }
        return false
    }
}
