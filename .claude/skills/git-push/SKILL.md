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

If no commits are ahead of origin, report "Nothing to push" and stop.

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

## Step 4 — Worktree master sync (`wt/*` branches only)

Skip this step entirely if the current branch does not match `wt/*`.

`wt/*` branches are private to their worktree; `origin/master` advances independently as
other branches land. Absorbing those advances before pushing prevents `BEHIND_BASE` failures
in `gh-pr-create` and keeps the worktree current with the project. This sync is the
standard hygiene step for every push from a worktree.

**Pre-check — clean working tree required.** Before rebasing, confirm the tree is clean:

```bash
git status --porcelain
```

If there is any output (staged, unstaged, or untracked changes), **stop**. Report the
affected files and ask the caller to commit or stash them first, then retry `/git-push`.

**Check how far behind master the branch is:**

```bash
git rev-list --count HEAD..origin/master
```

If the count is 0, the branch is already on top of master — skip to Step 5.

If the count is > 0, rebase:

```bash
git rebase origin/master
```

**If rebase succeeds (exit 0):** The branch now has all master commits. **Skip Steps 5–6
and continue to Step 7.** The push in Step 8 must use `--force-with-lease` because the
rebase rewrote local commit SHAs.

**If rebase reports conflicts (exit non-zero):**

1. Run `git rebase --abort` to restore the pre-rebase state.
2. Report the conflicting files (from `git status`).
3. **Stop.** Do not attempt to resolve conflicts automatically.

---

## Step 5 — Divergence check

```bash
git rev-list --left-right --count HEAD...origin/$(git rev-parse --abbrev-ref HEAD)
```

This prints `<ahead>\t<behind>`. Interpret the result:

| ahead | behind | Action |
|---|---|---|
| N | 0 | Branch is up to date with remote — skip to Step 8 |
| N | M | Check for post-squash state (see below), then continue to Step 6 |
| 0 | M | Nothing local to push after rebase — report and stop |

**Post-squash detection (`wt/*` branches, N ahead M behind):** When `plan-land-prep.sh`
squashes the branch, the remote still carries the pre-squash phase commits. A rebase in
Step 6 would conflict on those stale commits. Detect this state and push directly
(run in default push mode — do not pass `--detect-only`):

```bash
bash "$(git rev-parse --show-toplevel)/.claude/scripts/post-squash-push.sh"
```

If the script exits non-zero (e.g. force-with-lease rejected), **stop and report the error**.
If the script emits `PUSH_STATUS=ok`, skip Steps 6–9 and confirm the push (Step 10).
If it emits `SQUASH_PUSH=false`, proceed to Step 6 as normal.

---

## Step 6 — Rebase

```bash
git rebase origin/$(git rev-parse --abbrev-ref HEAD)
```

**If rebase succeeds (exit 0):** the working tree is clean. Continue to Step 7.

**If rebase reports conflicts (exit non-zero):**

1. Run `git rebase --abort` to restore the pre-rebase state.
2. Report the conflicting files (from `git status`).
3. **Stop.** Do not attempt to resolve conflicts automatically. Wait for the user to
   resolve them manually, then ask them to invoke `/git-push` again.

Do not use `--force`, `--autostash`, or `--autosquash` unless the caller explicitly
requested them.

---

## Step 7 — Post-rebase pre-flight

**Non-Swift worktree branches:** If the branch contains no `.swift` files, skip the
build/test/format/lint sub-steps below entirely and proceed directly to Step 8. The
rebase in Step 6 still runs.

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

## Step 8 — Push

If Step 4 performed a master rebase (count was > 0), use `--force-with-lease` to
overwrite the stale remote tip with the rewritten commits:

```bash
git push --force-with-lease origin $(git rev-parse --abbrev-ref HEAD)
```

Otherwise (Step 4 was skipped or count was 0, no SHA rewriting occurred):

```bash
git push origin $(git rev-parse --abbrev-ref HEAD)
```

Do not use `--force` on main/master under any circumstances.

---

## Step 9 — Push bug refs

```bash
git bug push
```

Push git-bug issue refs to the remote alongside the code. A failure here is non-blocking — report it but do not abort the push that already succeeded.

---

## Step 10 — Confirm

```bash
git log --oneline origin/$(git rev-parse --abbrev-ref HEAD) -5
```

Verify the pushed commits appear in the remote log. Report the pushed SHA(s).

**Worktree branches (`wt/*`):** After confirming the push, remind the user to open a PR to `master` via `/gh-pr-create` when the work is ready to land.

---

## Portability

For projects without `swiftformat` or `swiftlint`, the shared CLI pre-flight in Step 7 skips
those sub-steps automatically and notes the omission. For projects without Swift Package
Manager example executables, it skips the examples sub-step.

---

`assets/graph.mmd` · `assets/graph.md` · `assets/graph.png` — invocation graph; generated by `refresh-graph.sh`.
