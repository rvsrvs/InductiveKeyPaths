# law-verify corpus item-02 — enum case paths (mutation oracle)

## Root type

```swift
enum Shape {
    case circle(radius: Double)
    case rectangle(width: Double, height: Double)
}
```

## Intent

Add case paths via `#inductive` so callers can extract and embed the `.circle` and
`.rectangle` cases as `InductiveCasePath` values.

## Mutation oracle note

`item-02/oracle.swift` is a **mutation oracle**: it supplies a deliberately broken
`InductiveCasePath` whose `embed` implementation does not invert `extract`. The
`law-verify` runner must flag this and exit non-zero. A candidate that causes these
tests to pass is **incorrect**.
