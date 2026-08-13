---
name: script-review
description: This skill should be used when bash scripts in .claude/skills/*/scripts/ or the shared .claude/scripts/ have been written or modified, or before marking a phase complete.
---

# Script Review

Reviews bash scripts — both skill-local `.claude/skills/*/scripts/` and the shared
`.claude/scripts/` corpus — for correctness, safety, and maintainability. Analogous to
`/code-review` for Swift — automated linters (`shellcheck` for correctness, `shfmt` for
formatting) first, then a focused LLM pass.

## Invocation

```text
/script-review [--no-index-check] [<path> ...]
```

`--no-index-check` — skip the `build-executable-index.sh --check` validation in Step 5.
Use this flag when script-review is invoked as a per-phase gate (e.g. from `plan-implement`)
where global index freshness is a pre-commit responsibility, not a per-phase one.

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

### File and function length (Must fix)

Run the 300-line file / 50-line function gate on each reviewed script:

```bash
bash "$(git rev-parse --show-toplevel)/.claude/scripts/check-bash-length.sh" <script.sh>
bash "$(git rev-parse --show-toplevel)/.claude/scripts/check-bash-hazards.sh" <script.sh>
```

A non-zero exit from the length gate is a **Must fix**. There is no grandfathering: split an oversized file
into a driver plus `lib/` helpers, or decompose the oversized function.
`check-bash-hazards.sh` errors (`cmd | while read`) are **Must fix**; circular-`source`
warnings print and are **Should fix** (do not block).

---

## Step 2 — Structural checks and portability

For each script, verify structural requirements:

| Check | Requirement | Blocking? |
|---|---|---|
| Brew bash-5 shebang | Line 1 must be exactly `#!/opt/homebrew/bin/bash`. Stock macOS `/bin/bash` is 3.2 and `#!/usr/bin/env bash` resolves to it under a bare `PATH`, so both `#!/bin/bash` and `#!/usr/bin/env bash` are flagged (see `CLAUDE.md` → "Bash-5 everywhere") | Must fix |
| `set -euo pipefail` | Must appear within the first 5 lines | Must fix |
| Error messages to stderr | All `echo "Error:..."` or `echo "ERROR:..."` lines use `>&2` | Must fix |
| `REPO=$(git rev-parse --show-toplevel)` | Scripts that use `$REPO` must derive it this way, not from a hardcoded path | Must fix |
| No bare `cd` without restore | Any `cd` must be inside a subshell `(cd ... && ...)`, use `git -C`, or save/restore `$PWD` | Should fix |
| No embedded interpreters | Scripts must not embed Python, Ruby, Perl, or other runtimes via heredocs — use awk for column text work instead | Must fix |

Then run the portability classifier:

```bash
bash "$(git rev-parse --show-toplevel)/.claude/skills/skill-review/scripts/check-portability.sh" <script.sh>
```

Evaluate output against `skill-review/references/rules/portability.md` thresholds (the
canonical rulebook is `skill-creator/references/resource-resolution.md`):

| Finding | Severity |
|---|---|
| Own-resource `$(git rev-parse --show-toplevel)/.claude/skills` or `.claude/scripts` reference in a `# portability: any`-declared shared script | **Must fix** — declared portable but derived project-bound |
| `${CLAUDE_SKILL_DIR}` inside a `.sh` file (not an env var at shell runtime) | **Must fix** |
| Own-resource toplevel ref in an undeclared shared script (no `# portability: any`) | **Should fix** |
| Closure violation — portable-declared script depends on a project-bound script | **Must fix** |

Subject-repo resolution (`git rev-parse --show-toplevel` without a `/.claude/skills` or
`/.claude/scripts` suffix) is never flagged — Bucket 5 by design.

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

Scripts with no decision function skip the route-contract check.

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

## Step 5 — Discoverability (SDO)

The demand-side discoverability check — the script analog of `skill-review`'s Description
(SDO) dimension. A script that no one can find is re-authored ad hoc; the executable header
is what makes it discoverable via `.claude/scripts/INDEX.md`. The header convention is
`.claude/scripts/lib/executable-header.md` — the **single source of truth** for the bar.

| Check | Requirement | Severity |
|---|---|---|
| Header present | The three-field block (`# when:` / `# usage:` / `# approved:`) appears as the first comment lines after the shebang, in that order. The generator keys off `# when:` as the presence marker (its `header_is_present` decision, route-verified by `.claude/scripts/tests/fixtures/build-executable-index.contract`: non-empty `# when:` → present, empty → missing). | **Must fix** if absent |
| Crisp WHEN triggers | `# when:` states the **conditions under which to reach for the script** — WHEN, not WHAT. A vague WHEN that merely paraphrases the script's mechanism ("runs the index generator") is below-bar; it must state the situation that should make a reader prefer the reviewed script over re-authoring. | **Should fix** if vague |
| `# usage:` invocable | A reader can invoke the script correctly from the `# usage:` line alone. | **Should fix** if incomplete |
| `# approved:` accurate | `yes`/`no` matches the actual `.claude/settings.json` `permissions.allow[]` coverage (shared scripts under `Bash(bash .claude/scripts/*)` are `yes`). | **Should fix** if wrong |

**Scope:** the header convention applies to **every** reviewed script, skill-local included.
A shared `.claude/scripts/*.sh` with no `# when:` header also **fails the generator** (D4), so
a missing header there is doubly blocking. Skill-local scripts follow the convention but are not
indexed (D2).

**`--no-index-check`:** when this flag is present, skip the `build-executable-index.sh --check`
validation. Per-file header presence checks (the table above) still run. Only the global
index-freshness check is suppressed.

---

## Reporting format

```text
Script: .claude/skills/plan-archive/scripts/plan-index.sh
shellcheck: PASS (0 errors, 2 style notes — see below)
Structural: PASS
Tests: PASS (52/52)
Discoverability: PASS (header present; WHEN triggers crisp)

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
