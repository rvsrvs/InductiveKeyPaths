# Warning Suppression Rules

## Zero-warnings policy

`Package.swift` in this project is configured to treat warnings as errors.
**A clean build requires zero warnings.** Do not mark a phase complete until the
build log reports zero errors and zero warnings.

---

## Legitimate suppression patterns

### `@_silgen_name` and `@_cdecl` warnings (Embedded Swift)

Embedded Swift uses `@_cdecl` for C-callable entry points. The underscore-prefixed
attribute generates a `@_cdecl is experimental` warning in some toolchain versions.
Suppress only after confirming the warning is about an intentional `@_cdecl` usage:

```swift
// swiftlint:disable:next private_unit_test
@_cdecl("myEntryPoint")
public func myEntryPoint() { ... }
```

### `@_spi` attributes (internal SPI)

Some stdlib and SDK symbols are available only via `@_spi`. Their use generates a
"using imported SPI" warning. Suppress if and only if the SPI usage is intentional
and no public API exists:

```swift
@_spi(SomeSPI) import SomeModule
```

Document the SPI usage in a code comment explaining why no public API is available.

### Objective-C interop warnings

When bridging to Objective-C APIs that lack nullability annotations:

```swift
// Using unaudited Objective-C API — nullability is verified at call site
```

This is a code comment, not a suppression attribute. The warning itself should be
resolved by adding `?` or `!` annotations where appropriate.

---

## Suppression methods compared

| Method | Scope | When allowed |
|---|---|---|
| Fix the root cause | N/A | Always preferred |
| `@_silgen_name` / attribute correction | Per-declaration | Only when the attribute is correct but the warning is a false positive |
| `-suppress-warnings` flag | Whole target | **Never** — suppresses all warnings and hides regressions |
| `// swiftlint:disable:next` | Per-line | Only for SwiftLint warnings, with documented reason |
| `#if swift(>=X.Y)` guard | Version-conditional | When a warning is a toolchain regression fixed in a known version |

## What to do when a warning cannot be fixed

1. Confirm the warning is not a symptom of a real problem.
2. Check if a newer API resolves the issue (run `DocumentationSearch` first).
3. File a bug with `git bug bug new` labeled `deferred,kind:bug` documenting the warning
   source, why it cannot be fixed now, and the future resolution path.
4. Do not commit with the warning present — it blocks the build.

## `swiftlint` warnings

SwiftLint violations are separate from Swift compiler warnings. They are reported by
`swiftlint lint` and are also treated as errors in this project's CI.

Disable a SwiftLint rule for a single line with documented reason:

```swift
// swiftlint:disable:next force_cast  // reason: type is verified by prior guard
let value = something as! ExpectedType
```

Whole-file disable is not permitted without maintainer approval. See
`coding-standards/references/governance/` for the exception process.
