import KeyPathAlgebra
import Testing
import TypeFamilies
@testable import InductiveKeyPath
@testable import TestFixtures

// swiftformat:disable redundantSelf

// MARK: - Extensional equality (~=) and partial order

//
// Phase 3: `componentKeyPaths` (string-based) assertions replaced by `~=` (components equality)
// and `isSuperpath`/`isSubpath` (components prefix). Direct constructions use `hopID: PathHopID`.
//
// `SelfHop` (from TypeFamilies) is the zero-byte identity token for `\.self` steps.
//
// Note on identity-hop cut-elimination:
// In Phase 3, identity hops (`SelfHop`) are included in `components`. A path through `\.self`
// has SelfHop in its components and is NOT extensionally equal to a path that skips the self step.
// Cut-elimination of identity hops is a Phase 5+ concern; these tests now verify the raw
// structural equality as reported by HopSequence.isPrefixOf.
//
// Four paths from GrandParent to Int (with/without intermediate self hops):
//   path1 — no identity hops: parent1 → base1 → i
//   path2 — identity hops in middle: parent1 → self → base1 → self → i
//   path3 — leading identity hop: self → parent1 → base1 → i
//   path4 — identity hops throughout: self → parent1 → self → base1 → self → i
//
// Phase 3 note: `#inductive` macro generates bare `XxxHop` names not in scope (hop tokens live as
// qualified members e.g. `GrandParent.Parent1Hop`). All `#inductive` calls are replaced by direct
// GADT construction; macro expansion correctness is tested in MacroExpansionTests.swift.

// MARK: - Helper builders (file-private)

private func gp1() -> InductiveKeyPath.Leaf<GrandParent, GrandParent> {
    InductiveKeyPath.Leaf(step: \GrandParent.self, hopID: PathHopID(SelfHop.self))
}

private func p1() -> InductiveKeyPath.Leaf<GrandParent, Parent1> {
    InductiveKeyPath.Leaf(step: \GrandParent.parent1, hopID: PathHopID(GrandParent.Parent1Hop.self))
}

private func b1() -> InductiveKeyPath.Branch<
    GrandParent,
    Parent1,
    InductiveKeyPath.Leaf<Parent1, Base1>
> {
    InductiveKeyPath.Branch(
        step: \GrandParent.parent1, hopID: PathHopID(GrandParent.Parent1Hop.self),
        tail: InductiveKeyPath.Leaf(step: \Parent1.base1, hopID: PathHopID(Parent1.Base1Hop.self))
    )
}

private func path1() -> InductiveKeyPath.Branch<
    GrandParent,
    Parent1,
    InductiveKeyPath.Branch<Parent1, Base1, InductiveKeyPath.Leaf<Base1, Int>>
> {
    InductiveKeyPath.Branch(
        step: \GrandParent.parent1, hopID: PathHopID(GrandParent.Parent1Hop.self),
        tail: InductiveKeyPath.Branch(
            step: \Parent1.base1, hopID: PathHopID(Parent1.Base1Hop.self),
            tail: InductiveKeyPath.Leaf(step: \Base1.i, hopID: PathHopID(Base1.IHop.self))
        )
    )
}

/// path with leading SelfHop: GrandParent.self → parent1 → base1 → i
private func pathSelf_p1_b1_i() -> InductiveKeyPath.Branch<
    GrandParent,
    GrandParent,
    InductiveKeyPath.Branch<
        GrandParent,
        Parent1,
        InductiveKeyPath.Branch<Parent1, Base1, InductiveKeyPath.Leaf<Base1, Int>>
    >
> {
    InductiveKeyPath.Branch(
        step: \GrandParent.self, hopID: PathHopID(SelfHop.self),
        tail: InductiveKeyPath.Branch(
            step: \GrandParent.parent1, hopID: PathHopID(GrandParent.Parent1Hop.self),
            tail: InductiveKeyPath.Branch(
                step: \Parent1.base1, hopID: PathHopID(Parent1.Base1Hop.self),
                tail: InductiveKeyPath.Leaf(step: \Base1.i, hopID: PathHopID(Base1.IHop.self))
            )
        )
    )
}

private func b3() -> InductiveKeyPath.Leaf<GrandParent, Base3> {
    InductiveKeyPath.Leaf(step: \GrandParent.base3, hopID: PathHopID(GrandParent.Base3Hop.self))
}

@Suite("InductiveKeyPath extensional equality and partial order")
struct ExtensionalMatchTests {
    // MARK: - Extensional equality via ~= (components match)

    @Test
    func noIdentity_paths_extensionallyEqualToThemselves() {
        let a = path1()
        let b = path1()
        #expect(a ~= b)
    }

    @Test
    func leadingIdentity_paths_extensionallyEqualToThemselves() {
        let a = pathSelf_p1_b1_i()
        let b = pathSelf_p1_b1_i()
        #expect(a ~= b)
    }

    @Test
    func crossType_directConstruction_selfEquality() {
        // Verify direct constructions using hopID are consistent with ~=.
        let a = path1()
        let b = path1()
        #expect(a ~= b)
        #expect(b ~= a)
    }

    @Test
    func differentComponentSequence_doesNotExtensionallyMatch() {
        // viaBase1 and viaBase2 differ in their second hop (Base1Hop vs Base2Hop)
        let viaBase1 = path1()
        let viaBase2 = InductiveKeyPath.Branch(
            step: \GrandParent.parent1, hopID: PathHopID(GrandParent.Parent1Hop.self),
            tail: InductiveKeyPath.Branch(
                step: \Parent1.base2, hopID: PathHopID(Parent1.Base2Hop.self),
                tail: InductiveKeyPath.Leaf(step: \Base2.i, hopID: PathHopID(Base2.IHop.self))
            )
        )
        let match = viaBase2 ~= viaBase1
        #expect(!match)
    }

    // MARK: - Extensional partial order (prefix relationship)

    @Test
    func extensionalSuperpath_reflexivity() {
        let a = path1()
        let b = path1()
        #expect(a ~= b)
    }

    @Test
    func extensionalSuperpath_prefixOrder() {
        let gp = gp1()
        let parent = p1()
        let base = b1()
        let i_id = pathSelf_p1_b1_i()

        // Phase 3: SelfHop is NOT a universal prefix. gp (SelfHop) is NOT a prefix of parent
        // (GrandParent.Parent1Hop). Cut-elimination of identity hops is Phase 5+.
        #expect(!gp.isSuperpath(of: parent)) // SelfHop ≠ Parent1Hop
        #expect(!gp.isSuperpath(of: base)) // SelfHop ≠ Parent1Hop
        #expect(!parent.isSuperpath(of: gp)) // Parent1Hop ≠ SelfHop
        #expect(parent.isSuperpath(of: base)) // p1 >=~ b1
        #expect(!base.isSuperpath(of: parent)) // !(b1 >=~ p1)

        // i_id starts with SelfHop, so it's NOT a superpath of parent (different first hop).
        #expect(!i_id.isSuperpath(of: parent))
        // gp starts with SelfHop; i_id also starts with SelfHop, so gp IS a superpath of i_id.
        #expect(gp.isSuperpath(of: i_id))
    }

    @Test
    func extensionalOrder_siblings_unrelated() {
        let p = p1()
        let base3 = b3()
        // Different first hops: Parent1Hop vs Base3Hop → neither is a prefix of the other
        #expect(!p.isSuperpath(of: base3))
        #expect(!base3.isSuperpath(of: p))
    }

    // MARK: - Operators (>=~, <=~, >~, <~)

    @Test
    func operators_greaterThanOrEqualMatch() {
        // Phase 3: gp (SelfHop) is NOT a prefix of parent (GrandParent.Parent1Hop).
        // Use the non-SelfHop chain for prefix tests.
        let parent = p1()
        let base = b1()
        #expect(!(gp1() >=~ parent)) // SelfHop ≠ Parent1Hop
        #expect(parent >=~ base)
        #expect(!(base >=~ parent))
        // SelfHop path is a prefix of itself.
        #expect(gp1() >=~ gp1())
    }

    @Test
    func operators_lessThanOrEqualMatch() {
        // Phase 3: parent (GrandParent.Parent1Hop) is NOT a subpath of gp (SelfHop).
        let parent = p1()
        let base = b1()
        #expect(base <=~ parent)
        #expect(!(parent <=~ gp1())) // SelfHop ≠ Parent1Hop
        #expect(!(parent <=~ base))
        // SelfHop path is a subpath of itself.
        #expect(gp1() <=~ gp1())
    }

    @Test
    func operators_strictGreaterThan() {
        let parent = p1()
        let base = b1()
        // Phase 3: SelfHop is NOT a prefix of Parent1Hop.
        #expect(!(gp1() >~ parent)) // SelfHop ≠ Parent1Hop
        #expect(!(gp1() >~ gp1())) // not strict (reflexive)
        // parent IS strictly > base (proper prefix).
        #expect(parent >~ base)
    }

    @Test
    func operators_strictLessThan() {
        let parent = p1()
        let base = b1()
        // Phase 3: Parent1Hop path is NOT < SelfHop path.
        #expect(!(parent <~ gp1())) // SelfHop ≠ Parent1Hop
        #expect(!(parent <~ parent)) // not strict
        // base IS strictly < parent (proper subpath).
        #expect(base <~ parent)
    }
}
