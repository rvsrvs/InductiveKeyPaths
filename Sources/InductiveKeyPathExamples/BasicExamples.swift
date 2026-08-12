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
/// This file shows two equivalent construction styles:
///
/// **Manual construction** — explicit `Branch`/`Leaf` calls with fully-qualified hop tokens.
/// Useful when you need a concrete GADT type visible to the type-checker (e.g. for storage
/// in typed structs or as `some InductiveKeyPathElement` requirements).
///
/// **`#inductive` macro form** — the idiomatic call-site API. One expression per path;
/// the macro expands to an IIFE closure emitting local `_H{n}: DependentHop` structs that
/// let the Swift type-checker thread intermediate types through without the macro — or the
/// programmer — naming them. The concrete GADT type is still inferred at the call site.
/// See `DependentTypeExperiment.swift` for the design properties (D1–D3).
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
}

private func runBasicExamples_handleAndIdentity(blog: Blog) {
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

// MARK: - #inductive macro form

/// Demonstrates actual `#inductive` macro calls — the idiomatic API for constructing
/// read-only inductive key paths.
///
/// Compare with the manual `Branch`/`Leaf` forms in `runBasicExamples_leafAndBranch`:
/// both produce paths with identical hop-ID sequences. The macro expands to an IIFE
/// closure emitting local `_H{n}: DependentHop` structs (see `DependentTypeExperiment.swift`
/// for properties D1–D3), but the call site just writes the key path literal.
private func runBasicExamples_macro(blog: Blog) {
    let ownerPath = #inductive(\Blog.owner)
    let displayNamePath = #inductive(\Blog.owner.displayName)
    let bioPath = #inductive(\Blog.owner.profile.bio)
    let emailPath = #inductive(\Blog.owner.profile.contact.email)

    print("#inductive — read-only paths:")
    print("  1-hop \\Blog.owner                       → \(blog[keyPath: ownerPath.keyPath].displayName)")
    print("  2-hop \\Blog.owner.displayName           → \(blog[keyPath: displayNamePath.keyPath])")
    print("  3-hop \\Blog.owner.profile.bio           → \(blog[keyPath: bioPath.keyPath])")
    print("  4-hop \\Blog.owner.profile.contact.email → \(blog[keyPath: emailPath.keyPath])")
    print()

    // The ~= operator compares hop-ID sequences regardless of mutability. A read-only
    // #inductive path and a writable InductiveWritableKeyPath.Branch encoding the same
    // hops are extensionally equal. Hop IDs use key-path interning: PathHopID(\Blog.owner)
    // and PathHopID(\Author.displayName) are the same per-property singletons that the
    // DependentHop default derives for the macro-expanded form.
    let displayNamePath_writable = InductiveWritableKeyPath.Branch(
        step: \Blog.owner, hopID: PathHopID(\Blog.owner),
        tail: InductiveWritableKeyPath.Leaf(
            step: \Author.displayName, hopID: PathHopID(\Author.displayName)
        )
    )
    print("Extensional equality — read-only macro vs writable manual (same hop-ID sequence):")
    print("  displayNamePath ~= displayNamePath_writable: \(displayNamePath ~= displayNamePath_writable)")
    print()
}

public func runBasicExamples() {
    print("=== Basic InductiveKeyPath Examples ===")
    print()
    let blog = makeExampleBlog()
    runBasicExamples_leafAndBranch(blog: blog)
    runBasicExamples_deepAndIdentity(blog: blog)
    runBasicExamples_handleAndIdentity(blog: blog)
    runBasicExamples_macro(blog: blog)
}
