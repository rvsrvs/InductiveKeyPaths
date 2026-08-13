import InductiveKeyPath
import KeyPathAlgebra
import TypeFamilies

/// Demonstrates the superpath / subpath partial order and its practical use.
///
/// Paths are built with `leaf(_:)`/`branch(_:tail:)` so algebra operators see
/// concrete `Leaf`/`Branch` types rather than `#inductive`'s declared existential.
// MARK: - PartialOrderExamples helpers

private struct BlogPaths {
    let root = InductiveKeyPath.leaf(Blog.IdentityHop.self)
    let featured = InductiveKeyPath.leaf(Blog.FeaturedHop.self)
    let engPath = InductiveKeyPath.branch(
        Blog.FeaturedHop.self,
        tail: InductiveKeyPath.leaf(Post.EngagementHop.self)
    )
    let views = InductiveKeyPath.branch(
        Blog.FeaturedHop.self,
        tail: InductiveKeyPath.branch(
            Post.EngagementHop.self,
            tail: InductiveKeyPath.leaf(Engagement.ViewsHop.self)
        )
    )
    let likes = InductiveKeyPath.branch(
        Blog.FeaturedHop.self,
        tail: InductiveKeyPath.branch(
            Post.EngagementHop.self,
            tail: InductiveKeyPath.leaf(Engagement.LikesHop.self)
        )
    )
    let owner = InductiveKeyPath.leaf(Blog.OwnerHop.self)
}

private func runPartialOrderExamples_orderOps(p: BlogPaths) {
    print("isSuperpath (longer >=~ shorter in the tree):")
    print("  root >=~ featured:  \(p.root >=~ p.featured)")
    print("  root >=~ views:     \(p.root >=~ p.views)")
    print("  featured >=~ engPath: \(p.featured >=~ p.engPath)")
    print("  featured >=~ views:   \(p.featured >=~ p.views)")
    print("  engPath >=~ views:    \(p.engPath >=~ p.views)")
    print("  featured >=~ owner:   \(p.featured >=~ p.owner)")
    print("  views >=~ likes:      \(p.views >=~ p.likes)")
    print()

    print("isSubpath (shorter <=~ longer in the tree):")
    print("  views <=~ engPath:  \(p.views <=~ p.engPath)")
    print("  views <=~ featured: \(p.views <=~ p.featured)")
    print("  views <=~ root:     \(p.views <=~ p.root)")
    print("  views <=~ owner:    \(p.views <=~ p.owner)")
    print("  views <=~ likes:    \(p.views <=~ p.likes)")
    print()

    print("Strict operators (>~ and <~):")
    print("  root >~ featured:     \(p.root >~ p.featured)")
    print("  root >~ views:        \(p.root >~ p.views)")
    print("  featured >~ views:    \(p.featured >~ p.views)")
    print("  featured >~ featured: \(p.featured >~ p.featured)")
    print("  views <~ featured:    \(p.views <~ p.featured)")
    print("  views <~ views:       \(p.views <~ p.views)")
    print()

    print("Reflexivity:")
    print("  root     >=~ root:     \(p.root >=~ p.root)")
    print("  featured >=~ featured: \(p.featured >=~ p.featured)")
    print("  views    >=~ views:    \(p.views >=~ p.views)")
    print()
}

private func runPartialOrderExamples_practicalUse(p: BlogPaths) {
    print("Transitivity — root >=~ featured, featured >=~ views, so root >=~ views:")
    print("  root >=~ featured: \(p.root >=~ p.featured)")
    print("  featured >=~ views:\(p.featured >=~ p.views)")
    print("  root >=~ views:    \(p.root >=~ p.views)  <- follows by transitivity")
    print()

    let changed = p.views
    print("Registered paths that must be re-evaluated when 'views' changes:")
    for (label, isSup) in [
        ("root", p.root.isSuperpath(of: changed)),
        ("featured", p.featured.isSuperpath(of: changed)),
        ("engPath", p.engPath.isSuperpath(of: changed)),
        ("views", p.views.isSuperpath(of: changed)),
        ("likes", p.likes.isSuperpath(of: changed)),
        ("owner", p.owner.isSuperpath(of: changed)),
    ] {
        let mark = isSup ? "✓" : "✗"
        print("  \(mark) \(label)")
    }
    print()

    print("components confirms the prefix relationship (HopSequence):")
    let rootPrefixFeatured: Bool = p.root.components.isPrefixOf(p.featured.components)
    let featuredPrefixEng: Bool = p.featured.components.isPrefixOf(p.engPath.components)
    let engPrefixViews: Bool = p.engPath.components.isPrefixOf(p.views.components)
    print("  root.components.isPrefixOf(featured): \(rootPrefixFeatured)")
    print("  featured.components.isPrefixOf(engPath): \(featuredPrefixEng)")
    print("  engPath.components.isPrefixOf(views): \(engPrefixViews)")
    print()
}

public func runPartialOrderExamples() {
    print("=== Partial Order: isSuperpath / isSubpath ===")
    print()
    let p = BlogPaths()
    runPartialOrderExamples_orderOps(p: p)
    runPartialOrderExamples_practicalUse(p: p)
}
