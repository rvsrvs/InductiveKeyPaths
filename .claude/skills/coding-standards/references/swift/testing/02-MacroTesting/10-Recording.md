# Recording Standards

> **Conditional:** These recording standards apply to macro test suites only.
> Load when `Package.swift` contains macro targets or `README.md` declares macro development.

## Table of Contents

- [10.1 Recording Configuration Requirements](#101-recording-configuration-requirements)
- [10.2 Test Suite Recording Standards](#102-test-suite-recording-standards)
- [10.3 Recording Integration Standards](#103-recording-integration-standards)
- [10.4 Recording Best Practices](#104-recording-best-practices)
- [10.5 Rerecording Procedure (MANDATORY)](#105-rerecording-procedure-mandatory)

---

## 10.1 Recording Configuration Requirements

**CRITICAL:** All macro test suites MUST use recording configuration for snapshot testing integration.

### 10.1.1 @Suite Configuration

**REQUIRED:** All macro test suites MUST include recording configuration in @Suite declarations:

```swift
@Suite("StructuralProductMacroTests", .macros(recording: RecordingConfiguration.current()))
struct StructuralProductMacroTests {
    // Test cases
}
```

**Configuration Requirements:**

- Use `.macros()` trait with recording configuration
- Use `RecordingConfiguration.current()` for dynamic configuration
- Configure appropriate macro mappings for each test suite
- Ensure environment variable integration works correctly

## 10.1.2 Environment Variable Integration

**REQUIRED:** All recording configuration MUST support environment variable control:

```swift
// Environment variable: SNAPSHOT_TESTING_RECORD
// Values: "disabled", "missing", "all"
// Default: "disabled" (safe default)

let config = RecordingConfiguration.current()
```

**Environment Variable Standards:**

- Support case-insensitive parsing
- Provide clear error messages for invalid values
- Fall back to safe defaults when environment variable is missing
- Log configuration decisions for debugging

## 10.1.3 Recording Modes

**REQUIRED:** Support all three recording modes:

1. **`.disabled` (default):** No recording, tests fail if snapshots missing
2. **`.missing`:** Record only missing snapshots
3. **`.all`:** Record all snapshots (overwrites existing)

**Usage Guidelines:**

- Use `.disabled` for CI/CD and regression testing
- Use `.missing` for initial test migration
- Use `.all` only during development when macro output changes

## 10.1.4 Managing Snapshot Directories in SwiftPM

**MANDATORY:** When a test target stores snapshots under a `__Snapshots__` directory, that directory **MUST** be
excluded in `Package.swift`:

- Add `exclude: ["__Snapshots__"]` to that snapshot-backed target's `.testTarget` entry.
- Do **NOT** declare snapshot directories as processed resources (`.process`/`.copy`) because the files contain
  duplicate names across subdirectories (e.g., `buildZip…1.txt`), which causes SwiftPM to emit
  "multiple resources named …" build errors.
- After updating the manifest, run `BuildProject` to verify SwiftPM no longer issues
  "unhandled resource" warnings for that target (`-warnings-as-errors` is already on for all
  targets in `Package.swift`, so any such warning fails the build).
- Apply this rule consistently for every snapshot-backed test target and any new suites that introduce snapshots.

**Rationale:** Excluding the `__Snapshots__` directory prevents SwiftPM from trying to bundle the snapshot files
(which are already managed directly by SnapshotTesting) while keeping the build output free of warnings or manifest
errors.

## 10.2 Test Suite Recording Standards

### 10.2.1 Macro Test File Requirements

**REQUIRED:** All macro test files MUST have recording configuration:

```swift
// Required imports
import MacroTesting
import Testing

// Required @Suite configuration
@Suite("MyMacroTests", .macros(recording: RecordingConfiguration.current()))
struct MyMacroTests {
    // Test cases using assertMacro with recording
}
```

**File Requirements:**

- Import MacroTesting and Testing frameworks
- Use @Suite with .macros() trait
- Configure recording with RecordingConfiguration.current()
- All assertMacro calls work with recording enabled

#### 10.2.2 Unit Test Recording Requirements

**REQUIRED:** Unit tests using SnapshotTesting MUST integrate with RecordingConfiguration:

```swift
import SnapshotTesting
import TestUtils

@Suite("WidthAwareFormattingTests")
struct WidthAwareFormattingTests {
    @Test("Width-aware parameters with 8 elements")
    func testWidthAwareParameters_8Elements() {
        // ... test implementation
        assertSnapshot(matching: result.debugDescription, as: .lines)
    }
}
```

**Recording Configuration Integration:**

- Import SnapshotTesting and the project's TestUtils (or equivalent) for `RecordingConfiguration`
- Use `RecordingConfiguration.current()` for recording mode detection
- Document the rerecording workflow in the test file header when non-obvious

## 10.2.3 Snapshot File Management

**REQUIRED:** Snapshot files MUST be properly managed:

- Snapshot files generated in correct location relative to test files
- Snapshot files included in version control for regression testing
- Snapshot changes reviewed like code changes in pull requests

## 10.2.4 Recording Validation

**REQUIRED:** All recording functionality MUST be validated:

- Test all recording modes (disabled, missing, all)
- Test environment variable integration
- Test macro mapping configuration
- Test snapshot file generation and loading

## 10.3 Recording Integration Standards

### 10.3.1 CI/CD Integration

**REQUIRED:** Recording MUST be properly integrated with CI/CD:

- Always use `disabled` mode in CI/CD pipelines
- Set `SNAPSHOT_TESTING_RECORD=disabled` in CI configuration
- Verify recording mode is disabled in automated testing

### 10.3.2 Quality Assurance Integration

**REQUIRED:** Recording MUST be part of quality assurance processes:

- Recording configuration is reviewed like other code
- Snapshot changes are reviewed for correctness
- Recording mode is verified in pull requests

## 10.4 Recording Best Practices

1. **Start with missing mode** when migrating existing tests
2. **Use all mode sparingly** — only when output changes significantly
3. **Always test with disabled mode** before committing
4. **Keep snapshots in version control** for regression testing
5. **Review snapshot changes** before committing

**Common Issues:**

- Tests fail with "snapshot not found" → Use `missing` mode
- Snapshots not updating when macro changes → Use `all` mode
- CI tests failing due to recording mode → Ensure CI uses `disabled` mode
- Recording configuration not working → Verify @Suite has `.macros()` trait

---

## 10.5 Rerecording Procedure (MANDATORY)

**ALL snapshot re-recording runs through the Xcode MCP test tools (`RunAllTests` / `RunSomeTests`).
Do NOT run `xcodebuild` or `swift test` directly** — raw command-line builds/tests are blocked by the
`block-raw-build.sh` PreToolUse hook.

Recording is driven by the `MacroTesting` record mode, wired once on the suite:

```swift
@Suite(.macros(["GADT": GADTMacro.self], record: RecordingUtilities.recordMode))
```

`RecordingUtilities.recordMode` reads the `MACRO_TESTING_RECORD` environment variable
(`Tests/MacroTestUtils/RecordingUtilities.swift`):

| `MACRO_TESTING_RECORD` | Behaviour |
|---|---|
| unset / `missing` (default) | Record only snapshots that don't exist yet, then fail that run |
| `all` | Overwrite every snapshot |
| `never` | Never record; fail if a snapshot is missing (CI mode) |

Procedure:

1. **Add or edit the test.** For a new assertion, write `assertMacro { "<source>" }` with **no**
   `expansion:` / `diagnostics:` trailing closure. To re-record an existing one, delete the stale
   closure body first (see §10.6).
2. **Run the affected tests via `RunSomeTests`** (or `RunAllTests`). Under the default `missing` mode
   the runner writes the recorded block **inline into the test source file** and reports that test as
   failed ("Automatically recorded a new snapshot").
3. **Re-run the same tests** to assert against the newly-recorded snapshot — it now passes.
4. For a full re-record, set `MACRO_TESTING_RECORD=all` in the scheme's test-action environment, run
   `RunAllTests`, then unset it. (There is no `rerecord-test.sh`; recording is entirely test-runner
   driven.)

Requirements:

- Never set `SNAPSHOT_TESTING_RECORD` by hand; the suite manages the mode via `MACRO_TESTING_RECORD`.
- Verify updated snapshots and include them in commits; review diffs like code changes.
- Reference the exact tests re-recorded in the plan or commit message when recording is performed.

---

## 10.6 Inline Snapshot Content Rules

**NEVER** write the body of an `assertMacro` trailing closure (`expansion:`,
`diagnostics:`) by hand. The content is code-generated by the test runner.

**ALWAYS** delete the existing closure body before editing an `assertMacro` call,
so that running the tests in record mode regenerates it cleanly:

```swift
// ✅ BEFORE editing — delete the expansion body first, then run tests to regenerate:
assertMacro {
    """
    @MyMacro struct Foo {}
    """
}

// ❌ WRONG — do not edit expansion content directly:
assertMacro {
    """
    @MyMacro struct Foo {}
    """
} expansion: {
    """
    struct Foo {
        // ... hand-edited content that may be wrong ...
    }
    """
}
```

After deleting the body, run tests in `.missing` or `.all` record mode (see §10.5) to regenerate.
