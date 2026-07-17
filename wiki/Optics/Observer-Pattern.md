---
type: knowledge
domain: tech
created: 2026-07-15
updated: 2026-07-15
confidence: high
---

# Observer / Invalidation Pattern

Structural observer system built on [[InductiveKeyPath]]: observers register on paths into a model; when a field changes, every observer whose registered path is a **superpath** of the changed path is notified.

This is the canonical example showing why plain `KeyPath<Root, Value>` is insufficient and why [[InductiveKeyPath]] is required for runtime path algebra.

#optics #swift #observer #architecture #isSuperpath

---

## The Pattern

```
Change at: \Blog.featured.engagement.views

▶ NOTIFY  \Blog.self                        — identity, superpath of everything
▶ NOTIFY  \Blog.featured                    — ancestor of engagement.views
▶ NOTIFY  \Blog.featured.engagement         — direct parent of views
▶ NOTIFY  \Blog.featured.engagement.views   — the changed path itself (reflexive)
  skip    \Blog.featured.engagement.likes   — sibling, not an ancestor
  skip    \Blog.owner.displayName           — different branch entirely
```

The notification predicate is: *does the observer's registered path form a prefix of the changed path?*
This is exactly the `>=~` (extensional `isSuperpath`) operator in [[OpticsAlgebra]].

---

## Why Plain `KeyPath` Is Insufficient

Swift's `KeyPath<Root, Value>` erases all intermediate types — a performance trade-off for direct
memory-layout access. This makes prefix comparison impossible:

- There is no `componentKeyPaths` decomposition on a bare `KeyPath`
- There is no way to ask whether `\Blog.featured` is a prefix of `\Blog.featured.engagement.views`
- The type system knows `Root` and `Value` only — the chain of intermediate hops is gone

Concretely: if you register an observer as `KeyPath<Blog, Post>` (for `\Blog.featured`) and a change
arrives as `KeyPath<Blog, Int>` (for `\Blog.featured.engagement.views`), there is no safe, general,
type-preserving way to compare them for a prefix relationship. You need the hop-by-hop sequence —
exactly what plain `KeyPath` discards.

---

## Why InductiveKeyPath Is Required

`InductiveKeyPath<Root, Next, Value>` preserves the first intermediate type (`Next`) and chains
further hops via the `InductiveKeyPathElement` existential. Each value exposes:

```swift
var componentKeyPaths: [AnyKeyPath]   // cut-eliminated hop sequence (normal form)
```

Superpath comparison becomes a simple prefix check over this sequence:

```swift
guard mine.count <= theirs.count else { return false }
return zip(mine, theirs).allSatisfy { $0 == $1 }
```

This is precisely `>=~` (extensional superpath) from [[OpticsAlgebra]]. The observer entry captures
this closure at registration time:

```swift
func makeEntry(
    label: String,
    path: InductiveKeyPath<some Any, some Any, some Any>
) -> ObserverEntry {
    ObserverEntry(label: label) { changed in
        let mine   = path.componentKeyPaths
        let theirs = changed.componentKeyPaths
        guard mine.count <= theirs.count else { return false }
        return zip(mine, theirs).allSatisfy { $0 == $1 }
    }
}
```

`componentKeyPaths` is computed once at registration. Notification dispatch is O(depth) — minimal
overhead for arbitrarily deep model trees.

---

## Heterogeneous Observer Registries

Observers may cover paths of different types (different `Next` and `Value`). The entry stores only the
closure and a label; type information is captured inside the closure but not exposed, allowing a
homogeneous `[ObserverEntry]` array. The changed path is passed as `any InductiveKeyPathElement` —
the existential that [[GADT]] explains is the necessary cost of erasing the inner intermediate type.

This is the key manoeuvre: the `isSuperpath` predicate is type-erased at the entry boundary (via
the closure), while the path comparison itself remains structurally sound inside, operating on the
concrete `componentKeyPaths` arrays.

---

## Paths as Dictionary Keys

Because `InductiveKeyPath` is `Hashable` (hashing over `componentKeyPaths`), paths can be stored
directly as dictionary keys in observer registries or change-set tables:

```swift
var table: [InductiveKeyPath<Blog, Post, Int>: String] = [:]

// Two independently constructed paths for \Blog.featured.engagement.views:
let keyA: InductiveKeyPath<_, Post, Int> = #inductive(\Blog.featured.engagement.views)
let keyB = InductiveKeyPath(\Blog.featured, .init(\Post.engagement, \Engagement.views))

table[keyA] = "registered via #inductive"
print(table[keyB])   // "registered via #inductive" — same components → same hash → same bucket
```

Same `componentKeyPaths` sequence → same hash → same bucket. Plain `KeyPath` equality is
identity-based, not structural; two independently created key paths for the same chain may not
compare equal. `InductiveKeyPath` equality is always structural.

---

## The Reflexive, Antisymmetric Prefix Order

The `isSuperpath` check is reflexive (`p >=~ p` always holds — every path is a superpath of itself,
since an equal sequence is trivially a prefix). This is why the observer registered on
`\Blog.featured.engagement.views` is notified when exactly that path changes.

The full algebra is:

| Case | Result |
|---|---|
| `mine == theirs` | equal (notify) |
| `mine` is a strict prefix of `theirs` | superpath (notify) |
| `theirs` is a strict prefix of `mine` | subpath (skip) |
| no prefix relationship | unrelated (skip) |

Use `classify(lhs, rhs)` from [[OpticsAlgebra]] to get the full `KeyPathRelationship` enum.

---

## Source

`Sources/InductiveKeyPathExamples/ObserverPatternExamples.swift` — `runObserverPatternExamples()`

See also: [[OpticsAlgebra]] (`>=~`, `isSuperpath`, `classify`), [[InductiveKeyPath]],
[[KeyPathElement]], [[GADT]]
