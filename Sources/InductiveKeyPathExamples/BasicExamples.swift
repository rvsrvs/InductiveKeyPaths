import InductiveKeyPath
import KeyPathAlgebra
import TypeFamilies

// MARK: - BasicExamples

/// Demonstrates the core InductiveKeyPath GADT construction and what it preserves over plain KeyPath.
///
/// The key insight: `KeyPath<Root, Value>` records only Root and Value — every
/// intermediate type is silently erased at the type boundary.
/// Direct GADT construction returns a concrete struct (`InductiveKeyPath.Leaf` or
/// `InductiveKeyPath.Branch`) that preserves every hop's type and the full
/// component identity for deeper inspection.
///
/// This file shows two equivalent construction styles:
///
/// **Manual construction** — explicit `Branch`/`Leaf` calls with fully-qualified hop tokens.
///
/// **IIFE-expansion style** — the form that `#inductive(\Blog.owner.profile.bio)` expands to:
/// an immediately-invoked closure containing `DependentHop`-conforming helper structs
/// (`_H0`, `_H1`, …) whose `Value` associated types let the Swift type-checker thread
/// intermediate types through without the macro (or the programmer) naming them.
/// See `DependentTypeExperiment.swift` for the underlying verified properties (D1–D3).
///
/// Phase 3: `componentKeyPaths` ([String]) removed. Use `components.isPrefixOf`
/// for structural checks and `keyPath` for value navigation. `#inductive` macro
/// calls replaced by direct construction using hop tokens from Models+HopTokens.swift.
// MARK: - BasicExamples helpers

private func makeExampleBlog() -> Blog {
    Blog(
        name: "Swift Insider",
        owner: Author(
            displayName: "Aria Swift",
            profile: AuthorProfile(
                bio: "Writing about Swift, types, and beyond.",
                contact: ContactInfo(email: "aria@example.com", handle: "@aria_swift")
            ),
            stats: AuthorStats(followers: 8400, totalViews: 210_000)
        ),
        featured: Post(
            title: "The Power of Key Paths",
            engagement: Engagement(views: 4500, likes: 312, shares: 89),
            wordCount: 1400
        )
    )
}

private func runBasicExamples_leafAndBranch(blog: Blog) {
    let namePath = InductiveKeyPath.Leaf(
        step: \Blog.name, hopID: PathHopID(Blog.NameHop.self)
    )
    print("Leaf path  \\Blog.name")
    print("  Type:  InductiveKeyPath.Leaf<Blog, String>")
    print("  Value: \(blog[keyPath: namePath.keyPath])")
    print()

    let displayNamePath = InductiveKeyPath.Branch(
        step: \Blog.owner, hopID: PathHopID(Blog.OwnerHop.self),
        tail: InductiveKeyPath.Leaf(
            step: \.displayName, hopID: PathHopID(Author.DisplayNameHop.self)
        )
    )
    print("2-hop path \\Blog.owner.displayName")
    print("  Type:  InductiveKeyPath.Branch<Blog, Author, InductiveKeyPath.Leaf<Author, String>>")
    print("  Value: \(blog[keyPath: displayNamePath.keyPath])")
    print()

    let bioPath = InductiveKeyPath.Branch(
        step: \Blog.owner, hopID: PathHopID(Blog.OwnerHop.self),
        tail: InductiveKeyPath.Branch(
            step: \.profile, hopID: PathHopID(Author.ProfileHop.self),
            tail: InductiveKeyPath.Leaf(
                step: \.bio, hopID: PathHopID(AuthorProfile.BioHop.self)
            )
        )
    )
    print("3-hop path \\Blog.owner.profile.bio")
    let bioIsSelfPrefix: Bool = bioPath.components.isPrefixOf(bioPath.components)
    print("  components.isPrefixOf(self): \(bioIsSelfPrefix)")
    print("  Value: \(blog[keyPath: bioPath.keyPath])")
    print()
}

private func runBasicExamples_deepAndIdentity(blog: Blog) {
    let emailPath = InductiveKeyPath.Branch(
        step: \Blog.owner, hopID: PathHopID(Blog.OwnerHop.self),
        tail: InductiveKeyPath.Branch(
            step: \.profile, hopID: PathHopID(Author.ProfileHop.self),
            tail: InductiveKeyPath.Branch(
                step: \.contact, hopID: PathHopID(AuthorProfile.ContactHop.self),
                tail: InductiveKeyPath.Leaf(
                    step: \.email, hopID: PathHopID(ContactInfo.EmailHop.self)
                )
            )
        )
    )
    print("4-hop path \\Blog.owner.profile.contact.email")
    let emailIsSelfPrefix: Bool = emailPath.components.isPrefixOf(emailPath.components)
    print("  components.isPrefixOf(self): \(emailIsSelfPrefix)")
    print("  Value: \(blog[keyPath: emailPath.keyPath])")
    print()

    let plainEmail: KeyPath<Blog, String> = \Blog.owner.profile.contact.email
    print("Plain KeyPath<Blog, String> produces the same value (\(blog[keyPath: plainEmail]))")
    print("but its type records no trace of Author, AuthorProfile, or ContactInfo.")
    print()

    let handlePath = InductiveKeyPath.Branch(
        step: \Blog.owner, hopID: PathHopID(Blog.OwnerHop.self),
        tail: InductiveKeyPath.Branch(
            step: \.profile, hopID: PathHopID(Author.ProfileHop.self),
            tail: InductiveKeyPath.Branch(
                step: \.contact, hopID: PathHopID(AuthorProfile.ContactHop.self),
                tail: InductiveKeyPath.Leaf(
                    step: \.handle, hopID: PathHopID(ContactInfo.HandleHop.self)
                )
            )
        )
    )
    print("Composed keyPath for \\Blog.owner.profile.contact.handle:")
    print("  \(blog[keyPath: handlePath.keyPath])")
    print()

    let namePath = InductiveKeyPath.Leaf(
        step: \Blog.name, hopID: PathHopID(Blog.NameHop.self)
    )
    let identity = InductiveKeyPath.Leaf(
        step: \Blog.self, hopID: PathHopID(SelfHop.self)
    )
    print("Identity path \\Blog.self")
    print("  components.isPrefixOf(all Blog paths): true (by SelfHop prefix property)")
    print("  isSuperpath(of: namePath): \(identity.isSuperpath(of: namePath))")
    print()
}

// MARK: - #inductive IIFE-expansion style

/// Demonstrates D1–D3 for a 2-hop path: #inductive(\Blog.owner.displayName).
/// See DependentTypeExperiment.swift for the verified properties behind this pattern.
private func runBasicExamples_iife(blog: Blog) {
    // IIFE-expansion style (what #inductive would emit):
    let displayNamePath_iife = {
        struct _H0: DependentHop, @unchecked Sendable {
            nonisolated(unsafe) static let value: KeyPath<Blog, _> = \Blog.owner
        }
        struct _H1: DependentHop, @unchecked Sendable {
            nonisolated(unsafe) static let value: KeyPath<_H0.Value, _> = \_H0.Value.displayName
        }
        return InductiveKeyPath.Branch(
            step: _H0.value,
            hopID: PathHopID(Blog.OwnerHop.self),
            tail: InductiveKeyPath.Leaf(
                step: _H1.value,
                hopID: PathHopID(_H0.Value.DisplayNameHop.self)
            )
        )
    }()
    // Equivalent manual construction for side-by-side comparison:
    let displayNamePath_manual = InductiveKeyPath.Branch(
        step: \Blog.owner, hopID: PathHopID(Blog.OwnerHop.self),
        tail: InductiveKeyPath.Leaf(
            step: \.displayName, hopID: PathHopID(Author.DisplayNameHop.self)
        )
    )
    print("#inductive IIFE-expansion style — \\Blog.owner.displayName")
    print("  IIFE value:   \(blog[keyPath: displayNamePath_iife.keyPath])")
    print("  Manual value: \(blog[keyPath: displayNamePath_manual.keyPath])")
    let iifePrefixSelf: Bool = displayNamePath_iife.components.isPrefixOf(displayNamePath_iife.components)
    let manualPrefixSelf: Bool = displayNamePath_manual.components.isPrefixOf(displayNamePath_manual.components)
    print("  IIFE path isPrefixOf(self):   \(iifePrefixSelf)")
    print("  Manual path isPrefixOf(self): \(manualPrefixSelf)")
    print()

    // 3-hop: #inductive(\Blog.owner.profile.bio) — IIFE-expansion style
    let bioPath_iife = {
        struct _H0: DependentHop, @unchecked Sendable {
            nonisolated(unsafe) static let value: KeyPath<Blog, _> = \Blog.owner
        }
        struct _H1: DependentHop, @unchecked Sendable {
            nonisolated(unsafe) static let value: KeyPath<_H0.Value, _> = \_H0.Value.profile
        }
        struct _H2: DependentHop, @unchecked Sendable {
            nonisolated(unsafe) static let value: KeyPath<_H1.Value, _> = \_H1.Value.bio
        }
        return InductiveKeyPath.Branch(
            step: _H0.value,
            hopID: PathHopID(Blog.OwnerHop.self),
            tail: InductiveKeyPath.Branch(
                step: _H1.value,
                hopID: PathHopID(_H0.Value.ProfileHop.self),
                tail: InductiveKeyPath.Leaf(
                    step: _H2.value,
                    hopID: PathHopID(_H1.Value.BioHop.self)
                )
            )
        )
    }()
    print("#inductive IIFE-expansion style — \\Blog.owner.profile.bio")
    print("  IIFE value: \(blog[keyPath: bioPath_iife.keyPath])")
    print("  _H0, _H1, _H2 are closure-scoped — no module-scope collision (D1).")
    print("  _H0.Value inferred as Author; _H0.Value.ProfileHop == Author.ProfileHop (D3).")
    print()
}

public func runBasicExamples() {
    print("=== Basic InductiveKeyPath Examples ===")
    print()
    let blog = makeExampleBlog()
    runBasicExamples_leafAndBranch(blog: blog)
    runBasicExamples_deepAndIdentity(blog: blog)
    runBasicExamples_iife(blog: blog)
}
