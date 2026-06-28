import InductiveKeyPath
import MacroTesting
import MacroTestUtils
import Testing

// MARK: - Fixture types

struct Base1 { var i: Int = 0; var s: String = "0" }
struct Base2 { var i: Int = 1; var s: String = "1" }
struct Base3 { var i: Int = 2; var s: String = "2" }
struct Parent1 { var base1: Base1; var base2: Base2; var i: Int = 3 }
struct GrandParent { var base3: Base3; var parent1: Parent1; var i: Int = 3 }
struct GreatGrandParent { var grandParent: GrandParent }
struct Ancestor { var greatGrandParent: GreatGrandParent }
struct PrimalAncestor { var ancestor: Ancestor }

// MARK: - Expansion tests (white-box)

// Guarded so cross-compilation targets that cannot load the impl library skip these.
#if canImport(InductiveKeyPathMacros)
import InductiveKeyPathMacros

@Suite(
    "InductiveMacro expansion",
    .macros([InductiveMacro.self], record: RecordingUtilities.recordMode)
)
struct InductiveMacroExpansionTests {

    @Test func leaf() {
        assertMacro {
            "#inductive(\\Base1.i)"
        } expansion: {
            "InductiveKeyPath(keyPath: \\Base1.i)"
        }
    }

    @Test func twoComponents() {
        assertMacro {
            "#inductive(\\Parent1.base1.i)"
        } expansion: {
            "InductiveKeyPath(\\Parent1.base1, \\.i)"
        }
    }

    @Test func threeComponents() {
        assertMacro {
            "#inductive(\\GrandParent.parent1.base1.i)"
        } expansion: {
            "InductiveKeyPath(\\GrandParent.parent1, \\.base1, InductiveKeyPath(keyPath: \\.i))"
        }
    }

    @Test func sixComponents_triggersRecursiveTail() {
        assertMacro {
            "#inductive(\\PrimalAncestor.ancestor.greatGrandParent.grandParent.parent1.base1.i)"
        } expansion: {
            "InductiveKeyPath(\\PrimalAncestor.ancestor, \\.greatGrandParent, InductiveKeyPath(\\.grandParent, \\.parent1, InductiveKeyPath(\\.base1, \\.i)))"
        }
    }

    // 7 components: three nested levels, the deepest terminating in a leaf.
    // Verifies the generate() recursive case steps by 2 at every level.
    @Test func sevenComponents_twoComponentTail() {
        assertMacro {
            "#inductive(\\PrimalAncestor.ancestor.greatGrandParent.grandParent.parent1.base1.s.dummy)"
        } expansion: {
            "InductiveKeyPath(\\PrimalAncestor.ancestor, \\.greatGrandParent, InductiveKeyPath(\\.grandParent, \\.parent1, InductiveKeyPath(\\.base1, \\.s, InductiveKeyPath(keyPath: \\.dummy))))"
        }
    }

    // Run once with MACRO_TESTING_RECORD=missing to capture the exact visual
    // diagnostic string (source line + arrow markers + 🛑 message).
    @Test func missingRootType_emitsDiagnostic() {
        assertMacro {
            "#inductive(\\.parent1.base1.i)"
        } diagnostics: {
            """
            #inductive(\\.parent1.base1.i)
            ╰─ 🛑 #inductive requires an explicit root type, e.g. \\GrandParent.parent1 not \\.parent1
            """
        }
    }
}

#endif

// MARK: - Runtime tests (black-box)

struct InductiveMacroRuntimeTests {

    @Test func leaf_equalsManualLeaf() {
        let ikp: InductiveKeyPath<Base1, Never, Int> = #inductive(\Base1.i)
        let expected = InductiveKeyPath<Base1, Never, Int>(keyPath: \Base1.i)
        #expect(expected.isEqual(to: ikp))
    }

    @Test func twoComponents_equalsManual() {
        let ikp: InductiveKeyPath<Parent1, Base1, Int> = #inductive(\Parent1.base1.i)
        let expected = InductiveKeyPath(\Parent1.base1, \Base1.i)
        #expect(expected.isEqual(to: ikp))
    }

    @Test func threeComponents_equalsManual() {
        let ikp: InductiveKeyPath<GrandParent, Parent1, Int> = #inductive(\GrandParent.parent1.base1.i)
        let expected = InductiveKeyPath(\GrandParent.parent1, \Parent1.base1, InductiveKeyPath(keyPath: \Base1.i))
        #expect(expected.isEqual(to: ikp))
    }

    @Test func sixComponents_deepChain() {
        let ikp: InductiveKeyPath<PrimalAncestor, Ancestor, Int> = #inductive(\PrimalAncestor.ancestor.greatGrandParent.grandParent.parent1.base1.i)
        let expected = InductiveKeyPath(
            \PrimalAncestor.ancestor,
            \Ancestor.greatGrandParent,
            InductiveKeyPath(
                \GreatGrandParent.grandParent,
                \GrandParent.parent1,
                InductiveKeyPath(\Parent1.base1, \Base1.i)
            )
        )
        #expect(expected.isEqual(to: ikp))
    }
}

// MARK: - keyPath property tests

@Suite("InductiveKeyPath.keyPath")
struct InductiveKeyPathKeyPathTests {

    // MARK: Leaf

    @Test func leaf_returnsStoredKeyPath() {
        let ikp = InductiveKeyPath<Base1, Never, Int>(keyPath: \Base1.i)
        #expect(ikp.keyPath == \Base1.i)
    }

    @Test func leaf_string_returnsStoredKeyPath() {
        let ikp = InductiveKeyPath<Base1, Never, String>(keyPath: \Base1.s)
        #expect(ikp.keyPath == \Base1.s)
    }

    // MARK: Two components

    @Test func twoComponents_matchesAppendedKeyPath() {
        let ikp = InductiveKeyPath(\Parent1.base1, \Base1.i)
        let expected = (\Parent1.base1).appending(path: \Base1.i)
        #expect(ikp.keyPath == expected)
    }

    @Test func twoComponents_readsCorrectValue() {
        let parent = Parent1(base1: Base1(i: 42, s: "hello"), base2: Base2(), i: 0)
        let ikp = InductiveKeyPath(\Parent1.base1, \Base1.i)
        #expect(parent[keyPath: ikp.keyPath] == 42)
    }

    // MARK: Three components

    @Test func threeComponents_matchesAppendedKeyPath() {
        let ikp = InductiveKeyPath(\GrandParent.parent1, \Parent1.base1, InductiveKeyPath(keyPath: \Base1.i))
        let expected = (\GrandParent.parent1)
            .appending(path: \Parent1.base1)
            .appending(path: \Base1.i)
        #expect(ikp.keyPath == expected)
    }

    @Test func threeComponents_readsCorrectValue() {
        let gp = GrandParent(
            base3: Base3(),
            parent1: Parent1(base1: Base1(i: 99, s: "x"), base2: Base2(), i: 0),
            i: 0
        )
        let ikp = InductiveKeyPath(\GrandParent.parent1, \Parent1.base1, InductiveKeyPath(keyPath: \Base1.i))
        #expect(gp[keyPath: ikp.keyPath] == 99)
    }

    // MARK: Four components

    @Test func fourComponents_readsCorrectValue() {
        let ggp = GreatGrandParent(grandParent: GrandParent(
            base3: Base3(),
            parent1: Parent1(base1: Base1(i: 7, s: "seven"), base2: Base2(), i: 0),
            i: 0
        ))
        let ikp = InductiveKeyPath(
            \GreatGrandParent.grandParent,
            \GrandParent.parent1,
            InductiveKeyPath(\Parent1.base1, \Base1.s)
        )
        #expect(ggp[keyPath: ikp.keyPath] == "seven")
    }

    // MARK: Five components

    @Test func fiveComponents_readsCorrectValue() {
        let ancestor = Ancestor(greatGrandParent: GreatGrandParent(grandParent: GrandParent(
            base3: Base3(),
            parent1: Parent1(base1: Base1(i: 0, s: "deep"), base2: Base2(), i: 0),
            i: 0
        )))
        let ikp = InductiveKeyPath(
            \Ancestor.greatGrandParent,
            \GreatGrandParent.grandParent,
            InductiveKeyPath(
                \GrandParent.parent1,
                \Parent1.base1,
                InductiveKeyPath(keyPath: \Base1.s)
            )
        )
        #expect(ancestor[keyPath: ikp.keyPath] == "deep")
    }

    // MARK: Six components (tail-recursive)

    @Test func sixComponents_readsCorrectValue() {
        let root = PrimalAncestor(ancestor: Ancestor(greatGrandParent: GreatGrandParent(
            grandParent: GrandParent(
                base3: Base3(),
                parent1: Parent1(base1: Base1(i: 123, s: "z"), base2: Base2(), i: 0),
                i: 0
            )
        )))
        let ikp = InductiveKeyPath(
            \PrimalAncestor.ancestor,
            \Ancestor.greatGrandParent,
            InductiveKeyPath(
                \GreatGrandParent.grandParent,
                \GrandParent.parent1,
                InductiveKeyPath(\Parent1.base1, \Base1.i)
            )
        )
        #expect(root[keyPath: ikp.keyPath] == 123)
    }

    // MARK: Macro-produced chains

    @Test func macroLeaf_keyPathEqualsPlainKeyPath() {
        let ikp: InductiveKeyPath<Base1, Never, Int> = #inductive(\Base1.i)
        #expect(ikp.keyPath == \Base1.i)
    }

    @Test func macroTwoComponents_readsCorrectValue() {
        let parent = Parent1(base1: Base1(i: 55, s: "hi"), base2: Base2(), i: 0)
        let ikp: InductiveKeyPath<Parent1, Base1, Int> = #inductive(\Parent1.base1.i)
        #expect(parent[keyPath: ikp.keyPath] == 55)
    }

    @Test func macroThreeComponents_readsCorrectValue() {
        let gp = GrandParent(
            base3: Base3(),
            parent1: Parent1(base1: Base1(i: 77, s: "q"), base2: Base2(), i: 0),
            i: 0
        )
        let ikp: InductiveKeyPath<GrandParent, Parent1, Int> = #inductive(\GrandParent.parent1.base1.i)
        #expect(gp[keyPath: ikp.keyPath] == 77)
    }

    @Test func macroSixComponents_readsCorrectValue() {
        let root = PrimalAncestor(ancestor: Ancestor(greatGrandParent: GreatGrandParent(
            grandParent: GrandParent(
                base3: Base3(),
                parent1: Parent1(base1: Base1(i: 9, s: "nine"), base2: Base2(), i: 0),
                i: 0
            )
        )))
        let ikp: InductiveKeyPath<PrimalAncestor, Ancestor, Int> = #inductive(\PrimalAncestor.ancestor.greatGrandParent.grandParent.parent1.base1.i)
        #expect(root[keyPath: ikp.keyPath] == 9)
    }

    // MARK: Type erasure

    @Test func keyPath_erasesNextType() {
        // The type of keyPath must be KeyPath<Root, Value> regardless of depth.
        let twoHop: InductiveKeyPath<Parent1, Base1, Int> = InductiveKeyPath(\Parent1.base1, \Base1.i)
        let erased: KeyPath<Parent1, Int> = twoHop.keyPath
        let parent = Parent1(base1: Base1(i: 11, s: ""), base2: Base2(), i: 0)
        #expect(parent[keyPath: erased] == 11)
    }
}

// MARK: - Partial order tests (isSuperpath / isSubpath / >=, <=, >, <)

// Fixture paths used throughout this suite:
//   gp1 = #inductive(\GrandParent.self)            → identity, zero components
//   b3  = #inductive(\GrandParent.base3)           → [\GrandParent.base3]
//   p1  = #inductive(\GrandParent.parent1)         → [\GrandParent.parent1]
//   b1  = #inductive(\GrandParent.parent1.base1)   → [\GrandParent.parent1, \Parent1.base1]
//   i   = #inductive(\GrandParent.parent1.base1.i) → [\GrandParent.parent1, \Parent1.base1, \Base1.i]

@Suite("InductiveKeyPath partial order (isSuperpath / isSubpath)")
struct InductiveKeyPathPartialOrderTests {

    // MARK: componentKeyPaths

    @Test func identity_hasEmptyComponents() {
        let gp1 = InductiveKeyPath<GrandParent, Never, GrandParent>(keyPath: \GrandParent.self)
        #expect(gp1.componentKeyPaths.isEmpty)
    }

    @Test func leaf_hasOneComponent() {
        let p1 = InductiveKeyPath<GrandParent, Never, Parent1>(keyPath: \GrandParent.parent1)
        #expect(p1.componentKeyPaths == [\GrandParent.parent1])
    }

    @Test func twoHop_hasTwoComponents() {
        let b1 = InductiveKeyPath(\GrandParent.parent1, \Parent1.base1)
        #expect(b1.componentKeyPaths == [\GrandParent.parent1, \Parent1.base1])
    }

    @Test func threeHop_hasThreeComponents() {
        let i = InductiveKeyPath(\GrandParent.parent1, \Parent1.base1, InductiveKeyPath(keyPath: \Base1.i))
        #expect(i.componentKeyPaths == [\GrandParent.parent1, \Parent1.base1, \Base1.i])
    }

    // MARK: Reflexivity: every path is its own superpath and subpath

    @Test func reflexivity() {
        let gp1: InductiveKeyPath<GrandParent, Never, GrandParent> = #inductive(\GrandParent.self)
        let b3: InductiveKeyPath<GrandParent, Never, Base3>        = #inductive(\GrandParent.base3)
        let p1: InductiveKeyPath<GrandParent, Never, Parent1>      = #inductive(\GrandParent.parent1)
        let b1: InductiveKeyPath<GrandParent, Parent1, Base1>      = #inductive(\GrandParent.parent1.base1)
        let i:  InductiveKeyPath<GrandParent, Parent1, Int>        = #inductive(\GrandParent.parent1.base1.i)
        #expect(gp1 >= gp1)
        #expect(b3.isSuperpath(of: b3))
        #expect(p1.isSuperpath(of: p1))
        #expect(b1.isSuperpath(of: b1))
        #expect(i.isSuperpath(of: i))
    }

    // MARK: gp1 (identity) is superpath of all

    @Test func identity_isSuperpath_of_b3() {
        let gp1: InductiveKeyPath<GrandParent, Never, GrandParent> = #inductive(\GrandParent.self)
        let b3: InductiveKeyPath<GrandParent, Never, Base3>        = #inductive(\GrandParent.base3)
        #expect(gp1.isSuperpath(of: b3))
    }

    @Test func identity_isSuperpath_of_p1() {
        let gp1: InductiveKeyPath<GrandParent, Never, GrandParent> = #inductive(\GrandParent.self)
        let p1: InductiveKeyPath<GrandParent, Never, Parent1>      = #inductive(\GrandParent.parent1)
        #expect(gp1.isSuperpath(of: p1))
    }

    @Test func identity_isSuperpath_of_b1() {
        let gp1: InductiveKeyPath<GrandParent, Never, GrandParent> = #inductive(\GrandParent.self)
        let b1: InductiveKeyPath<GrandParent, Parent1, Base1>      = #inductive(\GrandParent.parent1.base1)
        #expect(gp1.isSuperpath(of: b1))
    }

    @Test func identity_isSuperpath_of_i() {
        let gp1: InductiveKeyPath<GrandParent, Never, GrandParent> = #inductive(\GrandParent.self)
        let i: InductiveKeyPath<GrandParent, Parent1, Int>         = #inductive(\GrandParent.parent1.base1.i)
        #expect(gp1.isSuperpath(of: i))
    }

    // MARK: p1 is superpath of b1 and i, not of b3

    @Test func p1_isSuperpath_of_b1() {
        let p1: InductiveKeyPath<GrandParent, Never, Parent1> = #inductive(\GrandParent.parent1)
        let b1: InductiveKeyPath<GrandParent, Parent1, Base1> = #inductive(\GrandParent.parent1.base1)
        #expect(p1.isSuperpath(of: b1))
    }

    @Test func p1_isSuperpath_of_i() {
        let p1: InductiveKeyPath<GrandParent, Never, Parent1> = #inductive(\GrandParent.parent1)
        let i:  InductiveKeyPath<GrandParent, Parent1, Int>   = #inductive(\GrandParent.parent1.base1.i)
        #expect(p1.isSuperpath(of: i))
    }

    @Test func p1_isNotSuperpath_of_b3() {
        let p1: InductiveKeyPath<GrandParent, Never, Parent1> = #inductive(\GrandParent.parent1)
        let b3: InductiveKeyPath<GrandParent, Never, Base3>   = #inductive(\GrandParent.base3)
        #expect(!p1.isSuperpath(of: b3))
    }

    // MARK: b1 is superpath of i, not of p1 or b3

    @Test func b1_isSuperpath_of_i() {
        let b1: InductiveKeyPath<GrandParent, Parent1, Base1> = #inductive(\GrandParent.parent1.base1)
        let i:  InductiveKeyPath<GrandParent, Parent1, Int>   = #inductive(\GrandParent.parent1.base1.i)
        #expect(b1.isSuperpath(of: i))
    }

    @Test func b1_isNotSuperpath_of_p1() {
        let b1: InductiveKeyPath<GrandParent, Parent1, Base1> = #inductive(\GrandParent.parent1.base1)
        let p1: InductiveKeyPath<GrandParent, Never, Parent1> = #inductive(\GrandParent.parent1)
        #expect(!b1.isSuperpath(of: p1))
    }

    @Test func b1_isNotSuperpath_of_b3() {
        let b1: InductiveKeyPath<GrandParent, Parent1, Base1> = #inductive(\GrandParent.parent1.base1)
        let b3: InductiveKeyPath<GrandParent, Never, Base3>   = #inductive(\GrandParent.base3)
        #expect(!b1.isSuperpath(of: b3))
    }

    // MARK: b3 is superpath of nothing except itself

    @Test func b3_isNotSuperpath_of_p1() {
        let b3: InductiveKeyPath<GrandParent, Never, Base3>   = #inductive(\GrandParent.base3)
        let p1: InductiveKeyPath<GrandParent, Never, Parent1> = #inductive(\GrandParent.parent1)
        #expect(!b3.isSuperpath(of: p1))
    }

    @Test func b3_isNotSuperpath_of_b1() {
        let b3: InductiveKeyPath<GrandParent, Never, Base3>   = #inductive(\GrandParent.base3)
        let b1: InductiveKeyPath<GrandParent, Parent1, Base1> = #inductive(\GrandParent.parent1.base1)
        #expect(!b3.isSuperpath(of: b1))
    }

    @Test func b3_isNotSuperpath_of_i() {
        let b3: InductiveKeyPath<GrandParent, Never, Base3>  = #inductive(\GrandParent.base3)
        let i:  InductiveKeyPath<GrandParent, Parent1, Int>  = #inductive(\GrandParent.parent1.base1.i)
        #expect(!b3.isSuperpath(of: i))
    }

    // MARK: isSubpath is the inverse relation

    @Test func i_isSubpath_of_gp1_p1_b1() {
        let gp1: InductiveKeyPath<GrandParent, Never, GrandParent> = #inductive(\GrandParent.self)
        let p1: InductiveKeyPath<GrandParent, Never, Parent1>      = #inductive(\GrandParent.parent1)
        let b1: InductiveKeyPath<GrandParent, Parent1, Base1>      = #inductive(\GrandParent.parent1.base1)
        let i:  InductiveKeyPath<GrandParent, Parent1, Int>        = #inductive(\GrandParent.parent1.base1.i)
        #expect(i.isSubpath(of: gp1))
        #expect(i.isSubpath(of: p1))
        #expect(i.isSubpath(of: b1))
        #expect(i.isSubpath(of: i))  // reflexive
    }

    @Test func b3_isSubpath_only_of_gp1_and_itself() {
        let gp1: InductiveKeyPath<GrandParent, Never, GrandParent> = #inductive(\GrandParent.self)
        let b3: InductiveKeyPath<GrandParent, Never, Base3>        = #inductive(\GrandParent.base3)
        let p1: InductiveKeyPath<GrandParent, Never, Parent1>      = #inductive(\GrandParent.parent1)
        let b1: InductiveKeyPath<GrandParent, Parent1, Base1>      = #inductive(\GrandParent.parent1.base1)
        let i:  InductiveKeyPath<GrandParent, Parent1, Int>        = #inductive(\GrandParent.parent1.base1.i)
        #expect( b3.isSubpath(of: gp1))
        #expect( b3.isSubpath(of: b3))
        #expect(!b3.isSubpath(of: p1))
        #expect(!b3.isSubpath(of: b1))
        #expect(!b3.isSubpath(of: i))
    }

    // MARK: Partial order properties

    @Test func antisymmetry_p1_and_b1() {
        let p1: InductiveKeyPath<GrandParent, Never, Parent1> = #inductive(\GrandParent.parent1)
        let b1: InductiveKeyPath<GrandParent, Parent1, Base1> = #inductive(\GrandParent.parent1.base1)
        // p1 ≥ b1 but b1 ≱ p1 (they are not equal)
        #expect( p1.isSuperpath(of: b1))
        #expect(!b1.isSuperpath(of: p1))
    }

    @Test func transitivity_gp1_to_p1_to_i() {
        let gp1: InductiveKeyPath<GrandParent, Never, GrandParent> = #inductive(\GrandParent.self)
        let p1: InductiveKeyPath<GrandParent, Never, Parent1>      = #inductive(\GrandParent.parent1)
        let i:  InductiveKeyPath<GrandParent, Parent1, Int>        = #inductive(\GrandParent.parent1.base1.i)
        #expect(gp1.isSuperpath(of: p1))
        #expect(p1.isSuperpath(of: i))
        #expect(gp1.isSuperpath(of: i))  // transitivity
    }

    @Test func transitivity_p1_to_b1_to_i() {
        let p1: InductiveKeyPath<GrandParent, Never, Parent1>      = #inductive(\GrandParent.parent1)
        let b1: InductiveKeyPath<GrandParent, Parent1, Base1>      = #inductive(\GrandParent.parent1.base1)
        let i:  InductiveKeyPath<GrandParent, Parent1, Int>        = #inductive(\GrandParent.parent1.base1.i)
        #expect(p1.isSuperpath(of: b1))
        #expect(b1.isSuperpath(of: i))
        #expect(p1.isSuperpath(of: i))  // transitivity
    }

    // MARK: Operators (>=, <=, >, <)

    @Test func operators_greaterThanOrEqual_reflexive() {
        let gp1 = InductiveKeyPath<GrandParent, Never, GrandParent>(keyPath: \GrandParent.self)
        let p1  = InductiveKeyPath<GrandParent, Never, Parent1>(keyPath: \GrandParent.parent1)
        let i   = InductiveKeyPath(\GrandParent.parent1, \Parent1.base1, InductiveKeyPath(keyPath: \Base1.i))
        #expect(gp1 >= gp1)
        #expect(p1  >= p1)
        #expect(i   >= i)
    }

    @Test func operators_lessThanOrEqual_reflexive() {
        let gp1 = InductiveKeyPath<GrandParent, Never, GrandParent>(keyPath: \GrandParent.self)
        let i   = InductiveKeyPath(\GrandParent.parent1, \Parent1.base1, InductiveKeyPath(keyPath: \Base1.i))
        #expect(gp1 <= gp1)
        #expect(i   <= i)
    }

    @Test func operators_greaterThanOrEqual_order() {
        let gp1 = InductiveKeyPath<GrandParent, Never, GrandParent>(keyPath: \GrandParent.self)
        let p1  = InductiveKeyPath<GrandParent, Never, Parent1>(keyPath: \GrandParent.parent1)
        let b1  = InductiveKeyPath(\GrandParent.parent1, \Parent1.base1)
        let i   = InductiveKeyPath(\GrandParent.parent1, \Parent1.base1, InductiveKeyPath(keyPath: \Base1.i))
        #expect(gp1 >= p1)
        #expect(gp1 >= b1)
        #expect(gp1 >= i)
        #expect(p1  >= b1)
        #expect(p1  >= i)
        #expect(b1  >= i)
        #expect(!(i  >= p1))
        #expect(!(p1 >= gp1))
    }

    @Test func operators_lessThanOrEqual_order() {
        let gp1 = InductiveKeyPath<GrandParent, Never, GrandParent>(keyPath: \GrandParent.self)
        let p1  = InductiveKeyPath<GrandParent, Never, Parent1>(keyPath: \GrandParent.parent1)
        let b1  = InductiveKeyPath(\GrandParent.parent1, \Parent1.base1)
        let i   = InductiveKeyPath(\GrandParent.parent1, \Parent1.base1, InductiveKeyPath(keyPath: \Base1.i))
        #expect(i  <= b1)
        #expect(i  <= p1)
        #expect(i  <= gp1)
        #expect(b1 <= p1)
        #expect(b1 <= gp1)
        #expect(p1 <= gp1)
        #expect(!(p1  <= i))
        #expect(!(gp1 <= p1))
    }

    @Test func operators_strictGreaterThan() {
        let gp1 = InductiveKeyPath<GrandParent, Never, GrandParent>(keyPath: \GrandParent.self)
        let p1  = InductiveKeyPath<GrandParent, Never, Parent1>(keyPath: \GrandParent.parent1)
        let i   = InductiveKeyPath(\GrandParent.parent1, \Parent1.base1, InductiveKeyPath(keyPath: \Base1.i))
        #expect(gp1 > p1)
        #expect(gp1 > i)
        #expect(p1  > i)
        #expect(!(gp1 > gp1))  // not strict
        #expect(!(i   > p1))
    }

    @Test func operators_strictLessThan() {
        let gp1 = InductiveKeyPath<GrandParent, Never, GrandParent>(keyPath: \GrandParent.self)
        let p1  = InductiveKeyPath<GrandParent, Never, Parent1>(keyPath: \GrandParent.parent1)
        let b1  = InductiveKeyPath(\GrandParent.parent1, \Parent1.base1)
        let i   = InductiveKeyPath(\GrandParent.parent1, \Parent1.base1, InductiveKeyPath(keyPath: \Base1.i))
        #expect(i  < b1)
        #expect(i  < p1)
        #expect(i  < gp1)
        #expect(b1 < p1)
        #expect(!(i   < i))   // not strict
        #expect(!(gp1 < p1))
    }
}
