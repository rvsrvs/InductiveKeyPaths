import InductiveKeyPath
import KeyPathAlgebra
import TypeFamilies

/// Demonstrates a structural observer / invalidation system built on InductiveKeyPath.
///
/// The idea: observers register on paths into a model. When a specific field
/// changes, every observer whose registered path is a superpath of the changed
/// path must be notified — it monitors something that encompasses the changed
/// field. `isSuperpath` makes this check exact and type-safe.
///
/// Phase 3: `componentKeyPaths` ([String]) removed. The observer registry now uses
/// `isSuperpath` directly (via `HopSequence.isPrefixOf`). Each `ObserverEntry`
/// captures its registered path's `components` at creation time and calls
/// `mine.isPrefixOf(other.components)` at notification time.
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
    InductiveKeyPath.Branch(
        step: \Blog.featured, hopID: PathHopID(Blog.FeaturedHop.self),
        tail: InductiveKeyPath.Branch(
            step: \.engagement, hopID: PathHopID(Post.EngagementHop.self),
            tail: InductiveKeyPath.Leaf(step: \.views, hopID: PathHopID(Engagement.ViewsHop.self))
        )
    )
}

private func runObserverPatternExamples_registry() {
    let wholeBlogPath = InductiveKeyPath.Leaf(step: \Blog.self, hopID: PathHopID(SelfHop.self))
    let featuredPath = InductiveKeyPath.Leaf(
        step: \Blog.featured, hopID: PathHopID(Blog.FeaturedHop.self)
    )
    let engagementPath = InductiveKeyPath.Branch(
        step: \Blog.featured, hopID: PathHopID(Blog.FeaturedHop.self),
        tail: InductiveKeyPath.Leaf(step: \.engagement, hopID: PathHopID(Post.EngagementHop.self))
    )
    let viewsPath = makeBlogViewsPath()
    let likesPath = InductiveKeyPath.Branch(
        step: \Blog.featured, hopID: PathHopID(Blog.FeaturedHop.self),
        tail: InductiveKeyPath.Branch(
            step: \.engagement, hopID: PathHopID(Post.EngagementHop.self),
            tail: InductiveKeyPath.Leaf(step: \.likes, hopID: PathHopID(Engagement.LikesHop.self))
        )
    )
    let ownerNamePath = InductiveKeyPath.Branch(
        step: \Blog.owner, hopID: PathHopID(Blog.OwnerHop.self),
        tail: InductiveKeyPath.Leaf(
            step: \.displayName, hopID: PathHopID(Author.DisplayNameHop.self)
        )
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
