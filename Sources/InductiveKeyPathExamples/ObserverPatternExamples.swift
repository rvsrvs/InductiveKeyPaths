import InductiveKeyPath
import KeyPathAlgebra

/// Demonstrates a structural observer / invalidation system built on InductiveKeyPath.
///
/// The idea: observers register on paths into a model.  When a specific field
/// changes, every observer whose registered path is a superpath of the changed
/// path must be notified — it monitors something that encompasses the changed
/// field.  isSuperpath makes this check exact and type-safe.
///
/// Because InductiveKeyPathElement values expose componentKeyPaths, paths can be
/// stored in dictionaries keyed by their component sequence.
public func runObserverPatternExamples() {
    print("=== Observer / Invalidation Pattern ===")
    print()

    // A minimal observer registry.  In a real system this would fire closures;
    // here we just record which labels were notified.
    //
    // The closure accepts the changed path's componentKeyPaths ([String]) —
    // each registered entry compares its own components against the incoming sequence.
    struct ObserverEntry {
        let label: String
        let isSuperpath: ([String]) -> Bool
    }

    /// Build a registry entry for any InductiveKeyPathElement.
    /// Captures the registered path's componentKeyPaths at creation time and
    /// performs a prefix comparison when a change arrives.
    func makeEntry(
        label: String,
        path: some InductiveKeyPathElement
    ) -> ObserverEntry {
        let mine = path.componentKeyPaths
        return ObserverEntry(label: label) { theirs in
            guard mine.count <= theirs.count else { return false }
            return zip(mine, theirs).allSatisfy { $0 == $1 }
        }
    }

    // Observers at every level of the Blog → featured → engagement subtree,
    // plus an unrelated owner observer.
    let observers: [ObserverEntry] = [
        makeEntry(
            label: "whole-blog  (\\Blog.self)",
            path: InductiveKeyPath.Leaf(step: \Blog.self, name: "self")
        ),
        makeEntry(
            label: "featured    (\\Blog.featured)",
            path: InductiveKeyPath.Leaf(step: \Blog.featured, name: "featured")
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
        let notify = entry.isSuperpath(changedPath.componentKeyPaths)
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

    // MARK: Using component sequences as dictionary keys

    print("Paths as dictionary keys (keyed by component sequence):")
    print()

    // Two independently constructed paths representing the same chain.
    // Store by component sequence — same morphism → same key.
    let keyA = #inductive(\Blog.featured.engagement.views)
    let keyB = InductiveKeyPath.Branch(
        step: \Blog.featured, name: "featured",
        tail: InductiveKeyPath.Branch(
            step: \Post.engagement, name: "engagement",
            tail: InductiveKeyPath.Leaf(step: \Engagement.views, name: "views")
        )
    )

    var table: [[String]: String] = [:]
    table[keyA.componentKeyPaths] = "registered via #inductive"

    print("  keyA.componentKeyPaths == keyB.componentKeyPaths: \(keyA.componentKeyPaths == keyB.componentKeyPaths)")
    print("  table[keyB.componentKeyPaths]: \(table[keyB.componentKeyPaths] ?? "nil")")
    print("  (same component sequence → same key → same bucket)")
    print()
}
