import InductiveKeyPath
import KeyPathAlgebra
import TypeFamilies

/// Demonstrates how `InductiveKeyPath.Branch<Root, Next, Tail>` enables functions
/// that only accept paths passing through a specific intermediate type.
///
/// Paths are built with `leaf(_:)`/`branch(_:tail:)` so the concrete `Next` type
/// is visible to the constrained helpers.
// MARK: - TypeConstrainedFunctionExamples helpers

private func makeConstrainedExampleBlog() -> Blog {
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

private func runTypeConstrainedFunctionExamples_postScoped(blog: Blog) {
    func readPostField<V>(
        _ path: InductiveKeyPath.Branch<Blog, Post, some InductiveKeyPathElement<Post, V>>,
        from blog: Blog
    ) -> V {
        blog[keyPath: path.keyPath]
    }

    print("Post-scoped paths (Next = Post):")
    print(
        "  title:      \(readPostField(InductiveKeyPath.branch(Blog.FeaturedHop.self, tail: InductiveKeyPath.leaf(Post.TitleHop.self)), from: blog))"
    )
    print(
        "  views:      \(readPostField(InductiveKeyPath.branch(Blog.FeaturedHop.self, tail: InductiveKeyPath.branch(Post.EngagementHop.self, tail: InductiveKeyPath.leaf(Engagement.ViewsHop.self))), from: blog))"
    )
    print(
        "  likes:      \(readPostField(InductiveKeyPath.branch(Blog.FeaturedHop.self, tail: InductiveKeyPath.branch(Post.EngagementHop.self, tail: InductiveKeyPath.leaf(Engagement.LikesHop.self))), from: blog))"
    )
    print(
        "  word count: \(readPostField(InductiveKeyPath.branch(Blog.FeaturedHop.self, tail: InductiveKeyPath.leaf(Post.WordCountHop.self)), from: blog))"
    )
    print()
}

private func runTypeConstrainedFunctionExamples_authorScoped(blog: Blog) {
    func readAuthorField<V>(
        _ path: InductiveKeyPath.Branch<Blog, Author, some InductiveKeyPathElement<Author, V>>,
        from blog: Blog
    ) -> V {
        blog[keyPath: path.keyPath]
    }

    print("Author-scoped paths (Next = Author):")
    print(
        "  displayName: \(readAuthorField(InductiveKeyPath.branch(Blog.OwnerHop.self, tail: InductiveKeyPath.leaf(Author.DisplayNameHop.self)), from: blog))"
    )
    print(
        "  bio:         \(readAuthorField(InductiveKeyPath.branch(Blog.OwnerHop.self, tail: InductiveKeyPath.branch(Author.ProfileHop.self, tail: InductiveKeyPath.leaf(AuthorProfile.BioHop.self))), from: blog))"
    )
    print(
        "  followers:   \(readAuthorField(InductiveKeyPath.branch(Blog.OwnerHop.self, tail: InductiveKeyPath.branch(Author.StatsHop.self, tail: InductiveKeyPath.leaf(AuthorStats.FollowersHop.self))), from: blog))"
    )
    print(
        "  totalViews:  \(readAuthorField(InductiveKeyPath.branch(Blog.OwnerHop.self, tail: InductiveKeyPath.branch(Author.StatsHop.self, tail: InductiveKeyPath.leaf(AuthorStats.TotalViewsHop.self))), from: blog))"
    )
    print()
    print("Next=Post and Next=Author are distinct types — cross-domain paths are")
    print("rejected at compile time, not discovered at runtime.")
    print()
    runTypeConstrainedFunctionExamples_generic(blog: blog)
}

private func runTypeConstrainedFunctionExamples_generic(blog: Blog) {
    func describeField(
        _ path: some InductiveKeyPathElement<Blog, some Any>,
        label: String,
        from blog: Blog
    ) {
        let value = blog[keyPath: path.keyPath]
        let isSelfPrefix = path.components.isPrefixOf(path.components)
        print("  \(label): \(value)  (components isPrefixOf self: \(isSelfPrefix))")
    }
    print("Generic path inspection (any Next):")
    describeField(
        InductiveKeyPath.branch(Blog.OwnerHop.self, tail: InductiveKeyPath.leaf(Author.DisplayNameHop.self)),
        label: "owner.displayName",
        from: blog
    )
    describeField(
        InductiveKeyPath.branch(Blog.FeaturedHop.self, tail: InductiveKeyPath.leaf(Post.TitleHop.self)),
        label: "featured.title",
        from: blog
    )
    describeField(
        InductiveKeyPath.branch(
            Blog.FeaturedHop.self,
            tail: InductiveKeyPath.branch(Post.EngagementHop.self, tail: InductiveKeyPath.leaf(Engagement.ViewsHop.self))
        ),
        label: "featured.engagement.views",
        from: blog
    )
    describeField(
        InductiveKeyPath.branch(
            Blog.OwnerHop.self,
            tail: InductiveKeyPath.branch(
                Author.StatsHop.self,
                tail: InductiveKeyPath.leaf(AuthorStats.FollowersHop.self)
            )
        ),
        label: "owner.stats.followers",
        from: blog
    )
    print()
}

public func runTypeConstrainedFunctionExamples() {
    print("=== Type-Constrained Path Functions ===")
    print()
    let blog = makeConstrainedExampleBlog()
    runTypeConstrainedFunctionExamples_postScoped(blog: blog)
    runTypeConstrainedFunctionExamples_authorScoped(blog: blog)
}
