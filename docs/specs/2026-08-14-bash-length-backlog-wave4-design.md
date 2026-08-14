# Bash Length Backlog — Wave 4 (fixture CLI, then extract)

**Date:** 2026-08-14
**Status:** Approved — plan `2026-08-14-bash-length-backlog-wave-4` in flight
**Predecessor:** Plan `2026-08-14-bash-length-backlog-wave-3` (landed `0.4.31`)
**Spec:** Wave 3 design `docs/specs/2026-08-14-bash-length-backlog-wave3-design.md`

---

## Background

Wave 3 classified both leftover runners as `coverage-hole` because READY
required a fixture-aimed run command and Wave 3 D3 forbade adding that CLI.
This wave **adds** `--fixture <dir>` and `--dry-run` on both leftovers, writes
CLI-contract bats, extracts to 300/50, closes `fc8a01c8` and `72402e65`,
extends the length gate to tracked `*.bash`, and adds `/bash-length`.

Phase 0 (live 2026-08-14): the two runners still fail the no-args `*.sh`
gate (`run-tests.sh` 513; `integration-test.sh` 384, `t_macro`/`t_linking` 68).
Eleven tracked `*.bash` files are all ≤235 and currently ungated. Two
extensionless hook shebangs exist outside this plan's gate.

---

## READY bar

A script is **READY** only if all of the following hold at plan start **and**
immediately before its split phase:

1. **Dedicated suite.** A sibling bats file named for the script exists
   (`.claude/scripts/tests/<basename>.bats`, or `<skill>/tests/<basename>.bats` for
   skill-local scripts).
2. **Green.** That suite exits 0 today (not merely “a `.bats` file exists”).
3. **Command-complete.** Every public subcommand and every documented flag appears
   in at least one `@test`. The command list is taken from the script’s usage /
   header comment, not from reading the implementation.
4. **Suite not itself bug-filed.** No open `kind:bug` says this suite is broken
   (example: `plan-index.bats` parse failure → `plan-index.sh` is DEFER even though
   a large bats file exists).

Otherwise the script is **DEFER**, with a one-line reason (`no-suite` / `suite-red` /
`coverage-hole` / `suite-bug` / `is-a-test-runner`).

Classification is **re-run** before each split. A script that fails the bar mid-plan
is skipped, not force-split.

Wave 4 does not soften this bar because a file is a test runner. Command-complete
is taken from the usage/header **after** the new flags are documented.

---

## New CLI (`--fixture` and `--dry-run`)

Both leftovers gain the same two flags. Default invocation (no new flags) is
frozen: same live / production path, flags, exit codes, and stdout/stderr as
Wave 3.

```bash
./run-tests.sh --dry-run
./run-tests.sh --fixture "$sandbox"
./integration-test.sh --dry-run
./integration-test.sh --fixture "$sandbox" library
```

`--dry-run` must not invoke production child suites, `js-syntax-gate.sh`,
`validate-workflow-meta.sh`, or the live archetype matrix. It may print the
resolved workdir / file list and exit 0 when arguments are valid.

`--fixture <dir>` aims the run command at that tree only. It must not fall
back to the repo `.claude/workflows/` tree or a live `mktemp` matrix root.

`KEEP=1` and existing archetype operands on `integration-test.sh` stay.

Unknown flags and a missing `--fixture` directory exit non-zero and print
usage. `--fixture` requires a directory operand.

### `--fixture` semantics (from current usage/header)

Do not invent a second runner protocol. The existing run commands stay; only
their root tree is redirected.

**`run-tests.sh`.** Usage today is `./run-tests.sh` with no operands. The
script runs the workflow parse/meta gates and static source contracts against
`$REPO/.claude/workflows`. With `--fixture <dir>`:

- The fixture is a directory the bats file owns.
- The run command targets files in that directory only (`$dir/*.js` for the
  parse/meta gates; static contracts that hard-code a repo workflow path
  must not run against production files).
- An empty or marker tree is enough for `--dry-run` and for validation
  tests (usage, missing dir, unknown flag).
- A one-file valid `.js` tree is enough to exercise `--fixture` without a
  mini production workflow suite.

**`integration-test.sh`.** Usage today is `integration-test.sh` (all
archetypes), `integration-test.sh library macro` (subset), and `KEEP=1`.
With `--fixture <dir>` the workdir is that directory instead of
`mktemp`. `--dry-run` lists the selected archetypes and does not scaffold
or invoke `swift` / `tuist` / `xcodebuild`. Archetype operands still
select the subset. `KEEP=1` still skips deleting a created temp workdir
on the default path; it is a no-op when `--fixture` owns the tree.

---

## Default-path freeze

The no-new-flag path is a regression surface. Dedicated bats must assert:

- `run-tests.sh` with no args still runs the live workflow parse/meta gates
  and the existing static contracts (do **not** invoke that default from
  bats — assert it via usage/header plus a `--dry-run` print of the
  default root, or via a skipped live case that is documentation-only).
- `integration-test.sh` with no new flags still selects `ALL` archetypes
  when no operands are given, still honors `KEEP=1`, and still uses a
  throwaway workdir.

Bats must not invoke the default that drives repo workflow suites or the
live `project-create` matrix as the subject under test.

---

## Fixture-sandbox vs meta-suite

A fixture sandbox is a temp directory owned by the bats file.

Forbidden (meta-suite):

- `run "$RUNNER"` with the default that drives repo workflow suites
- invoking `integration-test.sh` so the live archetype matrix is the
  subject
- a bats that drives a runner that then drives production child bats

Allowed:

- `@test`s from the usage/header after the new flags are documented
- `--dry-run` with or without `--fixture`
- `--fixture` against a bats-owned tree (empty, marker, or one-file)

---

## D8 staging

`git-commit` Step 7b cannot stage an over-cap `.sh`. Work order inside
each runner pair is still READY-then-split (CLI + bats green in the
worktree, then extract).

- READY-phase commit stages bats + CHANGELOG (and any new helper already
  ≤300/50). Production leftover `.sh` stays unstaged.
- Extract-phase commit is the first commit that stages
  `.claude/workflows/tests/run-tests.sh` or
  `.claude/skills/project-create/scripts/integration-test.sh`. The staged
  runner must be ≤300/50 in the index.

---

## Extract layout

Helpers live in the driver’s sibling `lib/` as flat `*-lib.sh` files.

| Driver | Lib | Dedicated bats |
|---|---|---|
| `.claude/workflows/tests/run-tests.sh` | `.claude/workflows/tests/lib/run-tests-lib.sh` | `.claude/workflows/tests/run-tests.bats` |
| `.claude/skills/project-create/scripts/integration-test.sh` | `.claude/skills/project-create/scripts/lib/integration-test-lib.sh` | `.claude/skills/project-create/tests/integration-test.bats` |

The driver remains the only public entry point. Source with `BASH_SOURCE`.
Libraries are source-only: no `set -e`; include an `_STEM_LIB_SOURCED`
guard. Do not locate own files with `git rev-parse --show-toplevel`.

If extract would change behavior, go red, or still fail 300/50: revert,
record `extract-unsafe`, leave the matching length bug open, continue the
other runner.

---

## `*.bash` gate

`check-bash-length.sh` with no args lists `git ls-files '*.sh' '*.bash'`.
git-commit Step 7b filters staged `*.sh` **and** `*.bash`. script-review
Step 1 already takes explicit paths. coding-standards §5.11 names both
extensions. `*.bats` stay unlisted. Thresholds stay 300 / 50. No
grandfathering. Extensionless hook shebangs stay out of this plan.

---

## `/bash-length` report + sketch

Skill path: `.claude/skills/bash-length/` (`skill-creator`). Bundled
script runs the no-args checker, prints file/function hits, and emits a
proposed `lib/<stem>-lib.sh` split (which functions, suggested helper
names). It never writes driver/`lib/` files, never runs extract, and
never files bugs. `SKILL.md` `description:` is WHEN-only.

---

## Thresholds unchanged

`MAX_FILE_LINES` / `MAX_FUNC_LINES` stay 300 / 50. No per-file
allow-list. Close `fc8a01c8` / `72402e65` only after a green extract
under those caps. An `extract-unsafe` stop leaves the matching bug open.

---

## Success

- Both leftovers have documented `--fixture` / `--dry-run` and READY
  CLI-contract suites, or a recorded `extract-unsafe` stop.
- Each green extract is ≤300/50; its dedicated suite is still green; its
  length bug is closed.
- Default (no new flags) path is unchanged.
- No-args `check-bash-length.sh` includes `*.bash`, excludes `*.bats`,
  and exits 0 (or only recorded extract-unsafe hits remain).
- `/bash-length` report matches the checker.

---

## Decisions

| ID | Decision |
|---|---|
| D1 | Wave 4 is the two leftovers + `*.bash` gate + `/bash-length`. |
| D2 | READY bar is Wave 1 D2 unchanged. |
| D3 | Add `--fixture <dir>` and `--dry-run` on both leftovers. Default path frozen. |
| D4 | Split style is Wave 1 D3 unchanged (`lib/<stem>-lib.sh`). |
| D5 | Gate tracked `*.sh` and `*.bash`; still exclude `*.bats`. |
| D6 | `/bash-length` is report + propose-extract sketch; never writes the split. |
| D7 | Release kind is `patch`. |
| D8 | Stage each leftover `.sh` only in its extract-phase commit. |
