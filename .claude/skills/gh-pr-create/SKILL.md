---
name: gh-pr-create
description: This skill should be used when asked to create a pull request, open a PR, or submit changes for review.
---

# gh-pr-create

## Step 1 — Verify prerequisites

```bash
gh auth status
```

If this fails, stop and report: "GitHub CLI is not authenticated. Run `gh auth login` and try again."

---

## Step 2 — Pre-flight derivation (branch pushed · base · rebased · existing PR)

Run the derivation once for the current branch. It confirms the branch is pushed, detects the
base branch, computes rebase-freshness, checks for an existing PR, and collects the commit
material to draft from — the former Steps 2–5 git+gh queries in a single invocation:

```bash
bash "$(git rev-parse --show-toplevel)/.claude/skills/gh-pr-create/scripts/pr-preflight.sh"
```

Read the `KEY=value` verdict block and act on its gates **in this order** before continuing:

- `REMOTE_EXISTS=false`, or `UNPUSHED` greater than 0 → stop: "Branch has unpushed commits. Run
  `/git-push` first, then retry." Pushing is the `git-push` skill's responsibility — never push here.
- `EXISTING_PR=true` → only when an **OPEN** PR exists for this branch. Report
  `EXISTING_PR_URL` / `EXISTING_PR_STATE` and stop (do not duplicate). **MERGED/CLOSED** PRs on
  a reused `wt/*` branch are ignored by preflight (they do not set `EXISTING_PR=true`).
- `BEHIND_BASE` greater than 0 → the branch is behind the base; stop and run
  `git rebase <BASE_REF>` first.
- **`LAND_PREP_REQUIRED=true`** → this branch is a **plan-final candidate** (a changed
  `plans/<slug>.md` has its final phase checklist complete, but `Landed:` is still a
  placeholder) and HEAD is **not** yet a `plan-land-prep` squash. **HALT.** Do not draft or
  open a PR. Tell the user to run:

  ```bash
  bash "$(git rev-parse --show-toplevel)/.claude/scripts/plan-land-prep.sh" \
      --plan <LAND_PREP_PLAN> --final-phase <LAND_PREP_FINAL_PHASE>
  ```

  (preflight also emits `LAND_PREP_HINT=`). Then `/git-push` and re-run `/gh-pr-create`.
  Never free-hand a land title/version; never skip land-prep for a plan-final PR.

- `PLAN_FINAL=true` → land-prep already ran (HEAD subject is
  `Plan <label> · Phase <N> — land <X.Y.Z>`). Use `PLAN_LABEL`, `FINAL_PHASE`,
  `PROSPECTIVE_VERSION` for the **canonical** title/body (Step 3 plan-final form). Do not
  free-draft the title.

- All clear for a **non-plan-final** PR: `UNPUSHED=0`, `EXISTING_PR=false`, `BEHIND_BASE=0`,
  `LAND_PREP_REQUIRED=false`, `PLAN_FINAL=false` → draft as non-plan-final (Step 3).
- All clear for a **plan-final** PR: same, plus `PLAN_FINAL=true` → Step 3 plan-final form.

---

## Step 3 — Draft the PR title and body

### Plan-final PR — canonical explicit form (no free-text parse)

If preflight emitted `PLAN_FINAL=true` (HEAD is `plan-land-prep.sh`'s squash commit), the title
is **not** free-drafted — reuse preflight's `PLAN_LABEL`, `FINAL_PHASE`, and
`PROSPECTIVE_VERSION` (same values land-prep printed when it ran):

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
- **Merge is the maintainer's action.** Claude does not merge and does not push to `master`.
  After the maintainer squash-merges, the bot pushes only the annotated tag ref
  (`plan-tag-on-merge.sh`).

## Test plan
- [ ] <how to verify the primary change>
- [ ] <edge case or regression check>

🤖 Generated with [Claude Code](https://claude.com/claude-code)
```

### Non-plan-final PR — drafted form

From the `===COMMITS===`, `===MESSAGES===`, and `===RECENT BASE===` sections the script printed
(the last shows the repository's recent title style), draft:

**Title** — one imperative sentence, under 70 characters, describing the primary change, in the
style of the recent base commits.

**Body** — use this structure:

```markdown
## Summary
- <bullet 1 — what changed and why>
- <bullet 2>
- <bullet 3 — omit if fewer than 3 meaningful changes>

## Test plan
- [ ] <how to verify the primary change>
- [ ] <edge case or regression check>

🤖 Generated with [Claude Code](https://claude.com/claude-code)
```

Keep the summary to 1–3 bullets. Keep the test plan actionable and specific — not "run tests" but "run `RunAllTests` and confirm X passes."

---

## Step 4 — Create the PR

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
gh pr view --json url,number,title --jq '"PR #\(.number): \(.title)\n\(.url)"'
```

Report the PR number, title, and URL. Stop.

---

## Portability

For projects where `gh` is unavailable, report the missing prerequisite and provide the equivalent `git request-pull` command as a fallback. Do not attempt to open a browser or construct a URL manually.
