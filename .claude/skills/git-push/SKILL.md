---
name: git-push
description: This skill should be used when asked to push commits to the remote, or when a phase-implement or git-commit flow delegates its push step.
---

# Git Push

Invoke as `/git-push`. No arguments required — operates on the current branch.

---

## Step 1 — Orientation

Capture the current state before touching anything:

```bash
git rev-parse --abbrev-ref HEAD          # current branch name
git rev-parse --show-toplevel            # package root
git log --oneline origin/HEAD..HEAD      # commits not yet on remote
```

If there are no commits ahead of origin, report "Nothing to push" and stop.

---

## Step 2 — Main-branch guard

If the current branch is `main` or `master`, **stop and ask the user to confirm** before
proceeding. Do not push to main/master without explicit confirmation in this invocation.
A previous approval does not carry forward.

---

## Step 3 — Fetch

```bash
git fetch origin
```

Capture the exit status. A non-zero exit (network error, auth failure) is a hard stop —
report the error and do not proceed.

---

## Step 4 — Divergence check

```bash
git rev-list --left-right --count HEAD...origin/$(git rev-parse --abbrev-ref HEAD)
```

This prints `<ahead>\t<behind>`. Interpret the result:

| ahead | behind | Action |
|---|---|---|
| N | 0 | Branch is up to date — skip to Step 7 |
| N | M | Rebase needed — continue to Step 5 |
| 0 | M | Nothing local to push after rebase — report and stop |

---

## Step 5 — Rebase

```bash
git rebase origin/$(git rev-parse --abbrev-ref HEAD)
```

**If rebase succeeds (exit 0):** the working tree is clean. Continue to Step 6.

**If rebase reports conflicts (exit non-zero):**

1. Run `git rebase --abort` to restore the pre-rebase state.
2. Report the conflicting files (from `git status`).
3. **Stop.** Do not attempt to resolve conflicts automatically. Wait for the user to
   resolve them manually, then ask them to invoke `/git-push` again.

Do not use `--force`, `--autostash`, or `--autosquash` unless the caller explicitly
requested them.

---

## Step 6 — Post-rebase pre-flight

**Non-Swift worktree branches:** If the branch contains no `.swift` files, skip the
build/test/format/lint sub-steps below entirely and proceed directly to Step 7. The
rebase in Step 5 still runs.

A rebase can break the build or tests even when it completes cleanly (e.g. two branches
independently modified the same function). Run the full pre-flight sequence from
`git-commit` before pushing:

1. **Build** — `BuildProject`. Zero errors and zero warnings required.
2. **Tests** — `RunAllTests`. Zero failures required.
3. **Examples** — run both example executables from the package root; require exit 0.
4. **Format** — `swiftformat .`. If any files are reformatted, commit them before pushing:

   ```bash
   git add <reformatted-files>
   git commit -m "swiftformat after rebase"
   ```

5. **Lint** — `swiftlint`. Zero violations required.

Abort and report on any failure. Do not push a broken state.

---

## Step 7 — Push

```bash
git push origin $(git rev-parse --abbrev-ref HEAD)
```

Do not use `--force` or `--force-with-lease` unless the caller explicitly requested it
and the target branch is not main/master.

---

## Step 7a — Push bug refs

```bash
git bug push
```

Push git-bug issue refs to the remote alongside the code. A failure here is non-blocking — report it but do not abort the push that already succeeded.

---

## Step 8 — Confirm

```bash
git log --oneline origin/$(git rev-parse --abbrev-ref HEAD) -5
```

Verify the pushed commits appear in the remote log. Report the pushed SHA(s).

**Worktree branches (`wt/*`):** After confirming the push, remind the user to open a PR to `master` via `/gh-pr-create` when the work is ready to land.

---

## Portability

For projects without `swiftformat` or `swiftlint`, skip those sub-steps in Step 6 and
note the omission. For projects without Swift Package Manager example executables, skip
the examples sub-step and note the omission.
