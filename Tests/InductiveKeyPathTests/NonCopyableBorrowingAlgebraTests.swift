import KeyPathAlgebra
import Testing
@testable import InductiveKeyPath
@testable import TestFixtures

// MARK: - Non-copyable borrowing path algebra (Plan 3.7 Phase 4)

//
// Verifies the borrowing-receiver path algebra on the non-copyable read-only variant
// (`borrowingMatches` / `isBorrowingSubpath` / `isBorrowingSuperpath` and the `~=` / `>=~` / `<=~` /
// `>~` / `<~` operators) and — the phase's headline contract — that it agrees, verdict-for-verdict,
// with the shipping `Copyable` family's `~=` / `isSuperpath` on identical `componentKeyPaths`. The
// non-copyable chains are built by naming `NonCopyableInductiveKeyPath.Leaf`/`.Branch` directly
// (Plan 3.7 D5), never spelling their generated generic parameters; the operands are only ever
// *borrowed*, never copied.
//
// Every borrowing comparison is computed into a `let` *before* `#expect`, because the Swift Testing
// `#expect(...)` macro captures its subexpressions for failure reporting and so requires them to be
// `Copyable` — a `~Copyable` operand cannot appear directly inside the macro (the same reason
// `PartialOrderTests` binds `let result = …` first).
//
// Fixture paths (mirroring PartialOrderTests, so the shipping reference paths line up):
//   \GrandParent.self            → []              (identity)
//   \GrandParent.base3           → ["base3"]
//   \GrandParent.parent1         → ["parent1"]
//   \GrandParent.parent1.base1   → ["parent1", "base1"]

@Suite("NonCopyable borrowing path algebra")
struct NonCopyableBorrowingAlgebraTests {
    // MARK: componentKeyPaths agree with the shipping family

    @Test
    func componentKeyPaths_matchShippingFamily() {
        let ncGP1 = NonCopyableInductiveKeyPath.Leaf(step: \GrandParent.self, name: "self")
        let ncB3 = NonCopyableInductiveKeyPath.Leaf(step: \GrandParent.base3, name: "base3")
        let ncP1 = NonCopyableInductiveKeyPath.Leaf(step: \GrandParent.parent1, name: "parent1")
        let ncB1 = NonCopyableInductiveKeyPath.Branch(
            step: \GrandParent.parent1, name: "parent1",
            tail: NonCopyableInductiveKeyPath.Leaf(step: \Parent1.base1, name: "base1")
        )
        let gp1 = ncGP1.componentKeyPaths == #inductive(\GrandParent.self).componentKeyPaths
        let b3 = ncB3.componentKeyPaths == #inductive(\GrandParent.base3).componentKeyPaths
        let p1 = ncP1.componentKeyPaths == #inductive(\GrandParent.parent1).componentKeyPaths
        let b1 = ncB1.componentKeyPaths == #inductive(\GrandParent.parent1.base1).componentKeyPaths
        #expect(gp1)
        #expect(b3)
        #expect(p1)
        #expect(b1)
    }

    // MARK: borrowingMatches / ~= parity with the shipping `~=`

    @Test
    func borrowingMatches_reflexive() {
        let ncGP1 = NonCopyableInductiveKeyPath.Leaf(step: \GrandParent.self, name: "self")
        let ncP1 = NonCopyableInductiveKeyPath.Leaf(step: \GrandParent.parent1, name: "parent1")
        let ncB1 = NonCopyableInductiveKeyPath.Branch(
            step: \GrandParent.parent1, name: "parent1",
            tail: NonCopyableInductiveKeyPath.Leaf(step: \Parent1.base1, name: "base1")
        )
        let gp1 = ncGP1.borrowingMatches(ncGP1)
        let p1 = ncP1.borrowingMatches(ncP1)
        let b1 = ncB1.borrowingMatches(ncB1)
        #expect(gp1)
        #expect(p1)
        #expect(b1)
    }

    @Test
    func borrowingMatches_distinctPaths_areNotEqual() {
        let ncGP1 = NonCopyableInductiveKeyPath.Leaf(step: \GrandParent.self, name: "self")
        let ncB3 = NonCopyableInductiveKeyPath.Leaf(step: \GrandParent.base3, name: "base3")
        let ncP1 = NonCopyableInductiveKeyPath.Leaf(step: \GrandParent.parent1, name: "parent1")
        let ncB1 = NonCopyableInductiveKeyPath.Branch(
            step: \GrandParent.parent1, name: "parent1",
            tail: NonCopyableInductiveKeyPath.Leaf(step: \Parent1.base1, name: "base1")
        )
        let p1VsB3 = ncP1.borrowingMatches(ncB3)
        let p1VsB1 = ncP1.borrowingMatches(ncB1)
        let gp1VsP1 = ncGP1.borrowingMatches(ncP1)
        #expect(!p1VsB3)
        #expect(!p1VsB1)
        #expect(!gp1VsP1)
    }

    @Test
    func matchOperator_parity_withShippingMatchOperator() {
        let ncP1a = NonCopyableInductiveKeyPath.Leaf(step: \GrandParent.parent1, name: "parent1")
        let ncP1b = NonCopyableInductiveKeyPath.Leaf(step: \GrandParent.parent1, name: "parent1")
        // Distinct paths that share Root AND Value (both `Int`), so the shipping `~=` — which requires
        // matching Value — applies and yields a real "no match" verdict to compare against.
        let ncShallowI = NonCopyableInductiveKeyPath.Leaf(step: \GrandParent.i, name: "i")
        let ncDeepI = NonCopyableInductiveKeyPath.Branch(
            step: \GrandParent.parent1, name: "parent1",
            tail: NonCopyableInductiveKeyPath.Leaf(step: \Parent1.i, name: "i")
        )

        // Same-path verdict: both surfaces say "match".
        let ncSame = ncP1a ~= ncP1b
        let shipSame = #inductive(\GrandParent.parent1) ~= #inductive(\GrandParent.parent1)
        let sameParity = ncSame == shipSame
        #expect(sameParity)
        #expect(ncSame)

        // Distinct-path verdict (same Value): both surfaces say "no match".
        let ncDiff = ncShallowI ~= ncDeepI
        let shipDiff = #inductive(\GrandParent.i) ~= #inductive(\GrandParent.parent1.i)
        let diffParity = ncDiff == shipDiff
        #expect(diffParity)
        #expect(!ncDiff)
    }

    // MARK: isBorrowingSuperpath / isBorrowingSubpath parity with shipping isSuperpath

    @Test
    func superpath_parity_withShippingIsSuperpath() {
        let ncGP1 = NonCopyableInductiveKeyPath.Leaf(step: \GrandParent.self, name: "self")
        let ncB3 = NonCopyableInductiveKeyPath.Leaf(step: \GrandParent.base3, name: "base3")
        let ncP1 = NonCopyableInductiveKeyPath.Leaf(step: \GrandParent.parent1, name: "parent1")
        let ncB1 = NonCopyableInductiveKeyPath.Branch(
            step: \GrandParent.parent1, name: "parent1",
            tail: NonCopyableInductiveKeyPath.Leaf(step: \Parent1.base1, name: "base1")
        )

        // identity ⊒ parent1 ⊒ parent1.base1 (a shorter prefix is the superpath).
        let ncGP1SuperP1 = ncGP1.isBorrowingSuperpath(of: ncP1)
        let shipGP1SuperP1 = #inductive(\GrandParent.self).isSuperpath(of: #inductive(\GrandParent.parent1))
        #expect(ncGP1SuperP1 == shipGP1SuperP1)
        #expect(ncGP1SuperP1)

        let ncP1SuperB1 = ncP1.isBorrowingSuperpath(of: ncB1)
        let shipP1SuperB1 = #inductive(\GrandParent.parent1).isSuperpath(of: #inductive(\GrandParent.parent1.base1))
        #expect(ncP1SuperB1 == shipP1SuperB1)
        #expect(ncP1SuperB1)

        // A diverging path is not a superpath (parity: both false).
        let ncP1SuperB3 = ncP1.isBorrowingSuperpath(of: ncB3)
        let shipP1SuperB3 = #inductive(\GrandParent.parent1).isSuperpath(of: #inductive(\GrandParent.base3))
        #expect(ncP1SuperB3 == shipP1SuperB3)
        #expect(!ncP1SuperB3)
    }

    @Test
    func subpath_parity_withShippingIsSubpath() {
        let ncGP1 = NonCopyableInductiveKeyPath.Leaf(step: \GrandParent.self, name: "self")
        let ncB3 = NonCopyableInductiveKeyPath.Leaf(step: \GrandParent.base3, name: "base3")
        let ncP1 = NonCopyableInductiveKeyPath.Leaf(step: \GrandParent.parent1, name: "parent1")
        let ncB1 = NonCopyableInductiveKeyPath.Branch(
            step: \GrandParent.parent1, name: "parent1",
            tail: NonCopyableInductiveKeyPath.Leaf(step: \Parent1.base1, name: "base1")
        )

        // parent1.base1 ⊑ parent1 ⊑ identity (a longer path is the subpath).
        let ncB1SubP1 = ncB1.isBorrowingSubpath(of: ncP1)
        let shipB1SubP1 = #inductive(\GrandParent.parent1.base1).isSubpath(of: #inductive(\GrandParent.parent1))
        #expect(ncB1SubP1 == shipB1SubP1)
        #expect(ncB1SubP1)

        let ncP1SubGP1 = ncP1.isBorrowingSubpath(of: ncGP1)
        let shipP1SubGP1 = #inductive(\GrandParent.parent1).isSubpath(of: #inductive(\GrandParent.self))
        #expect(ncP1SubGP1 == shipP1SubGP1)
        #expect(ncP1SubGP1)

        // A diverging path is not a subpath (parity: both false).
        let ncB3SubP1 = ncB3.isBorrowingSubpath(of: ncP1)
        let shipB3SubP1 = #inductive(\GrandParent.base3).isSubpath(of: #inductive(\GrandParent.parent1))
        #expect(ncB3SubP1 == shipB3SubP1)
        #expect(!ncB3SubP1)
    }

    // MARK: prefix operators agree with the named methods (no divergence between the two surfaces)

    @Test
    func prefixOperators_agreeWithNamedMethods() {
        let ncGP1 = NonCopyableInductiveKeyPath.Leaf(step: \GrandParent.self, name: "self")
        let ncP1 = NonCopyableInductiveKeyPath.Leaf(step: \GrandParent.parent1, name: "parent1")
        let ncB1 = NonCopyableInductiveKeyPath.Branch(
            step: \GrandParent.parent1, name: "parent1",
            tail: NonCopyableInductiveKeyPath.Leaf(step: \Parent1.base1, name: "base1")
        )

        let superOp = ncGP1 >=~ ncP1
        let superMethod = ncGP1.isBorrowingSuperpath(of: ncP1)
        #expect(superOp == superMethod)

        let subOp = ncB1 <=~ ncP1
        let subMethod = ncB1.isBorrowingSubpath(of: ncP1)
        #expect(subOp == subMethod)

        let strictSuperOp = ncGP1 >~ ncP1
        let strictSuperMethod = ncGP1.isBorrowingSuperpath(of: ncP1) && !ncGP1.borrowingMatches(ncP1)
        #expect(strictSuperOp == strictSuperMethod)

        let strictSubOp = ncB1 <~ ncP1
        let strictSubMethod = ncB1.isBorrowingSubpath(of: ncP1) && !ncB1.borrowingMatches(ncP1)
        #expect(strictSubOp == strictSubMethod)
    }

    @Test
    func strictOperators_areNotReflexive() {
        let ncP1a = NonCopyableInductiveKeyPath.Leaf(step: \GrandParent.parent1, name: "parent1")
        let ncP1b = NonCopyableInductiveKeyPath.Leaf(step: \GrandParent.parent1, name: "parent1")
        let ncP1c = NonCopyableInductiveKeyPath.Leaf(step: \GrandParent.parent1, name: "parent1")
        let ncP1d = NonCopyableInductiveKeyPath.Leaf(step: \GrandParent.parent1, name: "parent1")
        let strictSuperReflexive = ncP1a >~ ncP1b
        let strictSubReflexive = ncP1c <~ ncP1d
        #expect(!strictSuperReflexive)
        #expect(!strictSubReflexive)
    }

    // MARK: cross-variant comparison over the shared bound

    @Test
    func crossVariant_borrowingMatches_prismAndWritable() {
        // The read-only, prism, and writable variants all conform to `NonCopyableInductivePath`, so
        // the borrowing comparison is total across them: a one-hop `parent1` name matches regardless
        // of which optic tier produced it.
        let ncRead = NonCopyableInductiveKeyPath.Leaf(step: \GrandParent.parent1, name: "parent1")
        let ncWrite = NonCopyableInductiveWritableKeyPath.Leaf(step: \GrandParent.parent1, name: "parent1")
        let crossMatch = ncRead.borrowingMatches(ncWrite)
        #expect(crossMatch)
    }
}
