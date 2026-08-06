# route-verify corpus item-01 — minimal route contract

## Route contract

```swift
// Route: /users/{id}
// Method: GET
// Response: User
struct GetUserRoute {
    let id: Int
}
```

## Intent

Apply `route-verify` to confirm that `GetUserRoute` satisfies the route contract:
the path template `/users/{id}` round-trips through `encode`/`decode` for a sample
`id` value, and the response type `User` decodes successfully from a fixture JSON body.

## Expected outcome

`route-verify` passes; all contract assertions hold. The encode/decode round-trip
law holds: `decode(encode(route)) == route`.
