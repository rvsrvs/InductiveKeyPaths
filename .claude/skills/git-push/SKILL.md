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

If the current branch is `main` or `master`, **stop** and confirm via **User-question UX**
(`coding-standards` → `references/context/03-UserQuestionUX.md`): options
**Abort — do not push (Recommended)** / **Push to main/master (I understand)** / **Other**.
Do not push to main/master without explicit confirmation in this invocation. A previous
approval does not carry forward.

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
independently modified the same function). Run the full pre-flight sequence before pushing.

The MCP-backed build and test steps stay here as prose (bash cannot invoke them):

1. **Build** — `BuildProject`. Zero errors and zero warnings required.
2. **Tests** — `RunAllTests`. Zero failures required.

The CLI-runnable subset — examples, `swiftformat`, `swiftlint` — is the same gate
`git-commit` runs; both invoke the shared script:

```bash
bash "$(git rev-parse --show-toplevel)/.claude/scripts/cli-preflight.sh"
```

A non-zero exit is a hard stop (an example crashed or swiftlint reported a violation). The
script rewrites files with `swiftformat` in place but leaves git untouched — if it
reformatted any files, commit them before pushing:

```bash
git add <reformatted-files>
git commit -m "swiftformat after rebase"
```

Abort and report on any failure. Do not push a broken state.

---

## Step 7 — Push

### Normal push (default)

```bash
git push origin $(git rev-parse --abbrev-ref HEAD)
```

### Force-with-lease — `wt/*` only, after intentional history rewrite

Do **not** use `--force` or `--force-with-lease` by default.

**Allowed only when all of the following hold:**

1. Current branch matches `wt/*` (worktree branch — **never** `master` / `main`).
2. History was **intentionally** rewritten (e.g. rebased onto `origin/master`, or
   `recover-worktree-branch.sh` reset+cherry-pick after a messy rebase).
3. The caller **explicitly** asked to push / continue the land path after that rewrite
   (this invocation — a prior approval does not carry forward).
4. Divergence shows **behind > 0** against `origin/<branch>` *or* the tip is a pure
   replay of commits that already exist as different SHAs on the remote.

Then:

```bash
git push --force-with-lease origin "$(git rev-parse --abbrev-ref HEAD)"
```

Prefer `recover-worktree-branch.sh --push-force-with-lease` when the recovery script
performed the reset+cherry-pick — one mechanical path instead of free-hand force.

**Hard stop:** any force push targeting `master` / `main` — never.

---

## Step 8 — Push bug refs

```bash
git bug push
```

Push git-bug issue refs to the remote alongside the code. A failure here is non-blocking — report it but do not abort the push that already succeeded.

---

## Step 9 — Confirm

```bash
git log --oneline origin/$(git rev-parse --abbrev-ref HEAD) -5
```

Verify the pushed commits appear in the remote log. Report the pushed SHA(s).

**Worktree branches (`wt/*`):** After confirming the push, remind the user to open a PR to
`master` via `/gh-pr-create` when the work is ready to land.

**Messy rebase recovery (not a normal push):** If the branch tip is wrong after a botched
rebase (mislabeled commits, lost work still in reflog), do **not** invent a free-hand
`reset --hard` sequence in chat. Use:

```bash
bash "$(git rev-parse --show-toplevel)/.claude/scripts/recover-worktree-branch.sh" \
    --cherry-pick <sha> \
    [--reflog-grep 'gate plan-final'] \
    [--dry-run] \
    [--push-force-with-lease]
```

That script resets onto `origin/master`, cherry-picks the given commits, and optionally
force-with-lease pushes — only on `wt/*`, only with a clean tree.

---

## Portability

For projects without `swiftformat` or `swiftlint`, the shared CLI pre-flight in Step 6 skips
those sub-steps automatically and notes the omission. For projects without Swift Package
Manager example executables, it skips the examples sub-step.
