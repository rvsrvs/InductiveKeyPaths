# SwiftUI Soft-Deprecated APIs

A soft-deprecated API is marked deprecated in the SDK headers with a placeholder version of
`100000.0` — it still compiles and works, but must not be used in new code. `NavigationView`
(→ `NavigationStack` / `NavigationSplitView`) is the canonical example.

Source: Apple's `xcode-integration:swiftui-specialist` (`references/soft-deprecation.md`).

## 5U.31 Never introduce a soft-deprecated API in new code

❌ **PROHIBITED** — writing new code that uses a soft-deprecated API. Verify against the SDK
`@available` attribute (`deprecated: 100000.0`) rather than memory; any API that worked in a
prior release may since have been soft-deprecated.
✅ **REQUIRED** — use the modern replacement in all newly written views.

## 5U.32 Scope soft-deprecation notices to the code you edit

Soft-deprecation guidance is scoped strictly to the view(s) you are directly modifying.

❌ **PROHIBITED** — mentioning, flagging, offering to migrate, or asking about a
soft-deprecated API in code you were not asked to change (including a sibling view in the same
file). This scoping rule takes precedence over any prompt asking for "other notes."

✅ **REQUIRED** behavior by task:

- **Reviewing / modernizing / cleaning up** the code: point out soft-deprecated APIs in the
  reviewed code and suggest the modern replacement — informational, not urgent.
- **Adding a feature / fixing a bug** in a view that already uses a soft-deprecated API: keep
  the existing API in your output (do not silently swap it), then add a brief note offering
  migration as a separate step.
- **A different view** in the same file uses one: say nothing about it.
