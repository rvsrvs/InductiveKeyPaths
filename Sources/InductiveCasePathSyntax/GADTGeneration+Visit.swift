import InductiveKeyPathSyntax
import SwiftSyntax

// MARK: - Shared fragment builders

extension GADTGeneration {
    /// The family-assoc argument list a case's struct is spelled with, e.g. `<Root, Value>`.
    ///
    /// Only the family associated types the case actually uses are supplied; intermediate and tail
    /// generics are left to the caller's context (they are method-generic or bound elsewhere).
    func structNameQualified(_ caseInfo: GADTCaseInfo) -> String {
        let used = caseInfo.usedGenericParams(enumGenericParams)
        let familyArgs = familyAssoc.filter { used.contains($0) }
        let args = familyArgs.isEmpty ? "" : "<\(familyArgs.joined(separator: ", "))>"
        return "\(namespace).\(caseInfo.structName)\(args)"
    }

    /// The `fold` arm label + closure type for a case, as seen from a conforming struct.
    ///
    /// A leaf case's arm takes the concrete leaf struct; a recursive case's arm takes `Self`. On the
    /// `.borrowed` path the arm parameter is `borrowing` (the case struct is `~Copyable`, Plan 3.1 D2).
    func foldArm(for caseInfo: GADTCaseInfo, selfType: String) -> String {
        "\(caseInfo.name): (\(caseParamOwnership)\(foldArmType(for: caseInfo, selfType: selfType))) -> R"
    }

    /// The closure-parameter type for a case's `fold` arm.
    func foldArmType(for caseInfo: GADTCaseInfo, selfType: String) -> String {
        caseInfo.kind == .leaf ? structNameQualified(caseInfo) : selfType
    }

    /// The visit-method name for a case: `visit` + PascalCase(caseName).
    func visitMethodName(for caseInfo: GADTCaseInfo) -> String {
        "visit\(caseInfo.name.upperCamelCased)"
    }

    /// The `Visitor` protocol requirement for a case's visit method.
    ///
    /// Leaf cases take the concrete leaf struct. Recursive cases are generic over each lifted tail
    /// (and any intermediate indices), with every `Inductive` index constrained to the family
    /// associated type via a where clause (`Tail.assoc == index`).
    func visitMethodRequirement(for caseInfo: GADTCaseInfo) -> String {
        let name = visitMethodName(for: caseInfo)
        let paramName = caseInfo.name
        if caseInfo.kind == .leaf {
            return "mutating func \(name)(_ \(paramName): \(caseParamOwnership)\(structNameQualified(caseInfo))) -> Result"
        }
        return visitMethodRequirementRecursive(caseInfo: caseInfo, name: name, paramName: paramName)
    }

    private func visitMethodRequirementRecursive(
        caseInfo: GADTCaseInfo,
        name: String,
        paramName: String
    ) -> String {
        let shape = GADTStructShape(caseInfo: caseInfo, generation: self)
        let used = caseInfo.usedGenericParams(enumGenericParams)
        let intermediates = used.filter { !familyAssoc.contains($0) }
        var methodGenerics = intermediates
        for tail in shape.tailParamNames {
            methodGenerics.append("\(tail): \(inductionBound)")
        }
        let genericClause = methodGenerics.isEmpty ? "" : "<\(methodGenerics.joined(separator: ", "))>"
        let structArgs = structTypeArguments(for: caseInfo, shape: shape)
        let structType = structArgs.isEmpty
            ? "\(namespace).\(caseInfo.structName)"
            : "\(namespace).\(caseInfo.structName)<\(structArgs.joined(separator: ", "))>"
        let whereClause = visitWhereClause(for: caseInfo)
        return "mutating func \(name)\(genericClause)(_ \(paramName): \(caseParamOwnership)\(structType)) -> Result\(whereClause)"
    }

    private func visitWhereClause(for caseInfo: GADTCaseInfo) -> String {
        var whereReqs: [String] = []
        for (slotIndex, slot) in caseInfo.inductiveSlots.enumerated() {
            let tailName = GADTGeneration.tailParamName(for: slot, slotIndex: slotIndex)
            for (position, index) in (slot.inductiveIndices ?? []).enumerated() {
                guard position < familyAssoc.count else { break }
                whereReqs.append("\(tailName).\(familyAssoc[position]) == \(index)")
            }
        }
        return whereReqs.isEmpty ? "" : " where \(whereReqs.joined(separator: ", "))"
    }

    /// The type arguments to spell a case's struct with inside a `Visitor` requirement: family
    /// assocs (the Visitor's own associated types), intermediates (method-generic), and tails.
    func structTypeArguments(for caseInfo: GADTCaseInfo, shape: GADTStructShape) -> [String] {
        let used = caseInfo.usedGenericParams(enumGenericParams)
        let directFieldTokens = Set(
            caseInfo.params
                .filter { $0.inductiveIndices == nil }
                .flatMap(\.typeIdentifierTokens)
        )
        let singleSlot = caseInfo.inductiveSlots.count == 1
        var args: [String] = []
        for assoc in familyAssoc where used.contains(assoc) {
            let onlyInSlots = !directFieldTokens.contains(assoc)
            if onlyInSlots, singleSlot {
                continue
            }
            args.append(assoc)
        }
        args.append(contentsOf: used.filter { !familyAssoc.contains($0) })
        args.append(contentsOf: shape.tailParamNames)
        return args
    }

    /// The struct-side binding for a family associated type in an `accept` where clause.
    ///
    /// A single-slot case whose family index is defined entirely by its tail exposes that index as a
    /// `typealias` (e.g. `typealias Value = Tail.Value`), so the struct still names it directly and
    /// the binding is the family-assoc name. A family index the case does not use at all is filtered
    /// out by the caller before this is reached; this asserts the case genuinely uses `assoc`.
    func structFamilyBinding(for caseInfo: GADTCaseInfo, assoc: String) -> String {
        precondition(
            caseInfo.usedGenericParams(enumGenericParams).contains(assoc),
            "structFamilyBinding called for an assoc the case does not use"
        )
        return assoc
    }
}
