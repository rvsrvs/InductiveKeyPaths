import InductiveKeyPath
import KeyPathAlgebra

/// Demonstrates how InductiveKeyPath.Branch<Root, Next, Tail> enables functions
/// that only accept paths passing through a specific intermediate type.
///
/// Plain `KeyPath<Blog, Value>` cannot express this — any path from Blog to
/// Value is accepted. `InductiveKeyPath.Branch<Blog, Post, some InductiveKeyPathElement<Post, V>>`
/// restricts callers to paths whose first hop lands on Post, which the compiler
/// enforces at the call site.
public func runTypeConstrainedFunctionExamples() {
    print("=== Type-Constrained Path Functions ===")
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

    /// readPostField only accepts paths that enter the featured Post.
    /// The Next=Post constraint is enforced at the call site — you cannot
    /// accidentally pass an author path here.
    func readPostField<V>(
        _ path: InductiveKeyPath.Branch<Blog, Post, some InductiveKeyPathElement<Post, V>>,
        from blog: Blog
    ) -> V {
        blog[keyPath: path.keyPath]
    }

    let postTitle = InductiveKeyPath.Branch(
        step: \Blog.featured, name: "featured",
        tail: InductiveKeyPath.Leaf(step: \Post.title, name: "title")
    )
    let postViews = InductiveKeyPath.Branch(
        step: \Blog.featured, name: "featured",
        tail: InductiveKeyPath.Branch(
            step: \Post.engagement, name: "engagement",
            tail: InductiveKeyPath.Leaf(step: \Engagement.views, name: "views")
        )
    )
    let postLikes = InductiveKeyPath.Branch(
        step: \Blog.featured, name: "featured",
        tail: InductiveKeyPath.Branch(
            step: \Post.engagement, name: "engagement",
            tail: InductiveKeyPath.Leaf(step: \Engagement.likes, name: "likes")
        )
    )
    let postWordCount = InductiveKeyPath.Branch(
        step: \Blog.featured, name: "featured",
        tail: InductiveKeyPath.Leaf(step: \Post.wordCount, name: "wordCount")
    )

    print("Post-scoped paths (Next = Post):")
    print("  title:      \(readPostField(postTitle, from: blog))")
    print("  views:      \(readPostField(postViews, from: blog))")
    print("  likes:      \(readPostField(postLikes, from: blog))")
    print("  word count: \(readPostField(postWordCount, from: blog))")
    print()

    /// readAuthorField only accepts author-scoped paths.
    func readAuthorField<V>(
        _ path: InductiveKeyPath.Branch<Blog, Author, some InductiveKeyPathElement<Author, V>>,
        from blog: Blog
    ) -> V {
        blog[keyPath: path.keyPath]
    }

    let authorName = InductiveKeyPath.Branch(
        step: \Blog.owner, name: "owner",
        tail: InductiveKeyPath.Leaf(step: \Author.displayName, name: "displayName")
    )
    let authorBio = InductiveKeyPath.Branch(
        step: \Blog.owner, name: "owner",
        tail: InductiveKeyPath.Branch(
            step: \Author.profile, name: "profile",
            tail: InductiveKeyPath.Leaf(step: \AuthorProfile.bio, name: "bio")
        )
    )
    let authorFollowers = InductiveKeyPath.Branch(
        step: \Blog.owner, name: "owner",
        tail: InductiveKeyPath.Branch(
            step: \Author.stats, name: "stats",
            tail: InductiveKeyPath.Leaf(step: \AuthorStats.followers, name: "followers")
        )
    )
    let authorViews = InductiveKeyPath.Branch(
        step: \Blog.owner, name: "owner",
        tail: InductiveKeyPath.Branch(
            step: \Author.stats, name: "stats",
            tail: InductiveKeyPath.Leaf(step: \AuthorStats.totalViews, name: "totalViews")
        )
    )

    print("Author-scoped paths (Next = Author):")
    print("  displayName: \(readAuthorField(authorName, from: blog))")
    print("  bio:         \(readAuthorField(authorBio, from: blog))")
    print("  followers:   \(readAuthorField(authorFollowers, from: blog))")
    print("  totalViews:  \(readAuthorField(authorViews, from: blog))")
    print()

    // The compiler rejects mismatched Next types at the call site.
    // These two lines do NOT compile:
    //
    //   readPostField(authorName,  from: blog)
    //   // error: cannot convert value of type
    //   //   'InductiveKeyPath.Branch<Blog, Author, ...>'
    //   //   to expected argument type
    //   //   'InductiveKeyPath.Branch<Blog, Post, ...>'
    //
    //   readAuthorField(postViews, from: blog)
    //   // error: cannot convert value of type
    //   //   'InductiveKeyPath.Branch<Blog, Post, ...>'
    //   //   to expected argument type
    //   //   'InductiveKeyPath.Branch<Blog, Author, ...>'
    //
    // With plain KeyPath<Blog, Int>, both calls would compile — the distinction
    // between "a path through Post" and "a path through Author" is invisible.
    print("Next=Post and Next=Author are distinct types — cross-domain paths are")
    print("rejected at compile time, not discovered at runtime.")
    print()

    /// Generic function parameterised on any InductiveKeyPathElement — works for any path type.
    func describeField(
        _ path: some InductiveKeyPathElement<Blog, some Any>,
        label: String,
        from blog: Blog
    ) {
        let value = blog[keyPath: path.keyPath]
        let depth = path.componentKeyPaths.count
        print("  \(label): \(value)  (\(depth)-hop chain)")
    }

    print("Generic path inspection (any Next):")
    describeField(authorName, label: "owner.displayName", from: blog)
    describeField(postTitle, label: "featured.title", from: blog)
    describeField(postViews, label: "featured.engagement.views", from: blog)
    describeField(authorFollowers, label: "owner.stats.followers", from: blog)
    print()
}
