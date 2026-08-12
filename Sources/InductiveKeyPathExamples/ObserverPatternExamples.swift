import InductiveKeyPath
import KeyPathAlgebra
import TypeFamilies

/// Demonstrates a structural observer / invalidation system built on InductiveKeyPath.
///
/// Observers register on `leaf(_:)`/`branch(_:tail:)` paths. When a field changes,
/// every observer whose registered path is a superpath of the changed path is notified.
// MARK: - ObserverPatternExamples helpers

private struct ObserverEntry: Sendable {
    let label: String
    private let _prefixCheck: @Sendable (any HopSequence) -> Bool

    init(label: String, path: some InductiveKeyPath.Induction) {
        self.label = label
        let mine = path.components
        self._prefixCheck = { other in mine.isPrefixOf(other) }
    }

    func isSuperpath(of changedPath: some InductiveKeyPath.Induction) -> Bool {
        _prefixCheck(changedPath.components)
    }
}

private func makeBlogViewsPath() -> InductiveKeyPath.Branch<
    Blog, Post, InductiveKeyPath.Branch<Post, Engagement, InductiveKeyPath.Leaf<Engagement, Int>>
> {
    InductiveKeyPath.branch(
        Blog.FeaturedHop.self,
        tail: InductiveKeyPath.branch(
            Post.EngagementHop.self,
            tail: InductiveKeyPath.leaf(Engagement.ViewsHop.self)
        )
    )
}

private func runObserverPatternExamples_registry() {
    let wholeBlogPath = InductiveKeyPath.leaf(Blog.IdentityHop.self)
    let featuredPath = InductiveKeyPath.leaf(Blog.FeaturedHop.self)
    let engagementPath = InductiveKeyPath.branch(
        Blog.FeaturedHop.self,
        tail: InductiveKeyPath.leaf(Post.EngagementHop.self)
    )
    let viewsPath = makeBlogViewsPath()
    let likesPath = InductiveKeyPath.branch(
        Blog.FeaturedHop.self,
        tail: InductiveKeyPath.branch(
            Post.EngagementHop.self,
            tail: InductiveKeyPath.leaf(Engagement.LikesHop.self)
        )
    )
    let ownerNamePath = InductiveKeyPath.branch(
        Blog.OwnerHop.self,
        tail: InductiveKeyPath.leaf(Author.DisplayNameHop.self)
    )
    let observers: [ObserverEntry] = [
        ObserverEntry(label: "whole-blog  (\\Blog.self)", path: wholeBlogPath),
        ObserverEntry(label: "featured    (\\Blog.featured)", path: featuredPath),
        ObserverEntry(label: "engagement  (\\Blog.featured.engagement)", path: engagementPath),
        ObserverEntry(label: "views       (\\Blog.featured.engagement.views)", path: viewsPath),
        ObserverEntry(label: "likes       (\\Blog.featured.engagement.likes)", path: likesPath),
        ObserverEntry(label: "owner-name  (\\Blog.owner.displayName)", path: ownerNamePath),
    ]
    let changedPath = makeBlogViewsPath()
    print("Change detected at path: \\Blog.featured.engagement.views")
    print()
    print("Notifying observers whose registered path is a superpath of the changed path:")
    print()
    for entry in observers {
        let notify = entry.isSuperpath(of: changedPath)
        let mark = notify ? "▶ NOTIFY" : "  skip  "
        print("  \(mark)  \(entry.label)")
    }
    print()
}

private func runObserverPatternExamples_extensional() {
    print("Extensional equality via ~= and isSuperpath:")
    print()
    let keyA = makeBlogViewsPath()
    let keyB = makeBlogViewsPath()
    print("  keyA ~= keyB (same chain): \(keyA ~= keyB)")
    print(
        "  keyA.isSuperpath(of: keyB) && keyB.isSuperpath(of: keyA): \(keyA.isSuperpath(of: keyB) && keyB.isSuperpath(of: keyA))"
    )
    print()
}

public func runObserverPatternExamples() {
    print("=== Observer / Invalidation Pattern ===")
    print()
    runObserverPatternExamples_registry()
    runObserverPatternExamples_extensional()
}
