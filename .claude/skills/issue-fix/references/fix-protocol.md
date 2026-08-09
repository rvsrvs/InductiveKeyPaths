# Fix Protocol

When the decision is `fix`, the workflow executes these phases internally:

1. Locates the defect location using `XcodeGrep` / `XcodeRead`.
2. Applies the minimal change addressing the root cause — no unrelated cleanup.
3. Writes a new `@Test` (Swift Testing, `import Testing`) or updates an existing test
   that reproduces the bug and verifies the fix. If a unit test genuinely cannot be
   written, the summary must explain why.
4. Builds via `BuildProject`. Zero warnings — the project treats warnings as errors.
5. Runs `RunAllTests`. All tests must pass.
6. Commits via the `git-commit` skill (invoked with the Skill tool inside the workflow
   subagent to preserve all pre-flight gates).

A fix is `success: true` only when the build and all tests pass and a commit is recorded.
