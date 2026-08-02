# Memory Management and ~Copyable

An important feature of the entire InductiveKeyPath ecosystem is the recognition that Swift encourages bad practices through its
choice of defaults in the type system.

Specifically these defaults are viewed as impediments to writing high performance code "out-of-the-box":

1. Value types being Copyable by default
2. Function parameters being `copying` (rather than borrowing, consuming or inout) by default
3. Functions being synchronous by default
4. Functions using the `throws` keyword rather than returning a Result type

Most of these defaults end up forcing circumlocutions in Embedded Swift and Swift WASM code because the use of other
features that depend on these defaults is forbidden. Accordingly, our purpose in InductiveKeyPath is to begin to change this and we
start by adopting these standards:

1. **CRITICAL** By default ALL types whose memory layout is larger than a pointer are to be ~Copyable until copyability
   is demonstrably required.
2. **CRITICAL** All function parameters MUST be marked borrowing, consuming or inout to signal intent to the caller
3. **CRITICAL** Functions should be marked async until synchronous is demonstrably required
4. **CRITICAL** All `throws` functions must either be typed-throws or MUST return a Result type

## 7.1 Ownership Annotations

Use explicit ownership annotations everywhere:

✅ **PREFERRED:**

```swift
func process(borrowing value: LargeStruct) -> Result
func transform(consuming value: LargeStruct) -> TransformedValue
```

### 7.2 Noncopyable Types

Use noncopyable types by default and only switch to copyable types with permission:

✅ **ALLOWED:**

```swift
struct FileHandle: ~Copyable {
    // Resource management
}
```

### 7.3 Semantics Companion — `swift-ownership-expert`

The rules above are **enforced** here. For the *why* and the authoritative
citations — `~Escapable`, `@lifetime` / lifetime dependencies, the `Span` family,
and how `~Copyable` / `~Escapable` map to affine / linear / region types — consult
the `swift-ownership-expert` skill. Invoke it when generating or reviewing
`~Escapable` or `@lifetime`-annotated code; it carries the SE-proposal index, the
`@lifetime` syntax cheat-sheet, and a diagnostic→resolution table. It explains and
cites; it does not override these rules.

---
