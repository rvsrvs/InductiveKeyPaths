---
name: script-review
description: This skill should be used when bash scripts in .claude/skills/*/scripts/ have been written or modified, or before marking a phase complete.
---

# Script Review

Reviews bash scripts in skill `scripts/` directories for correctness, safety, and
maintainability. Analogous to `/code-review` for Swift — automated linters
(`shellcheck` for correctness, `shfmt` for formatting) first, then a focused LLM pass.

## Invocation

```text
/script-review [<path> ...]
```

If no paths are provided, review all staged `.sh` files:

```bash
git diff --cached --name-only | grep '\.sh$'
```

---

## Step 1 — shellcheck

Run `shellcheck` on each script:

```bash
shellcheck --severity=style <script.sh>
```

**Severity levels:**

- `error` — Must fix. Blocks commit.
- `warning` — Must fix. Blocks commit.
- `info` / `style` — Should fix. Surfaced but does not block.

If `shellcheck` is not installed, report **Should fix: shellcheck not installed**
(`brew install shellcheck` to install) and continue to Step 2 without shellcheck results.

### shfmt (formatting)

Check formatting against the project's 4-space bash style:

```bash
shfmt -d -i 4 -ci <script.sh>
```

Any diff output is a **Should fix** (formatting) — surfaced but non-blocking, so existing
scripts are not force-reformatted. Apply the fix with `shfmt -w -i 4 -ci <script.sh>` when
adopting. If `shfmt` is not installed, report **Should fix** (`brew install shfmt`) and
continue.

---

## Step 2 — Structural checks

For each script, verify:

| Check | Requirement | Blocking? |
|---|---|---|
| Brew bash-5 shebang | Line 1 must be exactly `#!/opt/homebrew/bin/bash`. Stock macOS `/bin/bash` is 3.2 and `#!/usr/bin/env bash` resolves to it under a bare `PATH`, so both `#!/bin/bash` and `#!/usr/bin/env bash` are flagged (see `CLAUDE.md` → "Bash-5 everywhere") | Must fix |
| `set -euo pipefail` | Must appear within the first 5 lines | Must fix |
| Error messages to stderr | All `echo "Error:..."` or `echo "ERROR:..."` lines use `>&2` | Must fix |
| `REPO=$(git rev-parse --show-toplevel)` | Scripts that use `$REPO` must derive it this way, not from a hardcoded path | Must fix |
| No bare `cd` without restore | Any `cd` must be inside a subshell `(cd ... && ...)`, use `git -C`, or save/restore `$PWD` | Should fix |
| No embedded interpreters | Scripts must not embed Python, Ruby, Perl, or other runtimes via heredocs — use awk for column text work instead | Must fix |

---

## Step 3 — Test coverage check

For each script at path `.claude/skills/<skill>/scripts/<name>.sh`, derive `<skill>`
as the path segment between `skills/` and `scripts/`. Check whether a corresponding
test exists:

```bash
ls .claude/skills/<skill>/tests/
```

If `tests/run-tests.sh` exists, verify it passes:

```bash
bash .claude/skills/<skill>/tests/run-tests.sh
```

**If no test file exists:** report as a **Should fix** gap. New scripts should ship with
tests in the same commit (per `git-commit` pre-flight Step 6).

---

## Step 3b — Route-contract check

If a changed script contains a **decision function** — a small pure route function of state
that emits a branch label (a `route_after_*`-shaped function; see
`coding-standards` → `references/workflow/01-WorkflowRouteDiscipline.md` §17.1) — its
route/state-transition contract must be verified with `route-verify`. Invoke `/route-verify`
against the script and its contract fixture:

```bash
bash .claude/skills/route-verify/scripts/assert-route.sh <script.sh> <fixture-file>
```

- A missing contract fixture for a decision function is a **Should fix** gap — the route
  contract is untested.
- A failing contract is a **Must fix** — the routing decision does not match its documented
  fixture.

Scripts with no decision function skip this step.

---

## Step 4 — LLM quality review

Read each script in full and evaluate these categories. Report findings as
**Must fix**, **Should fix**, or **Info**.

### Correctness

- Does the script behave correctly when run from an unexpected working directory?
  (All file paths should be absolute, derived from `$REPO`.)
- Are all external commands checked for availability before use?
- Does the script handle the case where `git rev-parse --show-toplevel` fails
  (not in a git repo)?

### Idempotency

- Is the script safe to run twice? (e.g., `init` commands should not corrupt state
  on a second invocation.)
- Do `add` or `update` operations guard against duplicates?

### Error propagation

- Do error paths exit with a non-zero code?
- Is stderr used for all error and warning messages?
- Does the script distinguish between "nothing to do" (exit 0) and "something went
  wrong" (exit 1)?

### Git interaction safety

- Does the script avoid modifying the working tree or index unexpectedly?
- If the script commits (e.g., an archive step), does it verify it is on the correct
  branch first?
- Does the script use `git -C "$REPO"` consistently rather than relying on `$PWD`?

---

## Reporting format

```text
Script: .claude/skills/plan-archive/scripts/plan-index.sh
shellcheck: PASS (0 errors, 2 style notes — see below)
Structural: PASS
Tests: PASS (52/52)

Must fix:
  (none)

Should fix:
  - [shellcheck SC2086] line 42: double-quote $PLAN_ID to prevent word splitting
  - [idempotency] The 'add' command does not guard against a plan ID that is
    already present but with a different title.

Info:
  - Script targets macOS only (uses sed -i ''); will need a guard for Linux/CI.
```

---

## Portability note

If the script targets macOS only (e.g., uses `sed -i ''`), note this as **Info**.
If it targets Linux/CI as well, the sed invocation needs a guard or alternative.
