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

---
