---
name: gh-pr-create
description: This skill should be used when asked to create a pull request, open a PR, submit changes for review, or open a PR with --tag major, --tag minor, or --tag patch.
---

# gh-pr-create

Works on Claude Code and Grok Build. Own scripts are brew bash 5. Locate this skill's
directory without assuming a Claude-only env var:

```bash
ROOT="$(git rev-parse --show-toplevel)"
SKILL_DIR="${CLAUDE_SKILL_DIR:-$ROOT/.claude/skills/gh-pr-create}"
```

Claude substitutes `${CLAUDE_SKILL_DIR}` when present. Grok (and any host that does not)
uses the `$ROOT/.claude/skills/gh-pr-create` fallback.

## Arguments

```bash
/opt/homebrew/bin/bash "$SKILL_DIR/scripts/parse-args.sh" [--tag major|minor|patch]
```

`--tag` is for **ad-hoc** (non-plan-final) PRs. It declares the post-merge release bump
and emits `TAG_KIND` plus `PROSPECTIVE_VERSION` (via sibling `gh-pr-merge` →
`next-version.sh`). Omit `--tag` for an untagged PR.

If `--tag` is set and this branch is a plan-final land (a `plan-land-prep.sh` squash),
**HALT**: plan-final PRs use the plan `Release:` header, not `--tag`.

Requires `gh-pr-merge` installed beside this skill (same parent `skills/` directory).

## Step 1 — Verify prerequisites and bot identity

```bash
gh auth status
```

If this fails, stop and report: "GitHub CLI is not authenticated. Run `gh auth login` and try again."

**PRs must be owned by the non-admin bot** (`rvsrvs-reduced`). Assert the active identity:

```bash
/opt/homebrew/bin/bash "$ROOT/.claude/scripts/assert-bot-identity.sh"
```

Non-zero → **HALT**. Do not create a PR under the maintainer or any admin identity. If the
wrong account is active, switch with `gh auth switch --user rvsrvs-reduced` and retry. For
a sticky switch use `ensure-bot-gh.sh`.

---

## Step 2 — Pre-flight derivation (branch pushed · base · rebased · existing OPEN PR)

Run the derivation once for the current branch. It confirms the branch is pushed, detects the
base branch, computes rebase-freshness, checks for an **open** PR on this head, and collects the
commit material to draft from:

```bash
/opt/homebrew/bin/bash "$SKILL_DIR/scripts/pr-preflight.sh"
```

Read the `KEY=value` verdict block and act on its gates before continuing:

- `REMOTE_EXISTS=false`, or `UNPUSHED` greater than 0 → stop: "Branch has unpushed commits. Run
  `/git-push` first, then retry." Pushing is the `git-push` skill's responsibility — never push here.
- `EXISTING_PR=true` → an **OPEN** PR already exists for this head; report `EXISTING_PR_URL` and
  `EXISTING_PR_STATE`, then stop. Do not create a duplicate. (MERGED/CLOSED PRs on long-lived
  `wt/*` branches do **not** set `EXISTING_PR`.)
- `BEHIND_BASE` greater than 0 → run the post-merge sync script, which fetches,
  verifies the PR is truly `MERGED`, squashes only the PR's commits (preserving
  any newer commits on top), rebases onto `origin/master`, and pushes:

  ```bash
  /opt/homebrew/bin/bash "$SKILL_DIR/scripts/post-merge-sync.sh"
  ```

  Non-zero exit with "PR head not in branch history" → `post-merge-sync.sh` cannot identify
  which commits to squash (the local history diverged from the PR's squash, e.g. a prior
  session rebased). Run `resync-worktree-after-squash.sh` directly instead, then re-run
  `pr-preflight.sh`. Any other non-zero exit → stop and report the error. On success the
  script emits a `KEY=value` block (`PR_NUMBER`, `N_PR`, `N_NEW`, `NEW_HEAD`, `SYNC=ok`);
  report it, then re-run `pr-preflight.sh` and continue from the top of this gate list
  with the fresh verdict.

- `CONTENT_EMPTY=true` (and `COMMIT_COUNT` greater than 0) → the commits ahead of base have
  no net content diff (their patches are already on master via a prior squash). Do not open
  a PR — it would be a no-op. Run `resync-worktree-after-squash.sh` to realign the branch,
  then re-run `pr-preflight.sh`.

- All clear (`UNPUSHED=0`, `EXISTING_PR=false`, `BEHIND_BASE=0`, `CONTENT_EMPTY=false`) → carry `BASE` forward to Step 4.

**`.claude/`-only PRs (no Swift changes):** When the staged set contains only `.claude/`
files, invoke `/markdown-review` on every changed `.md` file before drafting the PR body
(catches dangling cross-references and prose issues the git-commit markdown gate may have
missed). After creating the PR (Step 4), invoke `/gh-pr-review` before stopping — it runs
CI status and `/verify`. For plan-final PRs this is handled by `plan-implement`; for ad-hoc
tooling PRs it must be run explicitly.

---

## Step 3 — Draft the PR title and body

### Plan-final PR — canonical explicit form (no free-text parse)

If this PR lands a plan (the branch carries `plan-land-prep.sh`'s squash commit), the title is
**not** drafted or parsed — it is the canonical explicit plan-final form emitted by
`plan-land-prep.sh`. Reuse the `plan-land-prep.sh` `KEY=value` block (`PLAN_LABEL`, `FINAL_PHASE`,
`PROSPECTIVE_VERSION`) directly:

**Title** — exactly:

```text
Plan <PLAN_LABEL> · Phase <FINAL_PHASE> — land <PROSPECTIVE_VERSION>
```

This matches the squash subject `plan-land-prep.sh` writes, so no downstream step ever parses a
free-text title to detect the plan or release (kills the `9bdba6a` AI-title-parse class).

**Body** — state the prospective version and that merge is the maintainer's action:

```markdown
## Summary
- Lands plan `<PLAN_LABEL>` (final phase <FINAL_PHASE>).
- <bullet — the primary change this plan delivered>

## Release
- Prospective version: **<PROSPECTIVE_VERSION>** (computed from `max origin tag + declared bump`,
  baked into this squash: `Landed:` header, `plans/INDEX.md` row, implementation history).
- **Merge is the maintainer's action.** The agent does not merge and does not push to
  `master`. After the maintainer squash-merges, the bot pushes only the annotated tag
  ref (`plan-tag-on-merge.sh`).

## Test plan
- [ ] <how to verify the primary change>
- [ ] <edge case or regression check>
```

### Non-plan-final PR — drafted form

From the `===COMMITS===`, `===MESSAGES===`, and `===RECENT BASE===` sections the script printed
(the last shows the repository's recent title style), draft:

**Title** — one imperative sentence, under 70 characters, describing the primary change, in the
style of the recent base commits.

**Body** — use this structure. When `TAG_KIND` is not `none`, include the Release section
verbatim (kind + prospective version from `parse-args.sh`). Do not invent a version.

```markdown
## Summary
- <bullet 1 — what changed and why>
- <bullet 2>
- <bullet 3 — omit if fewer than 3 meaningful changes>

## Release
- Kind: **<TAG_KIND>**
- Prospective version: **<PROSPECTIVE_VERSION>**
- After merge, tag with `plan-tag-on-merge.sh --no-plan --release <TAG_KIND> --prospective <PROSPECTIVE_VERSION>`.
- **Merge is the maintainer's action.**

## Test plan
- [ ] <how to verify the primary change>
- [ ] <edge case or regression check>
```

Omit the Release section when `TAG_KIND=none`. Keep the summary to 1–3 bullets. Keep the
test plan actionable and specific — not "run tests" but "run `RunAllTests` and confirm X
passes."

---

## Step 4 — Create the PR

The active `gh` account must be `rvsrvs-reduced` (verified in Step 1). Create directly:

```bash
gh pr create \
  --base BASE \
  --title "TITLE" \
  --body "$(cat <<'EOF'
BODY
EOF
)"
```

---

## Step 5 — Confirm

```bash
gh pr view --json url,number,title,author --jq '"PR #\(.number): \(.title) (author=\(.author.login))\n\(.url)"'
```

Report the PR number, title, author (must be the bot), and URL. When `TAG_KIND` is not
`none`, also report `TAG_KIND` and `PROSPECTIVE_VERSION`. Stop.

---

## Portability

For projects where `gh` is unavailable, report the missing prerequisite and provide the equivalent `git request-pull` command as a fallback. Do not attempt to open a browser or construct a URL manually.

`$SKILL_DIR/scripts/parse-args.sh` — `--tag` / `--current` parser (needs sibling
`gh-pr-merge` → `scripts/next-version.sh` when `--tag` is set). Also
`$SKILL_DIR/scripts/pr-preflight.sh` and `$SKILL_DIR/scripts/post-merge-sync.sh`.
