# Bash Length Backlog — Wave 3 (CLI-contract, then extract)

**Date:** 2026-08-14
**Status:** Approved — plan `2026-08-14-bash-length-backlog-wave-3` in flight
**Predecessor:** Plan `2026-08-13-bash-length-backlog-wave-2` (landed `0.4.30`)
**Spec:** Wave 2 design `docs/specs/2026-08-13-bash-length-backlog-wave2-design.md`

---

## Background

Wave 2 split the twelve non-runner DEFER scripts and left two test runners
out (`runner-out`, Wave 2 D6). Those two files still fail `check-bash-length.sh`.
This wave live-re-audits them, writes CLI-contract dedicated bats that do not
drive production child suites, then applies the Wave-1 D3 extract.

Phase 0 (live 2026-08-14) classified both leftovers as `coverage-hole`. There
are no `extract-unsafe` leftovers and no new 300/50 hits.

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

Wave 3 does not soften this bar because a file is a test runner.

---

## CLI-contract vs meta-suite

A basename-matched bats that invokes a runner against the repo’s production
child suites is a runner-of-runners. Wave 2 D6 refused that design. This wave
does not invent it and does not exempt the files.

The dedicated suite covers the runner **as a public CLI**: usage, flags, exit
codes, validation. That is CLI-contract coverage.

Forbidden:

- `run "$RUNNER"` (or equivalent) with the default that drives repo workflow
  suites or the `project-create` live integration matrix as the subject
- adding `--dry-run`, a fixture-directory flag, or any other new CLI so that
  a sandbox becomes possible
- rewriting usage to shrink the command-complete list

Allowed:

- `@test`s derived only from the usage/header
- exercising the documented run command only inside a fixture sandbox (next
  section)
- a recorded `coverage-hole` stop when the usage/header cannot aim the run
  command at a fixture

Phase 0 already recorded that stop class for both leftovers. Phase 2 confirms
it in CHANGELOG and does not invent a meta-suite to force READY.

---

## Fixture-sandbox rules

The documented run command may run only against a **fixture sandbox**: a temp
tree, a documented dry-run, or a single filtered fixture the usage/header
already allows.

```bash
# Hypothetical — not a drop-in for run-tests.sh. Only valid when that
# runner's usage/header already documents a fixture-directory operand.
# run-tests.sh Usage is `./run-tests.sh` with no operands; do not invent $1.
@test "documented fixture operand executes a one-file tree" {
  fixture="$(mktemp -d)"
  printf '%s\n' '#!/usr/bin/env bats' '@test "ok" { true }' >"$fixture/ok.bats"
  run "$RUNNER" "$fixture"
  [ "$status" -eq 0 ]
}
```

`run-tests.sh` Usage is `./run-tests.sh` with no operands and no flags. There
is no fixture path. Phase 2 records `coverage-hole` (`no-fixture-operand`).

`integration-test.sh` Usage selects live archetypes (`library`, `macro`, …)
or `KEEP=1`. Those operands run the real toolchain matrix, not a caller-supplied
fixture tree. Phase 2 records `coverage-hole` (`live-matrix-only`).

Do not add flags to make a sandbox possible. One runner’s hole does not block
READY work on the other.

---

## Extract layout

Helpers live in the driver’s sibling `lib/` as flat `*-lib.sh` files.

| Driver | Lib | Dedicated bats |
|---|---|---|
| `.claude/workflows/tests/run-tests.sh` | `.claude/workflows/tests/lib/run-tests-lib.sh` | `.claude/workflows/tests/run-tests.bats` (same directory; do not nest `tests/tests/`) |
| `.claude/skills/project-create/scripts/integration-test.sh` | `.claude/skills/project-create/scripts/lib/integration-test-lib.sh` | `.claude/skills/project-create/tests/integration-test.bats` (Wave-2 skill-local `<skill>/tests/<basename>.bats`) |

The driver remains the only public entry point. Source with `BASH_SOURCE`:

```bash
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/run-tests-lib.sh
source "$SCRIPT_DIR/lib/run-tests-lib.sh"
```

Preserve `SCRIPT_DIR` across `source`. Libraries are source-only: no `set -e`;
include an `_STEM_LIB_SOURCED` guard. Do not locate own files with
`git rev-parse --show-toplevel`. If one lib exceeds 300 lines, add another
focused `*-lib.sh`. Split `t_macro` and `t_linking` to ≤50 in the lib, not by
shrinking the public CLI.

Phase 3 extracts only runners Phase 2 marked READY. Coverage-hole rows skip
the extract.

---

## Fail-closed `extract-unsafe`

If the extract would require a behavior change, the dedicated suite goes red,
the public CLI/path/flags/exit/stdout change, or `check-bash-length.sh` still
fails on the driver or any new helper: **revert the extract**. Do not rewrite
tests to match a new contract. Record `extract-unsafe`, leave the length bug
open, continue.

Phase 4 retries only that class (plus any new 300/50 hits Phase 0 listed)
under the same READY-then-split rule. Phase 0 listed none.

---

## Thresholds unchanged

`check-bash-length.sh` caps stay 300 file / 50 function. git-commit Step 7b,
script-review Step 1, and coding-standards §5.11 stay as landed. No
grandfathering and no per-file allow-list. No `is-a-test-runner` exemption.

Close `fc8a01c8` / `72402e65` only after a green extract under those caps.
A coverage-hole or `extract-unsafe` stop leaves the matching bug open.

---

## Success

- Each leftover runner has a READY CLI-contract suite or a recorded
  coverage-hole stop.
- Each READY extract is ≤300/50; its dedicated suite is still green; its
  length bug is closed.
- Public paths, flags, exit codes, and stdout of both runners are unchanged.
- Gate wiring and thresholds are unchanged.
- Wave-2 decisions are not rewritten.

---

## Decisions

| ID | Decision |
|---|---|
| D1 | Wave 3 is the two Wave-2 runners plus Phase 0 leftovers only. |
| D2 | READY bar is Wave 1 D2 unchanged. |
| D3 | Runner disposition is CLI-contract + fixture sandbox, not a meta-suite and not an exemption. |
| D4 | Split style is Wave 1 D3 unchanged (`lib/<stem>-lib.sh`). |
| D5 | 300/50 wiring unchanged. |
| D6 | Release kind is `patch`. |

---

## Follow-on (not this plan)

**Wave 4 — fixture CLI, then extract.** Plan
`2026-08-14-bash-length-backlog-wave-4`, spec
`docs/specs/2026-08-14-bash-length-backlog-wave4-design.md`. Adds
`--fixture <dir>` and `--dry-run` on the two leftover runners (reverses
only Wave 3 D3), READY bats, extract to 300/50, `*.bash` in the length
gate, and `/bash-length`. Does not rewrite this wave’s coverage-hole
history.
