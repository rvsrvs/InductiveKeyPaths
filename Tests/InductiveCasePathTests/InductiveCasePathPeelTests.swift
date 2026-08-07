import InductiveCasePath
import Testing
import TypeFamilies

// MARK: - CasePath structural path algebra tests

//
// Phase 3: the `@GADT`-emitted peel primitives (`_firstComponent`/`_dropFirstThen`/`_checkPrefix`)
// are no longer generated — they depended on `name: StaticString` which is removed. The structural
// path algebra now uses `HopSequence.isPrefixOf` on `components`.
//
// Color/Pixel defined in InductiveCasePathTests.swift (same test module).
//

@Suite("InductiveCasePath structural path algebra (HopSequence)")
struct InductiveCasePathPeelTests {
    // colored — Leaf(Pixel → Color)           → 1-hop, PathHopID(Pixel.ColoredHop.self)
    // red     — Leaf(Color → Int)             → 1-hop, PathHopID(Color.RedHop.self)
    // full    — Branch(Pixel → Color → Int)   → 2-hop

    private let coloredLeaf = InductiveCasePath.Leaf<Pixel, Color>(
        casePath: \Pixel.Cases.colored, hopID: PathHopID(Pixel.ColoredHop.self)
    )
    private let full = InductiveCasePath.Branch(
        casePath: \Pixel.Cases.colored,
        hopID: PathHopID(Pixel.ColoredHop.self),
        tail: InductiveCasePath.Leaf<Color, Int>(
            casePath: \Color.Cases.red, hopID: PathHopID(Color.RedHop.self)
        )
    )

    @Test
    func leaf_components_isPrefixOfItself() {
        #expect(coloredLeaf.components.isPrefixOf(coloredLeaf.components))
    }

    @Test
    func branch_components_isPrefixOfItself() {
        #expect(full.components.isPrefixOf(full.components))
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

    @Test
    func leaf_isPrefixOf_branch() {
        // Leaf components are a structural prefix of branch components
        // when they share the same first hop.
        #expect(coloredLeaf.components.isPrefixOf(full.components))
    }

    @Test
    func branch_isNotPrefix_of_leaf() {
        #expect(!full.components.isPrefixOf(coloredLeaf.components))
    }
}
