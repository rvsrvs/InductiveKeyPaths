import KeyPathAlgebra
@_spi(Internals) import InductiveKeyPath

/// Demonstrates a structural observer / invalidation system built on InductiveKeyPath.
///
/// The idea: observers register on paths into a model.  When a specific field
/// changes, every observer whose registered path is a superpath of the changed
/// path must be notified — it monitors something that encompasses the changed
/// field.  isSuperpath makes this check exact and type-safe.
///
/// Because InductiveKeyPath is Hashable, paths can be stored directly as
/// dictionary keys (using AnyHashable for heterogeneous collections).
public func runObserverPatternExamples() {
    print("=== Observer / Invalidation Pattern ===")
    print()

    // A minimal observer registry.  In a real system this would fire closures;
    // here we just record which labels were notified.
    //
    // The closure accepts any _InductiveKeyPathComponents — the changed path is
    // passed directly and each registered path calls isSuperpath on it.
    struct ObserverEntry {
        let label: String
        let isSuperpath: (any _InductiveKeyPathComponents) -> Bool
    }

    /// Build a registry entry for any InductiveKeyPath.
    /// The closure captures the registered path and calls isSuperpath when a change
    /// arrives, delegating to InductiveKeyPath's own prefix-comparison logic.
    func makeEntry<R, N, V>(
        label: String,
        path: InductiveKeyPath<R, N, V>
    ) -> ObserverEntry {
        ObserverEntry(label: label) { changed in
            guard let ikp = changed as? InductiveKeyPath<R, N, V> else {
                // Different concrete type — fall back to component-level comparison.
                let mine = path.componentKeyPaths
                let theirs = changed.componentKeyPaths
                guard mine.count <= theirs.count else { return false }
                return zip(mine, theirs).allSatisfy { $0 == $1 }
            }
            return path.isSuperpath(of: ikp)
        }
    }

    // Observers at every level of the Blog → featured → engagement subtree,
    // plus an unrelated owner observer.
    let observers: [ObserverEntry] = [
        makeEntry(
            label: "whole-blog  (\\Blog.self)",
            path: InductiveKeyPath<Blog, Never, Blog>(keyPath: \Blog.self)
        ),
        makeEntry(
            label: "featured    (\\Blog.featured)",
            path: InductiveKeyPath<Blog, Never, Post>(keyPath: \Blog.featured)
        ),
        makeEntry(
            label: "engagement  (\\Blog.featured.engagement)",
            path: #inductive(\Blog.featured.engagement) as InductiveKeyPath<Blog, Post, Engagement>
        ),
        makeEntry(
            label: "views       (\\Blog.featured.engagement.views)",
            path: #inductive(\Blog.featured.engagement.views) as InductiveKeyPath<Blog, Post, Int>
        ),
        makeEntry(
            label: "likes       (\\Blog.featured.engagement.likes)",
            path: #inductive(\Blog.featured.engagement.likes) as InductiveKeyPath<Blog, Post, Int>
        ),
        makeEntry(
            label: "owner-name  (\\Blog.owner.displayName)",
            path: #inductive(\Blog.owner.displayName) as InductiveKeyPath<Blog, Author, String>
        ),
    ]

    // Simulate a change at \Blog.featured.engagement.views.
    let changedPath: InductiveKeyPath<_, Post, _> = #inductive(\Blog.featured.engagement.views)

    print("Change detected at path: \\Blog.featured.engagement.views")
    print()
    print("Notifying observers whose registered path is a superpath of the changed path:")
    print()
    for entry in observers {
        let notify = entry.isSuperpath(changedPath)
        let mark = notify ? "▶ NOTIFY" : "  skip  "
        print("  \(mark)  \(entry.label)")
    }
    print()

    // Expected output:
    //   ▶ NOTIFY  whole-blog  — identity, superpath of everything
    //   ▶ NOTIFY  featured    — ancestor of engagement.views
    //   ▶ NOTIFY  engagement  — direct parent of views
    //   ▶ NOTIFY  views       — the changed path itself (reflexive)
    //     skip    likes       — sibling, not an ancestor
    //     skip    owner-name  — different branch entirely

    // MARK: Using paths as dictionary keys

    print("Paths as dictionary keys (structural equality via Hashable):")
    print()

    // Two independently constructed paths representing the same chain.
    let keyA: InductiveKeyPath<_, Post, Int> = #inductive(\Blog.featured.engagement.views)
    let keyB = InductiveKeyPath(\Blog.featured, .init(\Post.engagement, \Engagement.views))

    var table: [InductiveKeyPath<Blog, Post, Int>: String] = [:]
    table[keyA] = "registered via #inductive"

    print("  keyA == keyB:          \(keyA == keyB)")
    print("  table[keyB]:           \(table[keyB] ?? "nil")")
    print("  (same component sequence → same hash → same bucket)")
    print()
}
