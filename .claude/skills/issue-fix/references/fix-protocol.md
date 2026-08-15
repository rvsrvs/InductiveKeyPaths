# Fix Protocol

When the decision is `fix`, the workflow executes these phases internally:

1. Locate the defect (search and read the responsible source and tests).
2. Apply the minimal change addressing the root cause — no unrelated cleanup.
3. Write a new `@Test` (Swift Testing, `import Testing`) or update an existing
   test that reproduces the bug and verifies the fix. If a unit test genuinely
   cannot be written, the summary must explain why.
4. Build. Zero warnings — the project treats warnings as errors.
   Claude host: Xcode MCP `BuildProject`. Grok host: `swift build`.
5. Run tests. All required tests must pass.
   Claude host: `RunAllTests` (or a targeted suite). Grok host: `swift test`
   (or `swift test --filter …`).
6. Commit via the `git-commit` skill (invoked with the Skill tool inside the
   workflow subagent to preserve all pre-flight gates).

A fix is `success: true` only when the build and all tests pass and a commit
is recorded.
