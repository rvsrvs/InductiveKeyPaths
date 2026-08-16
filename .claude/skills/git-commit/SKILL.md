---
name: git-commit
description: This skill should be used when asked to prepare a commit, make a commit, or run pre-flight checks before committing. Also applies when phase-implement or other skills delegate their commit step.
metadata:
  tier: pack
  pack: vcs
  invocation: discovered
---

# Git Commit

Invoke as `/vcs:git-commit`. The caller supplies the files to stage and the commit message.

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

**Gate selection by staged file type:**

| Condition | Steps to run |
|---|---|
| Always | 1 (branch gate) |
| In a `.worktrees/*` tree | 2 (bot-identity) |
| `.swift` files staged | 3 (build), 4 (tests), 5 (CLI pre-flight) |
| `.claude/skills/*/scripts/*.sh` staged | 6 (script tests + review) |
| Always | 7 (language policy) |
| Always | 7b (bash file/function length; skip when no staged `.sh` / `.bash`) |
| `.claude/workflows/*.js` staged | 8 (workflow parse gate) |
| `.grok/workflows/*.rhai` staged | 8b (Rhai contract suite) |
| `.claude/skills/*/SKILL.md`, `CLAUDE.md`, or `AGENTS.md` staged | 9 (skill review) |
| Any `.md` staged | 10 (markdown gate) |
| `plans/*.md` or `plans/INDEX.md` staged | 11 (plan-projection staleness gate) |

### 1. Worktree branch gate

Before staging anything, run the branch-discipline pre-flight gate to confirm this commit
lands on the current worktree's assigned branch:

```bash
harness exec enforce-worktree-branch.sh --preflight
```

If it exits non-zero, **HALT immediately** — do not stage or commit. Report to the user and
re-run until it prints `✅`. This is the backstop that prevents committing into the wrong
branch from a drifted or detached worktree. (In the primary clone the gate reports N/A and
passes; there the branch is not pinned.)

---

### 2. Bot-identity check (worktree branches only)

In a `.worktrees/*` tree, confirm the repo-local `user.email` is the bot's noreply address
before committing. Using `-c user.email=<anything>` in the raw `git commit` command overrides
this and produces an "Unverified" signature on GitHub (the SSH signing key is registered under
the bot's noreply email, not the maintainer's personal email).

```bash
LOCAL_EMAIL=$(git -C "${CLAUDE_PROJECT_DIR}" config --local user.email 2>/dev/null || true)
# Must match the <uid>+rvsrvs-reduced@users.noreply.github.com pattern
if [[ "$LOCAL_EMAIL" != *"+rvsrvs-reduced@users.noreply.github.com" ]]; then
    echo "HALT: repo-local user.email ($LOCAL_EMAIL) is not the bot noreply form."
    echo "Run: harness exec assert-bot-identity.sh"
fi
```

**Never pass `-c user.email=<override>` to git commit** — it bypasses this check and the
repo-local config. The repo-local config is already set to the correct noreply form by the
session setup scripts; trust it.

---

### 3. Build

Run `BuildProject`. Require zero errors and zero warnings.

Zero warnings is mandatory: the project compiles with `-warnings-as-errors`.

### 4. Tests

Run `RunAllTests`. Require zero failures.

### 5. CLI pre-flight — examples, format, lint

The deterministic CLI-runnable subset shared with `vcs:git-push` — run the example
executables listed in `README.md` § Example Executables (each must exit 0), `swiftformat .` (rewrites
in place), then `swiftlint` (zero violations) — lives in one shared script:

```bash
harness exec cli-preflight.sh
```

A non-zero exit aborts the commit: an example crashed or swiftlint reported a violation.
The script leaves git untouched — after it runs, add any files `swiftformat` reformatted to
the staged set for this commit (`git add <reformatted-files>`). Missing `swiftformat` or
`swiftlint` degrades that step to a Should-fix advisory and does not block. The MCP-backed
build (Step 3) and tests (Step 4) are not part of this gate — they stay above as prose.

### 6. Script tests and review (when skill scripts are in the staged set)

Trigger this step when the staged set includes any file matching
`.claude/skills/*/scripts/*.sh`.

**Tests** — For each affected skill that has a `tests/run-tests.sh`:

```bash
bash "${CLAUDE_PROJECT_DIR}/.claude/skills/<skill>/tests/run-tests.sh"
```

Require zero test failures. A failing test suite blocks the commit — fix the script or
the test before proceeding. If no `tests/run-tests.sh` exists, note the gap but do
not block.

**Script review** — Invoke `/core:script-review` on all staged `.sh` files. Require
zero **Must fix** findings before proceeding. **Should fix** findings are surfaced but
do not block.

**After script-review returns with no Must-fix findings, proceed immediately to the Staging and commit section.** A PASS here is a gate clearance, not task completion — do not return or stop.

### 7. Scripting-language policy gate (always)

The scripting-language policy (`#!/usr/bin/env bash` + the bash-5 guard preamble on every shell script; JavaScript
harness-only; no Python/Perl) is enforced deterministically over the staged set. It runs on
both the Swift and non-Swift paths — a stray non-harness `.js` or `.py` can appear in any
commit:

```bash
harness exec check-scripting-language-policy.sh \
  $(git diff --cached --name-only --diff-filter=ACM)
```

A non-zero exit aborts the commit: a shell script is missing the `#!/usr/bin/env bash` shebang or
the bash-5 guard preamble that must precede its first executable line, a `.js` was authored outside
`.claude/workflows/`, or a `.py`/`.pl` was staged. A
genuinely required exception goes through the documented `governance/` path (see
`standards:coding-standards` → `references/governance/`), not around the gate. A companion `PreToolUse`
hook (`.claude/hooks/block-scripting-language-policy.sh`) blocks the same violations at
authoring time.

### 7b. Bash file/function length gate (always)

Hard 300-line file / 50-line function caps on staged `.sh` and `.bash` files (`check-bash-length.sh`).
Filter to the staged `.sh` / `.bash` subset first and skip when that subset is empty — a no-args
invocation falls back to a full-repo audit and would fail against the pre-existing
backlog. A non-zero exit aborts the commit; there is no grandfathering.

```bash
mapfile -t staged_sh < <(git diff --cached --name-only --diff-filter=ACM | grep -E '\.sh$|\.bash$' || true)
if [ "${#staged_sh[@]}" -gt 0 ]; then
  harness exec check-bash-length.sh "${staged_sh[@]}"
  harness exec check-bash-hazards.sh "${staged_sh[@]}"
fi
```

Wrap the snippet under brew bash 5 (`/opt/homebrew/bin/bash -c`) so `mapfile` is
available. Run it after the files are staged. `check-bash-hazards.sh` errors
(`cmd | while read`) block the commit; circular-`source` warnings print and do
not block.

### 8. Workflow parse gate (when workflow scripts are in the staged set)

Trigger this step when the staged set includes any file matching
`.claude/workflows/*.js`. Workflow orchestration scripts are a bespoke dialect no
off-the-shelf JS linter can parse (module-level `export const meta` + a function-body of
top-level `return`/`await` and harness-injected globals); `node --check` accepts them
as-authored and is the parse gate:

```bash
harness exec js-syntax-gate.sh
```

With no arguments it gates the staged `.claude/workflows/*.js` set. A non-zero exit aborts
the commit: a workflow failed `node --check`, or `node` is unavailable. This gate is
**blocking, not degrade-to-advisory** — `node` is a required dependency (see CLAUDE.md
first-time setup).

When the staged set includes any `.claude/workflows/*.workflow.yaml` spec, also run the spec
gate. It validates *meaning*, not just parseability — JSON Schema plus the closed expression
grammar plus resolution against the step DAG:

```bash
harness exec spec-gate.sh
```

With no arguments it gates the staged `.claude/workflows/*.workflow.yaml` set. A non-zero exit
aborts the commit. Also **blocking, not degrade-to-advisory** — the Swift toolchain that builds
`workflow-emit` is a required dependency.

Then invoke `/meta:workflow-review` on each staged `.claude/workflows/*.js` file. Require zero
**Must fix** findings before proceeding. **Should fix** findings are surfaced but do not block.

**After workflow-review returns with no Must-fix findings, proceed immediately to the Staging and commit section.** "Ready" from workflow-review means the pre-flight cleared — it does NOT mean the commit is done. Returning "Ready" as your final output without having run `git commit` is always wrong.

### 8b. Rhai workflow contract suite (when `.grok/workflows/*.rhai` is staged)

```bash
bash "${CLAUDE_PROJECT_DIR}/.grok/workflows/tests/run-tests.sh"
```

A non-zero exit aborts the commit. These are source-contract bats (parity, no-stub, per-workflow greps), not live agent runs.

### 9. Skill signals check (when skills, CLAUDE.md, or AGENTS.md are in the staged set)

Trigger this step when the staged set includes any of:

- `.claude/skills/*/SKILL.md` — check that skill directly
- `.claude/skills/*/references/*` — check the owning skill (the `SKILL.md` one level up)
- `CLAUDE.md` or `AGENTS.md` — check every skill named in the changed file's Tools
  table or agent manifest

For each affected `SKILL.md`, run `skill-signals.sh` and exit non-zero when **any** of
these signals indicate a violation:

```bash
SIGNALS=$(harness exec skill-signals.sh <name-or-path>)
```

Block the commit when:

| Signal | Blocking value |
|---|---|
| `FRONTMATTER_PRESENT` | `no` |
| `NAME_MATCHES_DIR` | `no` |
| `DESCRIPTION_PRESENT` | `no` |
| `DESC_THIRD_PERSON` | `no` |
| `DESC_NUANCE_HITS` | `> 0` |
| `DESC_CHARS` | `> 500` |
| `BODY_WORDS` | `> 3000` |
| `STEP_SEQUENCE_OK` | `no` |
| `UNREFERENCED_RESOURCES` | non-empty |
| `VALE_ERRORS` | `> 0` |

A non-zero exit or any blocking signal aborts the commit. This is a deterministic
structural gate — deep rule-family review (threshold violations, interface quality,
complexity) runs at PR time via the `/meta:skill-review` workflow.

**After skill signals check passes, proceed immediately to the Staging and commit section.**

### 10. Markdown gate — structure + prose (when markdown files are in the staged set)

Trigger this gate when the staged set includes any `.md` file. It runs on both the Swift
and non-Swift paths. The deterministic mechanism — markdownlint `--fix` + re-stage +
fail-closed structure check (config `.markdownlint.json`, runner ignores
`.markdownlint-cli2.jsonc`), then vale error-only prose check (config `.vale.ini`, styles
`.vale/styles/InductiveKeyPath/`) — lives in one tested script:

```bash
bash "${CLAUDE_SKILL_DIR}/scripts/markdown-gate.sh"
```

With no arguments the script gates the staged ACM markdown set. It auto-repairs and
re-stages fixable structure issues, then blocks (exit 1) on any remaining markdownlint
violation or any **error**-level vale finding (Terminology, AmbiguousRefs); vale warnings
and suggestions are advisory. Missing `markdownlint-cli2`, `vale`, or `jq` degrades to a
**Should fix** advisory (`brew install …`) and does not block. A non-zero exit aborts the
commit.

Then run the link-integrity check on the staged markdown set:

```bash
harness exec check-doc-links.sh \
  $(git diff --cached --name-only --diff-filter=ACM | grep '\.md$')
```

A non-zero exit aborts the commit: a relative `.md` link or `#fragment` in a staged file
points at a nonexistent target. Missing `check-doc-links.sh` degrades to a **Should fix**
advisory and does not block. For a deeper link/prose pass, invoke `/knowledge:markdown-review`.

### 11. Plan-projection staleness gate (when a plans/*.md or plans/INDEX.md is staged)

Trigger this step when the staged set includes any file matching `plans/*.md` or
`plans/INDEX.md`. Those files are generated projections of the `kind:plan` git-bug graph
(Decision D6) — the store is the source of truth, and `plan-project.sh`'s render is
byte-stable, so a staged copy that does not byte-match a fresh render is either a hand-edit
that bypassed git-bug or a file left stale after a git-bug write that was never re-projected
(bug 0e2d247's whole "plan-projection race hardening" class). This is the last line of
defense the `block-plan-file-edit.sh` PreToolUse hook doesn't cover — that hook only stops a
*direct* Edit/Write/MultiEdit; this gate also catches a staged file that arrived via `git add`
after some other route (e.g. a merge, a stash pop, or an editor outside Claude Code):

```bash
harness exec plan-projection-staleness-gate.sh
```

With no arguments the script gates the staged `plans/*.md`/`plans/INDEX.md` set (via
`git diff --cached --name-only`). A non-zero exit aborts the commit: re-run
`plan-reimport.sh --file <path>` if the staged edit is intentional content (pushes it into
git-bug, then re-stage), or `plan-project.sh plan <id> --force` (or `index --force`) if
git-bug already has the right content and the file just needs regenerating. A slug with no
plan-bug yet is skipped, not failed — that is plan-create authoring a brand-new plan for the
first time, with nothing in git-bug yet to compare against.

---

## Staging and commit — MANDATORY FINAL STEP

**This section is not optional.** Pre-flight gates (Steps 1–11) clear the way for this commit — they do not perform it. Reaching this section after all gates pass means you MUST run `git add` and `git commit`. Do not return, do not ask for confirmation, do not summarize the pre-flight results. Commit.

Before staging, run `git status` to see both staged and unstaged changes:

```bash
git status
```

If files are already staged that were not in the caller's supplied list, add them to the explicit staging set (they likely belong to the current phase from prior work). If any already-staged file does not belong to this phase, unstage it with `git restore --staged <file>` and surface a warning.

Stage only the files explicitly supplied by the caller plus any already-staged files and any files reformatted by swiftformat in the CLI pre-flight (Step 5). Never use `git add -A` or `git add .`.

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

For projects without `swiftformat` or `swiftlint`, the CLI pre-flight (Step 5) skips those steps automatically and notes the omission. For projects without Swift Package Manager example executables, it skips the examples step.
For projects without `markdownlint-cli2` or `vale`, the markdown gate (Step 10) degrades to a Should-fix advisory automatically and does not block.
The workflow parse gate (Step 8) only runs when `.claude/workflows/*.js` files are staged; unlike the other gates it does **not** degrade — `node` is required and its absence blocks the commit.
The plan-projection staleness gate (Step 11) only runs when `plans/*.md`/`plans/INDEX.md` files are staged; it does not degrade — `git-bug` is a required project dependency.

---

`assets/graph.mmd` · `assets/graph.png` — invocation graph; generated by `refresh-graph.sh`.
