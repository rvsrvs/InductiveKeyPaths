import InductiveKeyPath
import KeyPathAlgebra

/// Demonstrates the core #inductive macro usage and what it preserves over plain KeyPath.
///
/// The key insight: `KeyPath<Root, Value>` records only Root and Value — every
/// intermediate type is silently erased at the type boundary.
/// `#inductive` returns a concrete GADT struct (`InductiveKeyPath.Leaf` or
/// `InductiveKeyPath.Branch`) that preserves every hop's type and the full
/// component list for deeper inspection.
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
            stats: AuthorStats(followers: 8400, totalViews: 210_000)
        ),
        featured: Post(
            title: "The Power of Key Paths",
            engagement: Engagement(views: 4500, likes: 312, shares: 89),
            wordCount: 1400
        )
    )

    // Leaf — single hop; #inductive returns InductiveKeyPath.Leaf<Blog, String>.
    let namePath = #inductive(\Blog.name)
    print("Leaf path  \\Blog.name")
    print("  Type:  InductiveKeyPath.Leaf<Blog, String>")
    print("  Value: \(blog[keyPath: namePath.keyPath])")
    print()

    // 2-hop — #inductive returns InductiveKeyPath.Branch; Author intermediate type preserved.
    let displayNamePath = #inductive(\Blog.owner.displayName)
    print("2-hop path \\Blog.owner.displayName")
    print("  Type:  InductiveKeyPath.Branch<Blog, Author, InductiveKeyPath.Leaf<Author, String>>")
    print("  Value: \(blog[keyPath: displayNamePath.keyPath])")
    print()

    // 3-hop — componentKeyPaths records all real hops after cut-elimination.
    let bioPath = #inductive(\Blog.owner.profile.bio)
    print("3-hop path \\Blog.owner.profile.bio")
    print("  componentKeyPaths: \(bioPath.componentKeyPaths)")
    print("  Value: \(blog[keyPath: bioPath.keyPath])")
    print()

    // 4-hop — all intermediate types are preserved in the GADT spine.
    let emailPath = #inductive(\Blog.owner.profile.contact.email)
    print("4-hop path \\Blog.owner.profile.contact.email")
    print("  componentKeyPaths: \(emailPath.componentKeyPaths)")
    print("  Value: \(blog[keyPath: emailPath.keyPath])")
    print()

    // For comparison: plain KeyPath loses Author, AuthorProfile, and ContactInfo.
    let plainEmail: KeyPath<Blog, String> = \Blog.owner.profile.contact.email
    print("Plain KeyPath<Blog, String> produces the same value (\(blog[keyPath: plainEmail]))")
    print("but its type records no trace of Author, AuthorProfile, or ContactInfo.")
    print()

    // componentKeyPaths — the full structural breakdown, regardless of chain depth.
    let handlePath = #inductive(\Blog.owner.profile.contact.handle)
    print("componentKeyPaths for \\Blog.owner.profile.contact.handle:")
    for (i, kp) in handlePath.componentKeyPaths.enumerated() {
        print("  [\(i)]: \(kp)")
    }
    print()

    // Identity path — zero components, a superpath of every path from Blog.
    let identity = #inductive(\Blog.self)
    print("Identity path \\Blog.self")
    print("  componentKeyPaths: \(identity.componentKeyPaths)  (empty — zero hops)")
    print()
}
