import InductiveKeyPath
import TypeFamilies

// The `componentKeyPaths` path algebra is defined over ``ComponentPathReflecting`` — the shared bound
// both `InductiveKeyPathElement` (read-only) and `InductiveWritableKeyPathElement` (writable) refine
// (Plan 3 D4). One set of operator spellings therefore covers both families and cross-family
// comparison, with no new spellings and no per-family duplication.
//
// Gated `#if !EMBEDDED_SWIFT` (Plan
// `2026-07-28-existential-free-zero-heap-gadt-specification-erased-walk`, D3): this algebra rides the
// `[String]` normal form. The embedded path uses the structural `StaticString` peel algebra
// (`isSuperpath`/`isSubpath` on each family's generated `Induction`).
#if !EMBEDDED_SWIFT

    public extension ComponentPathReflecting {
        func isSuperpath(of other: some ComponentPathReflecting<Root, some Any>) -> Bool {
            let mine = componentKeyPaths
            let theirs = other.componentKeyPaths
            guard mine.count <= theirs.count else { return false }
            return zip(mine, theirs).allSatisfy { $0 == $1 }
        }

        func isSubpath(of other: some ComponentPathReflecting<Root, some Any>) -> Bool {
            other.isSuperpath(of: self)
        }

        static func >=(lhs: Self, rhs: some ComponentPathReflecting<Root, some Any>) -> Bool {
            lhs.isSuperpath(of: rhs)
        }

        static func <=(lhs: Self, rhs: some ComponentPathReflecting<Root, some Any>) -> Bool {
            lhs.isSubpath(of: rhs)
        }

        static func >(lhs: Self, rhs: some ComponentPathReflecting<Root, some Any>) -> Bool {
            lhs.isSuperpath(of: rhs) && !rhs.isSuperpath(of: lhs)
        }

        static func <(lhs: Self, rhs: some ComponentPathReflecting<Root, some Any>) -> Bool {
            lhs.isSubpath(of: rhs) && !rhs.isSubpath(of: lhs)
        }
    }

    // MARK: - Free-function overloads for existential operands

//
    // #inductive declares `-> any InductiveKeyPathElement<Root,Value>`, so macro-produced
    // paths are existentials. Static protocol-extension operators can't dispatch on an
    // existential self; these free functions mirror the >=~/<=~/>/< family pattern and
    // let SE-0352 open each existential to its concrete conforming type.

    public func >= <Root>(
        lhs: some ComponentPathReflecting<Root, some Any>,
        rhs: some ComponentPathReflecting<Root, some Any>
    ) -> Bool {
        lhs.isSuperpath(of: rhs)
    }

    public func <= <Root>(
        lhs: some ComponentPathReflecting<Root, some Any>,
        rhs: some ComponentPathReflecting<Root, some Any>
    ) -> Bool {
        rhs.isSuperpath(of: lhs)
    }

    public func > <Root>(
        lhs: some ComponentPathReflecting<Root, some Any>,
        rhs: some ComponentPathReflecting<Root, some Any>
    ) -> Bool {
        lhs.isSuperpath(of: rhs) && !rhs.isSuperpath(of: lhs)
    }

    public func < <Root>(
        lhs: some ComponentPathReflecting<Root, some Any>,
        rhs: some ComponentPathReflecting<Root, some Any>
    ) -> Bool {
        rhs.isSuperpath(of: lhs) && !lhs.isSuperpath(of: rhs)
    }

#endif
