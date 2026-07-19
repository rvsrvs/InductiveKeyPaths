import InductiveKeyPath
import KeyPathAlgebra

/// Demonstrates the core #inductive macro usage and what it preserves over plain KeyPath.
///
/// The key insight: `KeyPath<Root, Value>` records only Root and Value — every
/// intermediate type is silently erased at the type boundary.
/// `AnyInductiveKeyPath<Root, Value>` erases the intermediate type but keeps a
/// structural component list for deeper inspection.  The concrete GADT structs
/// (`InductiveKeyPath.Leaf`, `InductiveKeyPath.Branch`) preserve every hop's type
/// when constructed directly.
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

    // Leaf — single hop, AnyInductiveKeyPath erases the concrete GADT type.
    let namePath = #inductive(\Blog.name)
    print("Leaf path  \\Blog.name")
    print("  Type:  AnyInductiveKeyPath<Blog, String>")
    print("  Value: \(blog[keyPath: namePath.keyPath])")
    print()

    // 2-hop — AnyInductiveKeyPath erases the Author intermediate type.
    let displayNamePath = #inductive(\Blog.owner.displayName)
    print("2-hop path \\Blog.owner.displayName")
    print("  Type:  AnyInductiveKeyPath<Blog, String>  (Author erased into componentKeyPaths)")
    print("  Value: \(blog[keyPath: displayNamePath.keyPath])")
    print()

    // 3-hop — componentKeyPaths records all real hops after cut-elimination.
    let bioPath = #inductive(\Blog.owner.profile.bio)
    print("3-hop path \\Blog.owner.profile.bio")
    print("  Type:  AnyInductiveKeyPath<Blog, String>")
    print("  Value: \(blog[keyPath: bioPath.keyPath])")
    print()

    // 4-hop — all intermediate types are stored in componentKeyPaths.
    let emailPath = #inductive(\Blog.owner.profile.contact.email)
    print("4-hop path \\Blog.owner.profile.contact.email")
    print("  Type:  AnyInductiveKeyPath<Blog, String>")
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
