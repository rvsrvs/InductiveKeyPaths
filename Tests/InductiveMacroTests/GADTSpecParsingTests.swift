import InductiveCasePathSyntax
import SwiftSyntax
import Testing

// MARK: - GADTSpecParsingTests

/// White-box unit tests for the pure `@GADT` spec-parsing helpers on `EnumDeclSyntax`:
/// `Inductive` slot detection, index extraction, case classification, per-case used-generics
/// tracking, and strict-positivity detection. These exercise the SwiftSyntax traversal directly,
/// independent of the macro expansion.
@Suite("GADT spec parsing")
struct GADTSpecParsingTests {
    /// Parses a source string into an `EnumDeclSyntax`, failing the test if it is not an enum.
    private func enumDecl(_ source: String) throws -> EnumDeclSyntax {
        let decl = DeclSyntax(stringLiteral: source)
        return try #require(decl.as(EnumDeclSyntax.self))
    }

    /// A key-path-shaped signature classifies `leaf` as leaf and `branch` as inductive, and
    /// extracts the `Inductive<Next, Value>` slot's indices.
    @Test
    func classifiesLeafAndInductiveCases_andExtractsIndices() throws {
        let decl = try enumDecl(
            """
            enum Signature<Root, Next, Value>: KeyPathAccessing {
                case leaf(KeyPath<Root, Value>)
                case branch(step: KeyPath<Root, Next>, tail: Inductive<Next, Value>)
            }
            """
        )
        let cases = decl.gadtCases
        #expect(cases.map(\.name) == ["leaf", "branch"])

        let leaf = cases[0]
        #expect(leaf.kind == .leaf)
        #expect(leaf.inductiveSlots.isEmpty)

        let branch = cases[1]
        #expect(branch.kind == .inductive)
        #expect(branch.inductiveSlots.count == 1)
        #expect(branch.inductiveSlots[0].inductiveIndices == ["Next", "Value"])
    }

    /// A case with two `Inductive` slots (a tree node) classifies as multi-recursive and each slot's
    /// indices are extracted independently.
    @Test
    func classifiesMultiRecursiveCase() throws {
        let decl = try enumDecl(
            """
            enum Signature<Value>: TreeReducible {
                case leaf(Value)
                case node(left: Inductive<Value>, right: Inductive<Value>)
            }
            """
        )
        let node = try #require(decl.gadtCases.first { $0.name == "node" })
        #expect(node.kind == .multiRecursive)
        #expect(node.inductiveSlots.count == 2)
        #expect(node.inductiveSlots.allSatisfy { $0.inductiveIndices == ["Value"] })
    }

    /// A bare `Inductive` (no generic arguments) is detected as a slot with an empty index list.
    @Test
    func detectsBareInductiveSlot() throws {
        let decl = try enumDecl(
            """
            enum Signature: DomainProtocol {
                case wrap(child: Inductive)
            }
            """
        )
        let wrap = try #require(decl.gadtCases.first)
        #expect(wrap.kind == .inductive)
        #expect(wrap.inductiveSlots[0].inductiveIndices == [])
    }

    /// A user type merely prefixed `Inductive…` is not mistaken for the marker.
    @Test
    func doesNotMistakePrefixedTypeForMarker() throws {
        let decl = try enumDecl(
            """
            enum Signature<Value>: DomainProtocol {
                case wrap(child: InductiveThing<Value>)
            }
            """
        )
        let wrap = try #require(decl.gadtCases.first)
        #expect(wrap.kind == .leaf)
        #expect(wrap.inductiveSlots.isEmpty)
    }

    /// Each case reports only the spec-enum generic parameters it actually references, so unused
    /// indices are dropped from that case's generated struct.
    @Test
    func tracksUsedGenericParamsPerCase() throws {
        let decl = try enumDecl(
            """
            enum Signature<Root, Next, Value>: KeyPathAccessing {
                case leaf(KeyPath<Root, Value>)
                case branch(step: KeyPath<Root, Next>, tail: Inductive<Next, Value>)
            }
            """
        )
        let generics = decl.gadtGenericParams
        #expect(generics == ["Root", "Next", "Value"])

        let cases = decl.gadtCases
        // leaf mentions Root and Value but not Next.
        #expect(cases[0].usedGenericParams(generics) == ["Root", "Value"])
        // branch mentions all three.
        #expect(cases[1].usedGenericParams(generics) == ["Root", "Next", "Value"])
    }

    /// An `Inductive` in a strictly positive position produces no negative-position offenders.
    @Test
    func positivePositionInductive_isNotFlagged() throws {
        let decl = try enumDecl(
            """
            enum Signature<Next, Value>: KeyPathAccessing {
                case branch(step: KeyPath<Root, Next>, tail: Inductive<Next, Value>)
            }
            """
        )
        #expect(decl.gadtNegativePositionInductiveTypes.isEmpty)
    }

    /// An `Inductive` inside a function-argument position is flagged as a negative-position offender.
    @Test
    func negativePositionInductive_isFlagged() throws {
        let decl = try enumDecl(
            """
            enum Signature<Value>: DomainProtocol {
                case bad(handler: (Inductive<Value>) -> Void)
            }
            """
        )
        #expect(decl.gadtNegativePositionInductiveTypes.count == 1)
    }
}
