# route-verify corpus item-02 — route contract with method mismatch (mutation oracle)

## Route contract

```swift
// Route: /items/{id}
// Method: DELETE
// Response: Void (204 No Content)
struct DeleteItemRoute {
    let id: String
}
```

## Intent

Apply `route-verify` to a `DeleteItemRoute` definition that has a bug: its encoder
emits `"POST"` instead of `"DELETE"`, violating the method-contract law.

## Mutation oracle note

`item-02/oracle.swift` is a **mutation oracle**: it supplies a deliberately broken
encoder whose method field does not match the declared contract. The `route-verify`
runner must flag this and exit non-zero. A candidate that causes these tests to pass
is **incorrect**.
