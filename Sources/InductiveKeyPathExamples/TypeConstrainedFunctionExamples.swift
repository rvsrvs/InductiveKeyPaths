import InductiveKeyPath

/// Demonstrates how InductiveKeyPath<Root, Next, Value> enables functions
/// that only accept paths passing through a specific intermediate type.
///
/// Plain `KeyPath<Blog, Value>` cannot express this — any path from Blog to
/// Value is accepted. `InductiveKeyPath<Blog, Post, Value>` restricts callers
/// to paths whose first hop lands on Post, which the compiler enforces at the
/// call site.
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
            stats: AuthorStats(followers: 8_400, totalViews: 210_000)
        ),
        featured: Post(
            title: "The Power of Key Paths",
            engagement: Engagement(views: 4_500, likes: 312, shares: 89),
            wordCount: 1_400
        )
    )

    // readPostField only accepts paths that enter the featured Post.
    // The Next=Post constraint is enforced at the call site — you cannot
    // accidentally pass an author path here.
    func readPostField<V>(_ path: InductiveKeyPath<Blog, Post, V>, from blog: Blog) -> V {
        blog[keyPath: path.keyPath]
    }

    let postTitle:    InductiveKeyPath<Blog, Post, String> = #inductive(\Blog.featured.title)
    let postViews:    InductiveKeyPath<Blog, Post, Int>    = #inductive(\Blog.featured.engagement.views)
    let postLikes:    InductiveKeyPath<Blog, Post, Int>    = #inductive(\Blog.featured.engagement.likes)
    let postWordCount: InductiveKeyPath<Blog, Post, Int>   = #inductive(\Blog.featured.wordCount)

    print("Post-scoped paths (Next = Post):")
    print("  title:      \(readPostField(postTitle,     from: blog))")
    print("  views:      \(readPostField(postViews,     from: blog))")
    print("  likes:      \(readPostField(postLikes,     from: blog))")
    print("  word count: \(readPostField(postWordCount, from: blog))")
    print()

    // readAuthorField only accepts author-scoped paths.
    func readAuthorField<V>(_ path: InductiveKeyPath<Blog, Author, V>, from blog: Blog) -> V {
        blog[keyPath: path.keyPath]
    }

    let authorName:      InductiveKeyPath<Blog, Author, String> = #inductive(\Blog.owner.displayName)
    let authorBio:       InductiveKeyPath<Blog, Author, String> = #inductive(\Blog.owner.profile.bio)
    let authorFollowers: InductiveKeyPath<Blog, Author, Int>    = #inductive(\Blog.owner.stats.followers)
    let authorViews:     InductiveKeyPath<Blog, Author, Int>    = #inductive(\Blog.owner.stats.totalViews)

    print("Author-scoped paths (Next = Author):")
    print("  displayName: \(readAuthorField(authorName,      from: blog))")
    print("  bio:         \(readAuthorField(authorBio,       from: blog))")
    print("  followers:   \(readAuthorField(authorFollowers, from: blog))")
    print("  totalViews:  \(readAuthorField(authorViews,     from: blog))")
    print()

    // The compiler rejects mismatched Next types at the call site.
    // These two lines do NOT compile:
    //
    //   readPostField(authorName,  from: blog)
    //   // error: cannot convert value of type
    //   //   'InductiveKeyPath<Blog, Author, String>'
    //   //   to expected argument type
    //   //   'InductiveKeyPath<Blog, Post, String>'
    //
    //   readAuthorField(postViews, from: blog)
    //   // error: cannot convert value of type
    //   //   'InductiveKeyPath<Blog, Post, Int>'
    //   //   to expected argument type
    //   //   'InductiveKeyPath<Blog, Author, Int>'
    //
    // With plain KeyPath<Blog, Int>, both calls would compile — the distinction
    // between "a path through Post" and "a path through Author" is invisible.
    print("Next=Post and Next=Author are distinct types — cross-domain paths are")
    print("rejected at compile time, not discovered at runtime.")
    print()

    // Generic function parameterised on Next — works for any intermediate type.
    func describeField<N, V>(
        _ path: InductiveKeyPath<Blog, N, V>,
        label: String,
        from blog: Blog
    ) {
        let value = blog[keyPath: path.keyPath]
        let depth = path.componentKeyPaths.count
        print("  \(label): \(value)  (\(depth)-hop chain)")
    }

    print("Generic path inspection (any Next):")
    describeField(authorName,      label: "owner.displayName",               from: blog)
    describeField(postTitle,       label: "featured.title",                  from: blog)
    describeField(postViews,       label: "featured.engagement.views",       from: blog)
    describeField(authorFollowers, label: "owner.stats.followers",           from: blog)
    print()
}
