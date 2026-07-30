import InductiveCasePath
import Testing
import TypeFamilies

// MARK: - CasePath peel primitive & structural path algebra tests

//
// Phase 2 (Plan `2026-07-28-existential-free-zero-heap-gadt-specification-erased-walk`): the
// `@GADT`-emitted peel (`_firstComponent`/`_dropFirstThen`/`_checkPrefix`) and the structural
// `isSuperpath`/`isSubpath` are generated for the case-path family too. These pin the walk on concrete
// `InductiveCasePath.Leaf`/`Branch` values without materialising a `componentKeyPaths` array.

@Suite("InductiveCasePath peel primitive & structural path algebra")
struct InductiveCasePathPeelTests {
    // colored — Leaf(Pixel → Color)              → ["colored"]
    // red     — Leaf(Color → Int)                → ["red"]
    // full    — Branch(Pixel → Color → Int)      → ["colored", "red"]
    private let coloredLeaf = InductiveCasePath.Leaf<Pixel, Color>(casePath: \Pixel.Cases.colored, name: "colored")
    private let full = InductiveCasePath.Branch(
        casePath: \Pixel.Cases.colored,
        name: "colored",
        tail: InductiveCasePath.Leaf<Color, Int>(casePath: \Color.Cases.red, name: "red")
    )

    @Test
    func firstComponent_headName() {
        #expect(coloredLeaf._firstComponent == "colored")
        #expect(full._firstComponent == "colored")
    }

    @Test
    func dropFirstThen_branch_yieldsConcreteTailHead() {
        #expect(full._dropFirstThen { $0._firstComponent } == "red")
    }

    @Test
    func superpath_properPrefix_true() {
        // The 1-hop `Pixel → Color` leaf is a prefix of the 2-hop `Pixel → Color → Int` branch.
        #expect(coloredLeaf.isSuperpath(of: full))
    }

    @Test
    func superpath_longerIsNotPrefixOfShorter_false() {
        #expect(!full.isSuperpath(of: coloredLeaf))
    }

    @Test
    func subpath_isInverse() {
        #expect(full.isSubpath(of: coloredLeaf))
        #expect(full.isSubpath(of: full)) // reflexive
    }
}
