import Testing
import TypeFamilies

// MARK: - HopSequence prefix-law tests

//
// Law: StructuralNil is a prefix of any HopSequence (empty prefix).
// Law: StructuralProduct(id, tail).isPrefixOf(other) iff `other` starts with `id`
//      and `tail` is a prefix of the remainder.

/// PathHopID anchor objects.  Each final class provides a unique, stable
/// ObjectIdentifier for the duration of the process.
private enum HopIDs {
    final class Hop1: Sendable {}
    final class Hop2: Sendable {}
    static let id1: PathHopID = ObjectIdentifier(Hop1.self)
    static let id2: PathHopID = ObjectIdentifier(Hop2.self)
}

@Suite("HopSequence prefix laws")
struct HopSequenceLawTests {
    // MARK: StructuralNil prefix

    @Test("StructuralNil is prefix of StructuralNil")
    func nilIsPrefixOfNil() {
        #expect(StructuralNil().isPrefixOf(StructuralNil()))
    }

    @Test("StructuralNil is prefix of a one-hop sequence")
    func nilIsPrefixOfOneHop() {
        #expect(StructuralNil().isPrefixOf(StructuralProduct(HopIDs.id1, StructuralNil())))
    }

    // MARK: StructuralProduct prefix checks

    @Test("One-hop is NOT prefix of StructuralNil")
    func oneHopIsNotPrefixOfNil() {
        #expect(!StructuralProduct(HopIDs.id1, StructuralNil()).isPrefixOf(StructuralNil()))
    }

    @Test("One-hop is prefix of matching one-hop")
    func oneHopIsPrefixOfMatchingOneHop() {
        #expect(
            StructuralProduct(HopIDs.id1, StructuralNil())
                .isPrefixOf(StructuralProduct(HopIDs.id1, StructuralNil()))
        )
    }

    @Test("One-hop is NOT prefix of non-matching one-hop")
    func oneHopIsNotPrefixOfDifferentOneHop() {
        #expect(
            !StructuralProduct(HopIDs.id1, StructuralNil())
                .isPrefixOf(StructuralProduct(HopIDs.id2, StructuralNil()))
        )
    }

    @Test("One-hop is prefix of two-hop starting with the same ID (prefix law)")
    func oneHopIsPrefixOfTwoHopExtension() {
        let oneHop: StructuralProduct<PathHopID, StructuralNil> =
            StructuralProduct(HopIDs.id1, StructuralNil())
        let twoHop: StructuralProduct<PathHopID, StructuralProduct<PathHopID, StructuralNil>> =
            StructuralProduct(HopIDs.id1, StructuralProduct(HopIDs.id2, StructuralNil()))
        #expect(oneHop.isPrefixOf(twoHop))
    }
}
