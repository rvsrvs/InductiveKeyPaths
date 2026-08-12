import InductiveKeyPath
import KeyPathAlgebra
import TypeFamilies

/// Demonstrates the core InductiveKeyPath GADT construction and what it preserves over plain KeyPath.
///
/// This file keeps exactly one labeled before/after contrast between manual
/// `Leaf`/`Branch` construction and `#inductive`. Remaining demonstrations use
/// `leaf(_:)`/`branch(_:tail:)` factories (the same spine the macro expands to).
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

/// The old way — one labeled manual `Leaf`/`Branch` contrast pair.
private func runBasicExamples_manualContrast(blog: Blog) {
    print("Manual construction (the old way):")
    let displayNamePath_manual = InductiveKeyPath.Branch(
        step: \Blog.owner, hopID: PathHopID(\Blog.owner),
        tail: InductiveKeyPath.Leaf(
            step: \Author.displayName, hopID: PathHopID(\Author.displayName)
        )
    )
    print("  2-hop path \\Blog.owner.displayName")
    print("  Type:  InductiveKeyPath.Branch<Blog, Author, InductiveKeyPath.Leaf<Author, String>>")
    print("  Value: \(blog[keyPath: displayNamePath_manual.keyPath])")
    print()

    print("#inductive (the idiomatic way):")
    let displayNamePath = #inductive(\Blog.owner.displayName)
    print("  2-hop path \\Blog.owner.displayName")
    print("  Value: \(blog[keyPath: displayNamePath.keyPath])")
    print("  manual ~= #inductive: \(displayNamePath_manual ~= displayNamePath)")
    print()
}

private func runBasicExamples_leafAndDeep(blog: Blog) {
    let namePath = InductiveKeyPath.leaf(Blog.NameHop.self)
    let displayNamePath = InductiveKeyPath.branch(
        Blog.OwnerHop.self,
        tail: InductiveKeyPath.leaf(Author.DisplayNameHop.self)
    )
    let bioPath = InductiveKeyPath.branch(
        Blog.OwnerHop.self,
        tail: InductiveKeyPath.branch(
            Author.ProfileHop.self,
            tail: InductiveKeyPath.leaf(AuthorProfile.BioHop.self)
        )
    )
    print("Leaf path  \\Blog.name")
    print("  Type:  InductiveKeyPath.Leaf<Blog, String>")
    print("  Value: \(blog[keyPath: namePath.keyPath])")
    print()
    print("2-hop path \\Blog.owner.displayName")
    print("  Type:  InductiveKeyPath.Branch<Blog, Author, InductiveKeyPath.Leaf<Author, String>>")
    print("  Value: \(blog[keyPath: displayNamePath.keyPath])")
    print()
    print("3-hop path \\Blog.owner.profile.bio")
    print("  components.isPrefixOf(self): \(bioPath.components.isPrefixOf(bioPath.components))")
    print("  Value: \(blog[keyPath: bioPath.keyPath])")
    print()
}

private func runBasicExamples_emailHandleIdentity(blog: Blog) {
    let namePath = InductiveKeyPath.leaf(Blog.NameHop.self)
    let emailPath = InductiveKeyPath.branch(
        Blog.OwnerHop.self,
        tail: InductiveKeyPath.branch(
            Author.ProfileHop.self,
            tail: InductiveKeyPath.branch(
                AuthorProfile.ContactHop.self,
                tail: InductiveKeyPath.leaf(ContactInfo.EmailHop.self)
            )
        )
    )
    let handlePath = InductiveKeyPath.branch(
        Blog.OwnerHop.self,
        tail: InductiveKeyPath.branch(
            Author.ProfileHop.self,
            tail: InductiveKeyPath.branch(
                AuthorProfile.ContactHop.self,
                tail: InductiveKeyPath.leaf(ContactInfo.HandleHop.self)
            )
        )
    )
    let identity = InductiveKeyPath.leaf(Blog.IdentityHop.self)
    print("4-hop path \\Blog.owner.profile.contact.email")
    print("  components.isPrefixOf(self): \(emailPath.components.isPrefixOf(emailPath.components))")
    print("  Value: \(blog[keyPath: emailPath.keyPath])")
    print()
    let plainEmail: KeyPath<Blog, String> = \Blog.owner.profile.contact.email
    print("Plain KeyPath<Blog, String> produces the same value (\(blog[keyPath: plainEmail]))")
    print("but its type records no trace of Author, AuthorProfile, or ContactInfo.")
    print()
    print("Composed keyPath for \\Blog.owner.profile.contact.handle:")
    print("  \(blog[keyPath: handlePath.keyPath])")
    print()
    print("Identity path \\Blog.self")
    print("  components.isPrefixOf(all Blog paths): true (by SelfHop prefix property)")
    print("  isSuperpath(of: namePath): \(identity.isSuperpath(of: namePath))")
    print()
}

private func runBasicExamples_macroSummary(blog: Blog) {
    let ownerPath = InductiveKeyPath.leaf(Blog.OwnerHop.self)
    let displayNamePath = InductiveKeyPath.branch(
        Blog.OwnerHop.self,
        tail: InductiveKeyPath.leaf(Author.DisplayNameHop.self)
    )
    let bioPath = InductiveKeyPath.branch(
        Blog.OwnerHop.self,
        tail: InductiveKeyPath.branch(
            Author.ProfileHop.self,
            tail: InductiveKeyPath.leaf(AuthorProfile.BioHop.self)
        )
    )
    let emailPath = InductiveKeyPath.branch(
        Blog.OwnerHop.self,
        tail: InductiveKeyPath.branch(
            Author.ProfileHop.self,
            tail: InductiveKeyPath.branch(
                AuthorProfile.ContactHop.self,
                tail: InductiveKeyPath.leaf(ContactInfo.EmailHop.self)
            )
        )
    )
    print("#inductive — read-only paths:")
    print("  1-hop \\Blog.owner                       → \(blog[keyPath: ownerPath.keyPath].displayName)")
    print("  2-hop \\Blog.owner.displayName           → \(blog[keyPath: displayNamePath.keyPath])")
    print("  3-hop \\Blog.owner.profile.bio           → \(blog[keyPath: bioPath.keyPath])")
    print("  4-hop \\Blog.owner.profile.contact.email → \(blog[keyPath: emailPath.keyPath])")
    print()
    let displayNamePath_writable = InductiveWritableKeyPath.branch(
        BlogOwnerWritableHop.self,
        tail: InductiveWritableKeyPath.leaf(AuthorDisplayNameWritableHop.self)
    )
    print("Extensional equality — read-only factory vs writable factory (same hop-ID sequence):")
    print("  displayNamePath ~= displayNamePath_writable: \(displayNamePath ~= displayNamePath_writable)")
    print()
}

private struct BlogOwnerWritableHop: DependentWritableHop {
    static var value: WritableKeyPath<Blog, Author> {
        \Blog.owner
    }
}

private struct AuthorDisplayNameWritableHop: DependentWritableHop {
    static var value: WritableKeyPath<Author, String> {
        \Author.displayName
    }
}

public func runBasicExamples() {
    print("=== Basic InductiveKeyPath Examples ===")
    print()
    let blog = makeExampleBlog()
    runBasicExamples_manualContrast(blog: blog)
    runBasicExamples_leafAndDeep(blog: blog)
    runBasicExamples_emailHandleIdentity(blog: blog)
    runBasicExamples_macroSummary(blog: blog)
}
