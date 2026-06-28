import InductiveKeyPath

/// Demonstrates the core #inductive macro usage and what it preserves over plain KeyPath.
///
/// The key insight: `KeyPath<Root, Value>` records only Root and Value — every
/// intermediate type is silently erased at the type boundary.
/// `InductiveKeyPath<Root, Next, Value>` records the first intermediate type as
/// `Next` and keeps a structural component list for deeper inspection.
public func runBasicExamples() {
    print("=== Basic #inductive Examples ===")
    print()

    let blog = Blog(
        name: "Swift Insider",
        owner: Author(
            displayName: "Aria Swift",
            profile: AuthorProfile(
                bio: "Writing about Swift, types, and beyond.",
                contact: ContactInfo(email: "aria@example.com", handle: "@aria_swift")
            ),
            stats: AuthorStats(followers: 8_400, totalViews: 210_000)
        ),
        featured: Post(
            title: "The Power of Key Paths",
            engagement: Engagement(views: 4_500, likes: 312, shares: 89),
            wordCount: 1_400
        )
    )

    // Leaf — single hop, Next is Never (no intermediate type).
    let namePath: InductiveKeyPath<Blog, Never, String> = #inductive(\Blog.name)
    print("Leaf path  \\Blog.name")
    print("  Type:  InductiveKeyPath<Blog, Never, String>")
    print("  Value: \(blog[keyPath: namePath.keyPath])")
    print()

    // 2-hop — Next = Author, the first (and only) intermediate type.
    let displayNamePath: InductiveKeyPath<Blog, Author, String> = #inductive(\Blog.owner.displayName)
    print("2-hop path \\Blog.owner.displayName")
    print("  Type:  InductiveKeyPath<Blog, Author, String>  (Next = Author)")
    print("  Value: \(blog[keyPath: displayNamePath.keyPath])")
    print()

    // 3-hop — Next is still Author because Next always records the FIRST hop's destination.
    // AuthorProfile (the second intermediate type) is visible only in componentKeyPaths.
    let bioPath: InductiveKeyPath<Blog, Author, String> = #inductive(\Blog.owner.profile.bio)
    print("3-hop path \\Blog.owner.profile.bio")
    print("  Type:  InductiveKeyPath<Blog, Author, String>  (Next = Author, not AuthorProfile)")
    print("  Value: \(blog[keyPath: bioPath.keyPath])")
    print()

    // 4-hop — Next is Author; AuthorProfile and ContactInfo are inside the chain.
    let emailPath: InductiveKeyPath<Blog, Author, String> = #inductive(\Blog.owner.profile.contact.email)
    print("4-hop path \\Blog.owner.profile.contact.email")
    print("  Type:  InductiveKeyPath<Blog, Author, String>")
    print("  Value: \(blog[keyPath: emailPath.keyPath])")
    print()

    // For comparison: plain KeyPath loses Author, AuthorProfile, and ContactInfo.
    let plainEmail: KeyPath<Blog, String> = \Blog.owner.profile.contact.email
    print("Plain KeyPath<Blog, String> produces the same value (\(blog[keyPath: plainEmail]))")
    print("but its type records no trace of Author, AuthorProfile, or ContactInfo.")
    print()

    // componentKeyPaths — the full structural breakdown, regardless of chain depth.
    let handlePath: InductiveKeyPath<Blog, Author, String> = #inductive(\Blog.owner.profile.contact.handle)
    print("componentKeyPaths for \\Blog.owner.profile.contact.handle:")
    for (i, kp) in handlePath.componentKeyPaths.enumerated() {
        print("  [\(i)]: \(kp)")
    }
    print()

    // Identity path — zero components, a superpath of every path from Blog.
    let identity: InductiveKeyPath<Blog, Never, Blog> = #inductive(\Blog.self)
    print("Identity path \\Blog.self")
    print("  componentKeyPaths: \(identity.componentKeyPaths)  (empty — zero hops)")
    print()
}
