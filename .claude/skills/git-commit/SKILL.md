---
name: git-commit
description: This skill should be used when asked to prepare a commit, make a commit, or run pre-flight checks before committing. Also applies when phase-implement or other skills delegate their commit step.
---

# Git Commit

Invoke as `/git-commit`. The caller supplies the files to stage and the commit message.

---

## Arguments

The caller must supply:

1. **Files** — explicit list of paths to stage
2. **Commit title** — single subject line
3. **Commit body** (optional) — 2–4 sentence summary

For phase commits, use the format from CLAUDE.md:

```
Plan M · Phase N — <Phase Title>

<2–4 sentence summary>
```

For ad-hoc commits, use a clear imperative title with no prefix:

```
<Imperative summary of what changed>

<Optional body>
```

---

## Pre-flight sequence

Run these steps in order. Abort and report on any failure — do not stage or commit.

### 1. Build

Run `BuildProject`. Require zero errors and zero warnings.

Zero warnings is mandatory: the project compiles with `-warnings-as-errors`.

### 2. Tests

Run `RunAllTests`. Require zero failures.

### 3. Examples

Find the package root (the directory containing `Package.swift`):

```bash
git rev-parse --show-toplevel
```

Run both example executables from that directory and require exit status 0 from each:

```bash
cd <package-root> && swift run InductiveKeyPathExamples
cd <package-root> && swift run KeyPathAlgebraExamples
```

A non-zero exit or crash is a hard failure — the examples exist to guarantee the public API compiles and runs end-to-end. Output content is not checked.

### 4. Format

Run `swiftformat .` from the package root. It rewrites files in place. Add any reformatted files to the staged set for this commit.

### 5. Lint

Run `swiftlint` from the package root. Require zero violations.

---

## Staging and commit

Stage only the files explicitly supplied by the caller plus any files reformatted by swiftformat in Step 4. Never use `git add -A` or `git add .`.

```bash
git add <file1> <file2> ...
git commit -m "$(cat <<'EOF'
<title>

<body>
EOF
)"
git log --oneline -1
```

Confirm the correct commit appears in the log before reporting completion.

---

## Portability

For projects without `swiftformat` or `swiftlint`, skip those steps and note the omission.
For projects without Swift Package Manager example executables, skip Step 3 and note the omission.
