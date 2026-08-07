import InductiveKeyPath
import KeyPathAlgebra
import TypeFamilies

/// Demonstrates how InductiveKeyPath.Branch<Root, Next, Tail> enables functions
/// that only accept paths passing through a specific intermediate type.
///
/// Plain `KeyPath<Blog, Value>` cannot express this — any path from Blog to
/// Value is accepted. `InductiveKeyPath.Branch<Blog, Post, some InductiveKeyPathElement<Post, V>>`
/// restricts callers to paths whose first hop lands on Post, which the compiler
/// enforces at the call site.
///
/// Phase 3: `name: StaticString` replaced by `hopID: PathHopID`. `#inductive` macro calls
/// are replaced by direct GADT construction using hop tokens from Models+HopTokens.swift.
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

    let postTitle = InductiveKeyPath.Branch(
        step: \Blog.featured, hopID: PathHopID(Blog.FeaturedHop.self),
        tail: InductiveKeyPath.Leaf(step: \.title, hopID: PathHopID(Post.TitleHop.self))
    )
    let postViews = InductiveKeyPath.Branch(
        step: \Blog.featured, hopID: PathHopID(Blog.FeaturedHop.self),
        tail: InductiveKeyPath.Branch(
            step: \.engagement, hopID: PathHopID(Post.EngagementHop.self),
            tail: InductiveKeyPath.Leaf(step: \.views, hopID: PathHopID(Engagement.ViewsHop.self))
        )
    )
    let postLikes = InductiveKeyPath.Branch(
        step: \Blog.featured, hopID: PathHopID(Blog.FeaturedHop.self),
        tail: InductiveKeyPath.Branch(
            step: \.engagement, hopID: PathHopID(Post.EngagementHop.self),
            tail: InductiveKeyPath.Leaf(step: \.likes, hopID: PathHopID(Engagement.LikesHop.self))
        )
    )
    let postWordCount = InductiveKeyPath.Branch(
        step: \Blog.featured, hopID: PathHopID(Blog.FeaturedHop.self),
        tail: InductiveKeyPath.Leaf(step: \.wordCount, hopID: PathHopID(Post.WordCountHop.self))
    )
    print("Post-scoped paths (Next = Post):")
    print("  title:      \(readPostField(postTitle, from: blog))")
    print("  views:      \(readPostField(postViews, from: blog))")
    print("  likes:      \(readPostField(postLikes, from: blog))")
    print("  word count: \(readPostField(postWordCount, from: blog))")
    print()
}

private func runTypeConstrainedFunctionExamples_authorScoped(blog: Blog) {
    func readAuthorField<V>(
        _ path: InductiveKeyPath.Branch<Blog, Author, some InductiveKeyPathElement<Author, V>>,
        from blog: Blog
    ) -> V {
        blog[keyPath: path.keyPath]
    }

    let authorName = InductiveKeyPath.Branch(
        step: \Blog.owner, hopID: PathHopID(Blog.OwnerHop.self),
        tail: InductiveKeyPath.Leaf(step: \.displayName, hopID: PathHopID(Author.DisplayNameHop.self))
    )
    let authorBio = InductiveKeyPath.Branch(
        step: \Blog.owner, hopID: PathHopID(Blog.OwnerHop.self),
        tail: InductiveKeyPath.Branch(
            step: \.profile, hopID: PathHopID(Author.ProfileHop.self),
            tail: InductiveKeyPath.Leaf(step: \.bio, hopID: PathHopID(AuthorProfile.BioHop.self))
        )
    )
    let authorFollowers = InductiveKeyPath.Branch(
        step: \Blog.owner, hopID: PathHopID(Blog.OwnerHop.self),
        tail: InductiveKeyPath.Branch(
            step: \.stats, hopID: PathHopID(Author.StatsHop.self),
            tail: InductiveKeyPath.Leaf(
                step: \.followers, hopID: PathHopID(AuthorStats.FollowersHop.self)
            )
        )
    )
    let authorViews = InductiveKeyPath.Branch(
        step: \Blog.owner, hopID: PathHopID(Blog.OwnerHop.self),
        tail: InductiveKeyPath.Branch(
            step: \.stats, hopID: PathHopID(Author.StatsHop.self),
            tail: InductiveKeyPath.Leaf(
                step: \.totalViews, hopID: PathHopID(AuthorStats.TotalViewsHop.self)
            )
        )
    )
    print("Author-scoped paths (Next = Author):")
    print("  displayName: \(readAuthorField(authorName, from: blog))")
    print("  bio:         \(readAuthorField(authorBio, from: blog))")
    print("  followers:   \(readAuthorField(authorFollowers, from: blog))")
    print("  totalViews:  \(readAuthorField(authorViews, from: blog))")
    print()
    print("Next=Post and Next=Author are distinct types — cross-domain paths are")
    print("rejected at compile time, not discovered at runtime.")
    print()
    runTypeConstrainedFunctionExamples_generic(
        blog: blog, authorName: authorName, authorFollowers: authorFollowers
    )
}

private func runTypeConstrainedFunctionExamples_generic(
    blog: Blog,
    authorName: InductiveKeyPath.Branch<Blog, Author, InductiveKeyPath.Leaf<Author, String>>,
    authorFollowers: InductiveKeyPath.Branch<
        Blog, Author,
        InductiveKeyPath.Branch<Author, AuthorStats, InductiveKeyPath.Leaf<AuthorStats, Int>>
    >
) {
    func describeField(
        _ path: some InductiveKeyPathElement<Blog, some Any>,
        label: String,
        from blog: Blog
    ) {
        let value = blog[keyPath: path.keyPath]
        let isSelfPrefix = path.components.isPrefixOf(path.components)
        print("  \(label): \(value)  (components isPrefixOf self: \(isSelfPrefix))")
    }
    let postTitle = InductiveKeyPath.Branch(
        step: \Blog.featured, hopID: PathHopID(Blog.FeaturedHop.self),
        tail: InductiveKeyPath.Leaf(step: \.title, hopID: PathHopID(Post.TitleHop.self))
    )
    let postViews = InductiveKeyPath.Branch(
        step: \Blog.featured, hopID: PathHopID(Blog.FeaturedHop.self),
        tail: InductiveKeyPath.Branch(
            step: \.engagement, hopID: PathHopID(Post.EngagementHop.self),
            tail: InductiveKeyPath.Leaf(step: \.views, hopID: PathHopID(Engagement.ViewsHop.self))
        )
    )
    print("Generic path inspection (any Next):")
    describeField(authorName, label: "owner.displayName", from: blog)
    describeField(postTitle, label: "featured.title", from: blog)
    describeField(postViews, label: "featured.engagement.views", from: blog)
    describeField(authorFollowers, label: "owner.stats.followers", from: blog)
    print()
}

public func runTypeConstrainedFunctionExamples() {
    print("=== Type-Constrained Path Functions ===")
    print()
    let blog = makeConstrainedExampleBlog()
    runTypeConstrainedFunctionExamples_postScoped(blog: blog)
    runTypeConstrainedFunctionExamples_authorScoped(blog: blog)
}
