# Error Handling

## 8.1 Typed Errors Only

All error handling MUST use typed throws:

✅ **REQUIRED:**

```swift
enum ValidationError: Error {
    case invalidDimension
    case typeMismatch
}

func validate() throws(ValidationError) { ... }
```

### 8.2 Result Types

Consider using Result types for recoverable errors:

✅ **ALLOWED:**

```swift
func parse() -> Result<Value, ParseError> { ... }
```

### 8.3 Runtime Issue Reporting

Use `reportIssue` (from `IssueReporting` via `xctest-dynamic-overlay`) for
programmer errors — violations of internal preconditions that should never occur
in correct usage. Issues surface as test failures in tests and as purple runtime
warnings in Xcode; they do not crash the process.

```swift
// ✅ CORRECT — use reportIssue for programmer contract violations
func embed(_ value: Value) -> Root {
    guard let result = _embed(value) else {
        reportIssue("embed(_:) unexpectedly returned nil for \(value)")
        return fallback
    }
    return result
}
```

- **DO** use `reportIssue` for programmer errors (API misuse, broken invariants).
- **DO NOT** use `reportIssue` for expected runtime conditions or user-facing errors.
- **DO NOT** replace `assertionFailure`/`preconditionFailure` for invariants that should crash — keep those.
- **DO** use `withErrorReporting` to catch and surface thrown errors non-fatally:

```swift
withErrorReporting {
    try performRiskyOperation()
}
```

---
