import InductiveKeyPath
import KeyPathAlgebra
import TypeFamilies

/// Demonstrates the core InductiveKeyPath GADT construction and what it preserves over plain KeyPath.
///
/// The key insight: `KeyPath<Root, Value>` records only Root and Value — every
/// intermediate type is silently erased at the type boundary.
/// Direct GADT construction returns a concrete struct (`InductiveKeyPath.Leaf` or
/// `InductiveKeyPath.Branch`) that preserves every hop's type and the full
/// component identity for deeper inspection.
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

public func runBasicExamples() {
    print("=== Basic InductiveKeyPath Examples ===")
    print()
    let blog = makeExampleBlog()
    runBasicExamples_leafAndBranch(blog: blog)
    runBasicExamples_deepAndIdentity(blog: blog)
}
