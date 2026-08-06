# law-verify corpus item-01 — minimal struct key paths

## Root type

```swift
struct Point {
    var x: Double
    var y: Double
}
```

## Intent

Add key paths via `#inductive` so callers can access `.x` and `.y` as `InductiveKeyPath`
values with `get` and `set` semantics.

## Expected outcome

The `#inductive` macro expands to an `InductiveKeyPath<Point, Double>` for each stored
property. The `law-verify` oracle asserts get/set round-trip laws on both key paths.
