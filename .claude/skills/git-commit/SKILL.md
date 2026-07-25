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

```text
Plan M · Phase N — <Phase Title>

<2–4 sentence summary>
```

For ad-hoc commits, use a clear imperative title with no prefix:

```text
<Imperative summary of what changed>

<Optional body>
```

---

## Pre-flight sequence

Run these steps in order. Abort and report on any failure — do not stage or commit.

**Non-Swift commits (markdown, YAML, `.claude/` files only):** If the staged set contains no `.swift` files, skip steps 1–5. Run step 6 if any `.claude/skills/*/scripts/*.sh` files are staged; run step 7 if any `.claude/skills/*/SKILL.md`, `CLAUDE.md`, or `AGENTS.md` files are staged; run steps 8–9 if any `.md` files are staged. This applies to wiki worktree commits and documentation-only changes.

### 0. Worktree branch gate

Before staging anything, run the branch-discipline pre-flight gate to confirm this commit
lands on the current worktree's assigned branch:

```bash
bash "$(git rev-parse --show-toplevel)/.claude/scripts/enforce-worktree-branch.sh" --preflight
```

If it exits non-zero, **HALT immediately** — do not stage or commit. Report to the user and
re-run until it prints `✅`. This is the backstop that prevents committing into the wrong
branch from a drifted or detached worktree. (In the primary clone the gate reports N/A and
passes; there the branch is not pinned.)

---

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

Run any example executables listed under `Example executables` in `.claude/PROJECT.md`. For each:

```bash
cd <package-root> && swift run <ExampleTarget>
```

A non-zero exit or crash is a hard failure — examples guarantee the public API compiles and runs end-to-end. Output content is not checked. If no example executables are listed in `PROJECT.md`, skip this step.

### 4. Format

Run `swiftformat .` from the package root. It rewrites files in place. Add any reformatted files to the staged set for this commit.

### 5. Lint

Run `swiftlint` from the package root. Require zero violations.

### 6. Script tests and review (when skill scripts are in the staged set)

Trigger this step when the staged set includes any file matching
`.claude/skills/*/scripts/*.sh`.

**Tests** — For each affected skill that has a `tests/run-tests.sh`:

```bash
bash "$(git rev-parse --show-toplevel)/.claude/skills/<skill>/tests/run-tests.sh"
```

Require zero test failures. A failing test suite blocks the commit — fix the script or
the test before proceeding. If no `tests/run-tests.sh` exists, note the gap but do
not block.

**Script review** — Invoke `/script-review` on all staged `.sh` files. Require
zero **Must fix** findings before proceeding. **Should fix** findings are surfaced but
do not block.

### 7. Skill review (when skills, CLAUDE.md, or AGENTS.md are in the staged set)

Trigger this step when the staged set includes any of:

- `.claude/skills/*/SKILL.md` — review that skill directly
- `.claude/skills/*/references/*` — review the owning skill (the `SKILL.md` one level up)
- `CLAUDE.md` or `AGENTS.md` — review every skill named in the changed file's Tools
  table or agent manifest to confirm the reference is still valid and the skill is
  SDO-compliant

Invoke the `skill-review` skill on each affected `SKILL.md`. Require zero **Must fix**
findings before proceeding.

**Should fix** findings must be surfaced to the user but do not block the commit — note
them in the completion report so they can be addressed in a follow-up.

### 8. Markdown lint (when markdown files are in the staged set)

Trigger this step when the staged set includes any `.md` file. This is the deterministic
gate — it runs on both the Swift and non-Swift paths. Rule config lives in
`.markdownlint.json`; runner ignores live in `.markdownlint-cli2.jsonc`.

```bash
md_files=$(git diff --cached --name-only --diff-filter=ACM | grep '\.md$' || true)
if [[ -n "$md_files" ]]; then
    # shellcheck disable=SC2086
    markdownlint-cli2 --fix $md_files    # auto-repairs style issues in place
    # shellcheck disable=SC2086
    git add $md_files                    # re-stage anything --fix rewrote
    # shellcheck disable=SC2086
    markdownlint-cli2 $md_files          # must exit 0 — remaining violations block
fi
```

`--fix` repairs whitespace, heading style, and list markers automatically; re-stage the
rewritten files. The final run must report zero violations — non-fixable violations block
the commit. For a deeper link/prose pass, invoke `/markdown-review`.

If `markdownlint-cli2` is not installed, report **Should fix** (`brew install
markdownlint-cli2`) and continue without blocking.

### 9. Vale prose lint — errors only (when markdown files are in the staged set)

Trigger this step when the staged set includes any `.md` file. It complements
step 8 (structure) with prose. Config lives in `.vale.ini`; styles under
`.vale/styles/InductiveKeyPath/`. Only **error**-level findings (Terminology,
AmbiguousRefs) block the commit; warnings and suggestions are advisory —
surface them but do not fail.

```bash
md_files=$(git diff --cached --name-only --diff-filter=ACM | grep '\.md$' || true)
if [[ -n "$md_files" ]] && command -v vale >/dev/null 2>&1; then
    # shellcheck disable=SC2086
    json=$(vale --output=JSON $md_files 2>/dev/null || true)   # capture — vale exits non-zero on errors
    errors=$(printf '%s' "$json" | jq '[.[][] | select(.Severity == "error")] | length' 2>/dev/null || echo 0)
    if [[ "${errors:-0}" -gt 0 ]]; then
        # shellcheck disable=SC2086
        vale $md_files                                          # print findings for the report
        echo "vale: $errors error-level finding(s) block the commit" >&2
        exit 1
    fi
fi
```

If `vale` (or `jq`) is not installed, report **Should fix** (`brew install vale
jq`) and continue without blocking. For the full tiered prose review, invoke
`/markdown-review`.

---

## Staging and commit

Before staging, run `git status` to see both staged and unstaged changes:

```bash
git status
```

If files are already staged that were not in the caller's supplied list, add them to the explicit staging set (they likely belong to the current phase from prior work). If any already-staged file does not belong to this phase, unstage it with `git restore --staged <file>` and surface a warning.

Stage only the files explicitly supplied by the caller plus any already-staged files and any files reformatted by swiftformat in Step 4. Never use `git add -A` or `git add .`.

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

After the commit, run:

```bash
git status --porcelain
```

If there is any output (unstaged modifications, untracked files), **report it as a
violation**. A phase commit must leave the working tree completely clean. Any leftover
file is out-of-scope work that must be committed under its correct phase or deleted.

---

## Portability

For projects without `swiftformat` or `swiftlint`, skip those steps and note the omission.
For projects without Swift Package Manager example executables, skip Step 3 and note the omission.
For projects without `markdownlint-cli2`, skip Step 8 and note the omission.
