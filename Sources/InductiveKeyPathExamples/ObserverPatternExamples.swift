import InductiveKeyPath
import KeyPathAlgebra

/// Demonstrates a structural observer / invalidation system built on InductiveKeyPath.
///
/// The idea: observers register on paths into a model.  When a specific field
/// changes, every observer whose registered path is a superpath of the changed
/// path must be notified — it monitors something that encompasses the changed
/// field.  isSuperpath makes this check exact and type-safe.
///
/// Because AnyInductiveKeyPath is Hashable, paths can be stored directly as
/// dictionary keys.
public func runObserverPatternExamples() {
    print("=== Observer / Invalidation Pattern ===")
    print()

    // A minimal observer registry.  In a real system this would fire closures;
    // here we just record which labels were notified.
    //
    // The closure accepts any InductiveKeyPathElement — the changed path is
    // passed directly and each registered path checks isSuperpath via components.
    struct ObserverEntry {
        let label: String
        let isSuperpath: (any InductiveKeyPathElement) -> Bool
    }

    /// Build a registry entry for any InductiveKeyPathElement.
    /// The closure captures the registered path and calls isSuperpath when a change
    /// arrives, delegating to InductiveKeyPathElement's own prefix-comparison logic.
    func makeEntry(
        label: String,
        path: some InductiveKeyPathElement
    ) -> ObserverEntry {
        ObserverEntry(label: label) { changed in
            let mine = path.componentKeyPaths
            let theirs = changed.componentKeyPaths
            guard mine.count <= theirs.count else { return false }
            return zip(mine, theirs).allSatisfy { $0 == $1 }
        }
    }

    // Observers at every level of the Blog → featured → engagement subtree,
    // plus an unrelated owner observer.
    let observers: [ObserverEntry] = [
        makeEntry(
            label: "whole-blog  (\\Blog.self)",
            path: InductiveKeyPathLeaf(step: \Blog.self, name: "self")
        ),
        makeEntry(
            label: "featured    (\\Blog.featured)",
            path: InductiveKeyPathLeaf(step: \Blog.featured, name: "featured")
        ),
        makeEntry(
            label: "engagement  (\\Blog.featured.engagement)",
            path: #inductive(\Blog.featured.engagement)
        ),
        makeEntry(
            label: "views       (\\Blog.featured.engagement.views)",
            path: #inductive(\Blog.featured.engagement.views)
        ),
        makeEntry(
            label: "likes       (\\Blog.featured.engagement.likes)",
            path: #inductive(\Blog.featured.engagement.likes)
        ),
        makeEntry(
            label: "owner-name  (\\Blog.owner.displayName)",
            path: #inductive(\Blog.owner.displayName)
        ),
    ]

    // Simulate a change at \Blog.featured.engagement.views.
    let changedPath = #inductive(\Blog.featured.engagement.views)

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
    let keyA = #inductive(\Blog.featured.engagement.views)
    let keyB = AnyInductiveKeyPath(
        InductiveKeyPathBranch(
            step: \Blog.featured, name: "featured",
            tail: InductiveKeyPathBranch(
                step: \Post.engagement, name: "engagement",
                tail: InductiveKeyPathLeaf(step: \Engagement.views, name: "views")
            )
        )
    )

    var table: [AnyInductiveKeyPath<Blog, Int>: String] = [:]
    table[keyA] = "registered via #inductive"

    print("  keyA == keyB:          \(keyA == keyB)")
    print("  table[keyB]:           \(table[keyB] ?? "nil")")
    print("  (same component sequence → same hash → same bucket)")
    print()
}
