# Portable AIPrompts harness mechanisms

> **Release:** patch
> **Landed:** 0.4.29
>
> Generated projection of the `kind:plan` git-bug graph — do not edit by hand.
> Regenerate with `plan-project.sh plan <id>`; edit the bug, not the generated projection.

---

## Overview

An evaluation of the compositional-ai `AIPrompts` script corpus found a handful of
**portable mechanisms** this repo does not have, sitting next to a large volume of
beads / Dolt / Graphite / `PLAN.md` ceremony we must not import. This plan rewrites
those ideas as first-party brew-bash-5 scripts and bats, landed into existing skills
and `.claude/scripts/` — never as vendored AIPrompts files.

The twelve adopted ideas are: bats store/tree isolation (with a retrofit of every
existing sourced lib), circular markdown-link detection, `cmd | while read` (plus a
circular-`source` warning), diagnostic log + heartbeat, parse-test-log, MacroTesting
discovery (env-only), scheme-list parsing, a thin tool resolver, a deterministic
plan-structure preflight, typed STOP codes, git-bug store-health preflight, and a
tuned markdown section-size **and file-size** gate. Brew mikefarah `yq` lands as a
**helper-only** library so later plans can consume it.

### Delivered vs. deferred

| | Prior state | This plan's end state |
|---|---|---|
| Bats isolation | Fixtures are hermetic by convention; sourced libs can `git rev-parse` into the live tree/store | `require_test_isolation` fail-closed under BATS; required `refs/bugs` fingerprint helper + bats; every existing sourced lib retrofitted |
| Markdown link integrity | `check-doc-links.sh` dangling targets + fragments | Same, plus cycle detection; file split so `08413db` can close if functions drop under 50 |
| Bash hazards | `check-bash-length.sh` 300/50 only | Sibling `check-bash-hazards.sh` for `cmd \| while read` + circular-`source` warning |
| Long-script visibility | Ad-hoc stderr | Sourceable `diagnostic-log.sh` (keep log on failure) + heartbeat |
| Test-log summary | Agents scrape MCP / raw logs | `parse-test-log.sh` KEY=value totals from golden old/new Xcode and `swift test` lines |
| MacroTesting re-record | §10.5 prose; no discovery helper | `discover-macro-recording.sh` prints env + target; no file mutation |
| Scheme listing | Documented in `xcode-build-expert` | `list-schemes.sh` parses stubbed `xcodebuild -list` |
| Tool resolution | Copy-paste `command -v` | `tool-resolver.sh`: `./bin` → `$TOOL_PATH` → PATH |
| Plan structure | Expensive six-dimension `plan-review` only | Cheap grep preflight (Judge, Release, checklist, gates) before fan-out |
| STOP taxonomy | `plan-stop-triage.sh --class` (review categories) | Additive `STOP_CODE=` + exit 1–5 (`entry`/`impl`/`verify`/`accept`/`abort`); existing `--class` unchanged |
| Store health | `plan-bug-verify.sh landed-implies-closed` only | Extra subcommands: `tool`, `snapshot`, `lock`, `leftover-open` |
| Markdown structure | LLM prose in `markdown-review` | `check-md-structure.sh` (200-line `##`/`###` sections **and** 800-line file cap); review-only |
| YAML / `yq` | Not an approved harness tool | Brew mikefarah `yq` + `yq-helpers.sh` + bats + `cli-preflight.sh` line; **no** feature consumer this plan |
| Phase rollback / occupancy / pre-land timed gates | Missing | Still deferred (separate plans) |

### Unchanged behaviors

- Public Swift optic API (`InductiveKeyPath` / `InductiveCasePath` / `InductiveTraversal`, macros, operators) — this plan does not touch `Sources/` or `Tests/` product code.
- git-bug remains the plan/bug source of truth; `plans/*.md` stay projections.
- Named worktree pin (`enforce-worktree-branch.sh`); agents still never switch/rebase/reset to “fix” isolation.
- Never merge; never push `master`; land still ends at a merge-ready PR.
- `check-bash-length.sh` brace-depth 300/50 — unchanged; new scripts obey it.
- `check-scripting-language-policy.sh` (brew bash 5, JS harness-only, no Python/Perl).
- `plan-stop-triage.sh --class` priority mapping (`test-failure` → high, `scope` → med, else low).
- MacroTesting §10.5: no file-mutating recorder; `MACRO_TESTING_RECORD` remains suite-managed.
- MCP-first / `block-raw-build.sh` when Xcode is open; Grok overlay still uses `swift build` / `swift test`.
- `check-doc-links.sh` dangling-target and fragment semantics (cycles are additive).

---

## Non-Goals

- Vendoring or copying AIPrompts files; beads, Dolt, Graphite, `PLAN.md` frontmatter, or planstatus JSON.
- Dynamic worktree pool (`init-pool` / `allocate-slot`), `git-checkout-guard`, phase rollback/amend, step-progress, timed pre-land gates, tooling-PR aggregator, structured gate-result comments.
- Python/Perl (including AIPrompts `find-duplicate-functions` and coverage parsers).
- Any `Package.swift` dependency change.
- A YAML rewrite of the plan store, a `pool.yaml`, or a required `yq` consumer beyond the helper.
- Wiring `check-md-structure.sh` (section or file cap) into `git-commit` this plan.
- Closing `233d31ac` (`gitbug-snapshot.bats` 7 failures) unless Phase 1 isolation actually fixes them — do not paper over.
- The 29 P3 oversized-bash filings except the `08413db` constraint on `check-doc-links.sh`.
- A new skill. Fold into existing skills + `.claude/scripts/`.
- Vision.md / Evolution.md edits (the CHANGELOG “Evolution series — overall progress” table is in scope in Phase 7).

---

## Risks & Mitigations

| Risk | Likelihood | Mitigation |
|---|---|---|
| Isolation retrofit breaks bats that source a lib without `PROJECT_ROOT` | Med | Phase 1 inventories every sourced lib and every bats file that loads it; set `PROJECT_ROOT` in those suites (or the shared helper) before the guard is live. Stall recovery: revert the guard, fix the suite, re-apply. |
| Circular-link DFS false-positives on wiki / skill-graph / plan INDEX | Med | `markdown-review` always runs cycle detection. Promote to `git-commit` only if a full-tree audit is clean; otherwise leave review-only and file a `kind:bug`. |
| Store-health or fingerprint tests touch the live `refs/bugs` (git-bug 0.10.1 bleve) | Med | Hermetic fixtures only. Isolation fingerprint fails the test if the fixture store hash changes. Do not run `git bug` against the worktree store from bats. |
| `yq` missing on a developer machine after Phase 2 | Low | Phase 2 adds an **advisory** `yq` line to `cli-preflight.sh` (missing → warning, exit 0). Phase 7 adds `brew install yq` to CLAUDE.md first-time setup and then fail-closes that same line. |
| `check-doc-links.sh` split regresses dangling/fragment checks | Low | Existing `check-doc-links` bats must stay green; cycle tests are new fixtures only. |
| Live markdown exceeds 200-line sections or 800-line files | Med | Phase 4 is review-only. Split offenders in that phase **or** file tracked `kind:bug` entries; do not raise defaults without a Decision Log amendment. |

---

## Global Constraints

- Zero warnings — `Package.swift` treats warnings as errors (unaffected; do not touch product Swift).
- Brew bash 5 only (`#!/opt/homebrew/bin/bash`); no Python/Perl; JS remains harness-only.
- No `Package.swift` dependency changes. `yq` is Homebrew only (mikefarah).
- New and edited `.sh` files obey 300/50 (`check-bash-length.sh`); split rather than grow `check-doc-links.sh` (`08413db`).
- New sourced libraries call `require_test_isolation` (D1). This plan retrofits every **existing** sourced lib listed in Phase 1.
- New YAML reads go through `yq-helpers.sh`, not ad-hoc `yq` flags (no force-migration of existing scripts).
- Never `git add -A`. Never switch the worktree branch to “fix” a pin.
- Store-mutating scripts stay under `with_store_lock`; bats never take the live lock.

---

## Decision Log

| ID | Decision | Context | Options considered | Outcome |
|---|---|---|---|---|
| D1 | Fail-closed bats isolation + retrofit every existing sourced lib | AIPrompts `require_test_isolation`; IKP libs can fall back to `git rev-parse` | (a) helper-only, opt-in for new libs; (b) retrofit all sourced libs | (b) — explicit Group F |
| D2 | Rewrite ideas; do not vendor AIPrompts | 787-file corpus is beads/Graphite-coupled | (a) copy scripts; (b) rewrite to IKP SDO + bash 5 | (b) |
| D3 | `yq` helper-only this plan | User wants yq in-tree for later use | (a) implement a yq-backed feature; (b) helper + bats + preflight only | (b) — Group B |
| D4 | Review-only 200-line `##`/`###` **and** 800-line file cap | User locked both caps after plan-review | (a) no file cap; (b) 400; (c) 800; (d) 1500 | (c) 800 + 200-line sections; not a commit gate |
| D5 | Circular links: review-only unless the live graph is clean | Unknown cycle count in wiki/skills | (a) always `git-commit`; (b) review-only this plan; (c) promote only if Phase 3 audit is clean | (c) |
| D6 | STOP codes are additive: exit 1–5 + `STOP_CODE=` KEY=value | Existing `--class` is a review taxonomy, not a pipeline stage | (a) replace `--class`; (b) integers only; (c) tokens only; (d) both, additive | (d) |
| D7 | Release kind `patch` | Harness-only; no library API | major / minor / patch | `patch` |
| D8 | No new skill | Twelve small mechanisms | (a) `harness-ops` skill; (b) fold into existing | (b) — Group E |
| D9 | Do not close `233d31ac` unless isolation actually fixes it | Pre-existing snapshot bats failures | (a) close as side-effect; (b) only if Phase 1 proves the fix | (b) |
| D10 | `assert_gitbug_refs_unchanged` is required | Overview called the fingerprint optional; Judge already required it | (a) drop Judge/test; (b) required helper + bats | (b) — plan-review Must-fix |

### D1 — Fail-closed bats isolation + retrofit

Under `BATS_TEST_FILENAME`, a sourced library must not resolve the live worktree or
git-bug store via `git rev-parse --show-toplevel`. `require_test_isolation <lib-name>`
returns 1 when that variable is set and `PROJECT_ROOT` is empty. Production (no BATS)
remains unrestricted.

Existing sourced libraries at authoring time (must all be retrofitted in Phase 1):

- `.claude/scripts/lib/gitbug-snapshot.sh`
- `.claude/scripts/lib/gitbug-store-lock.sh`
- `.claude/scripts/lib/plan-projection-guard.sh`
- `.claude/scripts/lib/wiki-root.sh`
- `.claude/scripts/lib/wiki-sibling-path.sh`
- `.claude/skills/wiki-maintenance/scripts/lib/wiki-slug.sh`

Re-audit `find` at Phase 1 Step 1; any additional `*-lib.sh` / `scripts/lib/*.sh`
outside fixtures joins the list. Entrypoints (executed, not sourced) are out of scope.

```bash
require_test_isolation() {
    local lib_name="${1:-unknown library}"
    if [[ -n "${BATS_TEST_FILENAME:-}" && -z "${PROJECT_ROOT:-}" ]]; then
        echo "ERROR: PROJECT_ROOT must be set before sourcing ${lib_name} in tests" >&2
        return 1
    fi
    return 0
}
```

### D2 — Rewrite, do not vendor

AIPrompts shebangs (`#!/usr/bin/env bash`), Python helpers, `mapfile` in the raw tool
shell, beads types, and Graphite aliases invert project law. Every script in this plan
is authored here with SDO headers (`when` / `usage` / `portability` / `approved`).

### D3 — `yq` helper-only

Approve Homebrew **mikefarah** `yq` (not kislyuk/jq-syntax `yq`). Ship
`yq-helpers.sh` (`yq_read`, `yq_write`, `yq_file_exists_and_valid`, `yq_read_keys`)
and bats against fixture YAML. No plan, pool, or wiki feature is required to call it.

Phase 2 **must** add an advisory presence line to `cli-preflight.sh` (not
`check-agent-swift-tools.sh`, which is not a tree script). Phase 7 fail-closes that
same line after CLAUDE.md lists `brew install yq`.

### D4 — Section size and file size, review-only

`check-md-structure.sh` fails when:

- a `##` or `###` section body exceeds `${MAX_MD_SECTION_LINES:-200}` lines, or
- the file exceeds `${MAX_MD_FILE_LINES:-800}` lines.

Heading-depth skips are already markdownlint MD001; do not duplicate. Invoke from
`markdown-review` only — not `git-commit`. Live offenders in Phase 4 are split or
filed as `kind:bug`; do not raise the defaults without amending this decision.

### D5 — Circular links gated on a live audit

Extract link collection from `check-doc-links.sh` so the file/function stays under
300/50 (`08413db`). Cycle DFS + memo is a sibling lib. `markdown-review` always runs
it. `git-commit` Step 10 grows a cycle pass **only** if Phase 3’s full-tree audit
reports zero cycles; otherwise file a bug and keep the commit gate as it is today.
There is no `CHECK_DOC_CYCLES` env gate.

### D6 — Additive STOP codes

Pipeline stage codes (from the AIPrompts execute-plan taxonomy, retargeted):

| Exit | `STOP_CODE` | Meaning |
|---|---|---|
| 1 | `entry` | Failed to enter the phase |
| 2 | `impl` | Implementation failed |
| 3 | `verify` | Verify/gates failed |
| 4 | `accept` | Accept/ledger/commit failed |
| 5 | `abort` | Operator/workflow abort |

`plan-stop-triage.sh` gains `--code <token>` (optional). Signature becomes
plan + phase + class + code when code is present. Existing `--class` callers stay
valid. `plan-implement` workflow (JS + Rhai) emits `STOP_CODE=` on stdout when it
STOPs; it does not replace the review-finding `category`.

### D7 — `patch`

No public library symbol changes. Land-time tagger applies a patch bump.

### D8 — No new skill

Update `coding-standards`, `script-review`, `markdown-review`, `plan-review`,
`xcode-build-expert`, `git-commit`, and `plan-implement` / `plan-stop-triage`
callers. Regenerate `.claude/scripts/INDEX.md`.

### D9 — `233d31ac` stays open unless proven fixed

Phase 1 may make snapshot bats stricter. If all seven failures go green as a
direct result, close the bug in that phase. Otherwise leave it and do not claim a fix.

### D10 — Fingerprint helper is required

`assert_gitbug_refs_unchanged` is a required produce of Phase 1, with a required
Judge (`isolationFingerprintDetectsStoreWrite`). It hashes a **fixture** store
path under `PROJECT_ROOT`, never the live worktree `refs/bugs`.

---

## Architectural Notes

This plan adds shared **sourceable libraries** under `.claude/scripts/lib/` and
small **gates/helpers** beside existing scripts. It does not change the git-bug
plan model, worktree pin, land path, or optic architecture.

Invariants:

1. BATS + empty `PROJECT_ROOT` ⇒ sourced lib refuses to load.
2. Diagnostic logs delete on exit 0 and keep + print the path on non-zero.
3. `yq-helpers` is the only supported `yq` API; later plans consume it rather than
   inventing flags.
4. Store-health and isolation tests never open the live git-bug store.
5. Review-only gates (`check-md-structure`, cycles until the audit is clean) must
   not be quietly promoted to `git-commit` outside this plan’s D5 rule.

---

## Traceability

| Goal / requirement | Phase(s) | Key tasks | Verification |
|---|---|---|---|
| Bats cannot source a lib into the live tree/store | 1 | `require_test_isolation`; retrofit listed libs; required refs fingerprint | `test-isolation.bats` |
| `yq` available as a later-plan primitive | 2, 7 | `yq-helpers.sh`; brew note; `cli-preflight.sh` line | `yq-helpers.bats` |
| Tool lookup is one helper | 2 | `tool-resolver.sh` | `tool-resolver.bats` |
| Failure logs survive; long waits heartbeat | 2 | `diagnostic-log.sh` | `diagnostic-log.bats` |
| `cmd \| while read` and circular `source` are gated | 3 | `check-bash-hazards.sh`; wire `script-review` + `git-commit` | `check-bash-hazards.bats` |
| Markdown cycles detected; `08413db` unblocked | 3 | Split `check-doc-links`; cycle DFS | existing + new `check-doc-links` bats |
| Section- and file-size gate (review-only) | 4 | `check-md-structure.sh` 200/800; `markdown-review` | `check-md-structure.bats` |
| Headless test-log summary | 5 | `parse-test-log.sh` | `parse-test-log.bats` (golden lines) |
| MacroTesting discovery without mutation | 5 | `discover-macro-recording.sh` | `discover-macro-recording.bats` |
| Scheme list without live Xcode | 5 | `list-schemes.sh` | `list-schemes.bats` (stub `-list`) |
| Cheap plan-structure preflight | 6 | `check-plan-structure.sh`; `plan-review` Step 0 | `check-plan-structure.bats` |
| Typed STOP codes | 6 | `--code` + `STOP_CODE=`; workflow emit; `stop-protocol.md` | `plan-stop-triage.bats` |
| Broader store-health | 6 | `plan-bug-verify.sh` `tool`/`snapshot`/`lock`/`leftover-open` | `plan-bug-verify.bats` (hermetic) |
| Docs / INDEX / first-time `yq` | 7 | skills, CLAUDE.md, CHANGELOG Unreleased + Evolution table, INDEX | markdown gate + `build-executable-index.sh` |

---

## Phases at a Glance

| Phase | Status |
|---|---|
| phase-1 | [x] complete |
| phase-2 | [x] complete |
| phase-3 | [x] complete |
| phase-4 | [x] complete |
| phase-5 | [x] complete |
| phase-6 | [x] complete |
| phase-7 | [x] complete |
| phase-8 | [x] complete |

---

## Phase `phase-1` — [x]

> **Depends on:** _none (root)_

**Name:** Bats isolation guard and sourced-lib retrofit

### Goal

Sourced libraries refuse to load under BATS unless `PROJECT_ROOT` is set, and every
existing sourced lib honors that guard.

### Interfaces

- **Consumes:** `.claude/scripts/tests/lib/test-utils.bash`; the sourced libs listed in D1
- **Produces:** `require_test_isolation`; `assert_gitbug_refs_unchanged`; retrofitted libs

### Prerequisites

Working tree clean; this plan imported into git-bug. Do not name a session worktree.

### Judge

- `isolationRefusesUnsetProjectRoot` in `test-isolation.bats` — sourcing a lib under BATS with `PROJECT_ROOT` unset exits non-zero and prints the lib name
- `isolationAllowsProductionSource` — same lib sources cleanly when `BATS_TEST_FILENAME` is unset
- `isolationFingerprintDetectsStoreWrite` — a planted write to a **fixture** `refs/bugs` fails `assert_gitbug_refs_unchanged`
- Existing bats that source D1 libs still pass after `PROJECT_ROOT` is set in their setup

> These must fail (RED) before the implementation steps begin and pass (GREEN) after.

### Steps

1. Re-audit sourced libraries (`*.sh` under `.claude/scripts/lib/` and
   `.claude/skills/*/scripts/lib/`, plus `*-lib.sh` outside fixtures). Treat D1’s list
   as the minimum.
2. Add `require_test_isolation` and `assert_gitbug_refs_unchanged` to a sourceable
   `.claude/scripts/lib/test-isolation.sh` (libs must not depend on bats `load`
   paths). Optionally re-export from `.claude/scripts/tests/lib/test-utils.bash`.
   The fingerprint hashes a path under `PROJECT_ROOT`, never the live store.
3. Each D1 lib: include-guard stays; immediately after it, call
   `require_test_isolation "<basename>"`. Replace live `git rev-parse --show-toplevel`
   fallbacks used to find the **subject repo under test** with
   `${PROJECT_ROOT:-}` when `BATS_TEST_FILENAME` is set. Production fallback unchanged.
4. Update every bats file that sources those libs to set `PROJECT_ROOT` to the
   fixture root (or an explicit hermetic dir) in `setup`.
5. Add `.claude/scripts/tests/test-isolation.bats` covering refuse, allow, and
   fingerprint (required).
6. Run the affected existing suites (at least
   `gitbug-snapshot.bats`, `plan-store-lock.bats`, wiki-root / wiki-slug bats).
   If `233d31ac` goes fully green as a direct result, close it; otherwise leave it
   and record the residual in the phase commit body.

### Checklist

- [x] `require_test_isolation` lives in a sourceable lib, not only in bats helpers
- [x] `assert_gitbug_refs_unchanged` is implemented and tested
- [x] Every sourced lib from the Phase 1 audit calls the guard
- [x] Affected bats set `PROJECT_ROOT`
- [x] `test-isolation.bats` covers refuse / allow / fingerprint
- [x] `233d31ac` closed only if all seven failures are gone
- [x] Verified by — `test-isolation.bats`
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `/script-review` run on changed `.sh`; Must-fix violations fixed

---

## Phase `phase-2` — [x]

> **Depends on:** phase-1

**Name:** Shared libraries: resolver, yq, diagnostic log

### Goal

Land the three sourceable infrastructure libraries (tool resolver, yq helpers,
diagnostic log + heartbeat) with bats, without requiring a feature consumer.

### Interfaces

- **Consumes:** Phase 1 isolation guard; Homebrew `yq` (mikefarah) when present
- **Produces:** `.claude/scripts/lib/tool-resolver.sh`, `yq-helpers.sh`, `diagnostic-log.sh`; advisory `yq` line in `cli-preflight.sh`

### Prerequisites

Phase 1 checklist all `[x]`.

### Judge

- `resolverPrefersProjectBin` / `resolverPrefersToolPath` / `resolverFallsBackToPath` / `resolverMissingIsOne` in `tool-resolver.bats`
- `yqReadWriteRoundTrip` / `yqRejectsInvalidFile` in `yq-helpers.bats` (skip or fail-closed with a clear skip message if `yq` is absent — do not hit the network)
- `diagDeletesLogOnSuccess` / `diagKeepsLogOnFailure` / `heartbeatStartsAndStops` in `diagnostic-log.bats`

> These must fail (RED) before the implementation steps begin and pass (GREEN) after.

### Steps

1. `tool-resolver.sh`: resolve `./bin/<tool>` relative to `PROJECT_ROOT` or
   `git rev-parse` (production only), then `$TOOL_PATH` via a safe nameref/indirect
   expansion (**no `eval`**), then `command -v`. Idempotent PATH prepend for `./bin`.
   Isolation guard at source.
2. `yq-helpers.sh`: wrap mikefarah `yq` only (`yq --version` must look like
   `mikefarah`). Functions: `yq_read`, `yq_write`, `yq_read_keys`,
   `yq_file_exists_and_valid`. Isolation guard. Fixture YAML only in bats.
3. `diagnostic-log.sh`: `diag_init <label>`, `diag_section`, `diag_capture_var`,
   `diag_mktemp` (RAII), `start_heartbeat` / `stop_heartbeat`. Tee stdout/stderr;
   EXIT trap deletes the log on 0 and prints the path on non-zero. Honor `_DIAG_SKIP`
   for command-substitution tests. Isolation guard.
4. **Required:** add an **advisory** `yq` presence line to `cli-preflight.sh`
   (missing → warning on stderr, exit 0). Do not invent `check-agent-swift-tools.sh`.
   Phase 7 fail-closes this same line.
5. Bats for all three; document SDO headers; stay under 300/50 (split if needed).

### Checklist

- [x] Three libs source-clean under isolation
- [x] No `eval` in the resolver
- [x] `yq-helpers` refuses non-mikefarah `yq` if a binary is present but wrong
- [x] Diagnostic log deleted on 0, preserved on 1
- [x] `cli-preflight.sh` warns (does not fail) when `yq` is missing
- [x] Verified by — `tool-resolver.bats`, `yq-helpers.bats`, `diagnostic-log.bats`
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `/script-review` run on changed `.sh`; Must-fix violations fixed

---

## Phase `phase-3` — [x]

> **Depends on:** phase-2

**Name:** Bash hazard gate and circular markdown links

### Goal

Gate `cmd | while read` (error) and circular `source` (warning), and detect
markdown link cycles without growing `check-doc-links.sh` past 300/50.

### Interfaces

- **Consumes:** `check-doc-links.sh`, `check-bash-length.sh`, `git-commit` Step 7b/10, `script-review`, `markdown-review`
- **Produces:** `check-bash-hazards.sh`; extracted link helpers; cycle DFS; possible `git-commit` cycle pass (D5)

### Prerequisites

Phase 2 checklist all `[x]`.

### Judge

- `hazardsFlagsPipeWhile` / `hazardsAllowsProcessSubstRead` / `hazardsWarnsCircularSource` in `check-bash-hazards.bats`
- `docLinksStillCatchesDangling` — existing dangling/fragment cases stay red/green as today
- `docLinksFlagsTwoNodeCycle` / `docLinksAllowsDag` in the `check-doc-links` bats
- `check-bash-length.sh` on every new/split `.sh` in this phase exits 0

> These must fail (RED) before the implementation steps begin and pass (GREEN) after.

### Steps

1. Author `check-bash-hazards.sh` (staged-file args, or tracked `*.sh` if none).
   Error on `cmd | while read` / `cmd | while IFS= read`. Warn on basename-level
   circular `source` that lacks an include guard. Do not flag `while read` without a pipe.
2. Wire it next to `check-bash-length.sh` in `git-commit` (staged `.sh` only) and
   `script-review` Step 1. Errors block; warnings print and do not block.
3. Split `check-doc-links.sh`: collection + existence/fragment checks + cycle DFS
   as separate sourced files under `.claude/scripts/lib/` (isolation guard). Keep
   the public CLI. Target: no function over 50 lines; file under 300 (`08413db`).
4. Cycle algorithm: DFS with memo of proven-acyclic files; report the cycle path
   (file:line + link text). Honor the same fence/code-span skip rules as today.
5. `markdown-review` always runs cycles. Audit the live tracked `*.md` set. If
   zero cycles: add the cycle pass to `git-commit` Step 10. If any: leave
   commit-gate unchanged, file a `kind:bug` with Owner/Resolution/horizon listing
   the cycle roots.
6. If the split brings `check-doc-links.sh` (and its extracted functions) under
   300/50, close `08413db`; otherwise leave it and say why.

### Checklist

- [x] `check-bash-hazards.sh` wired into `git-commit` + `script-review`
- [x] `check-doc-links` public CLI unchanged for dangling/fragments
- [x] Cycle fixtures green; live-tree policy follows D5
- [x] `08413db` closed or residual explained
- [x] Verified by — `check-bash-hazards.bats` + `check-doc-links` bats
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `/script-review` run on changed `.sh`; Must-fix violations fixed

---

## Phase `phase-4` — [x]

> **Depends on:** phase-3

**Name:** Markdown section- and file-size gate (review-only)

### Goal

Fail `##` / `###` sections longer than 200 lines and files longer than 800 lines
from `markdown-review`, without a commit gate.

### Interfaces

- **Consumes:** `markdown-review` skill
- **Produces:** `.claude/scripts/check-md-structure.sh`

### Prerequisites

Phase 3 checklist all `[x]`.

### Judge

- `mdStructureFlagsOversizedH2` / `mdStructureAllows199LineSection` in `check-md-structure.bats`
- `mdStructureFlagsOversizedFile` / `mdStructureAllows799LineFile` — 801-line fixture fails; 799-line file with short sections passes
- A planted 201-line `##` in a fixture fails even when the file is under 800 lines

> These must fail (RED) before the implementation steps begin and pass (GREEN) after.

### Steps

1. `check-md-structure.sh`: scan given `.md` files (or tracked `*.md` if none).
   Measure lines from a `##`/`###` heading to the next heading of equal or higher
   rank. Fail if `> ${MAX_MD_SECTION_LINES:-200}`. Also fail if the file has more
   than `${MAX_MD_FILE_LINES:-800}` lines.
2. Skip fenced code only if a fence would otherwise split a heading (do not skip
   the body — long code in a section still counts; that is the point).
3. Invoke from `markdown-review` after the existing linters. Do **not** add to
   `git-commit`.
4. Run once against the live tree. If current `CLAUDE.md` / plan / wiki files
   exceed 200-line sections or 800-line files, either split those documents in
   this phase **or** file tracked `kind:bug` entries. Do not raise the defaults
   without a Decision Log amendment.

### Checklist

- [x] Default 200 section / 800 file; overridable via `MAX_MD_SECTION_LINES` / `MAX_MD_FILE_LINES`
- [x] `markdown-review` invokes it; `git-commit` does not
- [x] Live-tree offenders split or filed
- [x] Verified by — `check-md-structure.bats`
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `/script-review` run on changed `.sh`; Must-fix violations fixed

---

## Phase `phase-5` — [x]

> **Depends on:** phase-4

**Name:** Build and test helpers

### Goal

Give headless/Grok agents structured test-log totals, MacroTesting discovery
without file mutation, and a stubbable scheme list.

### Interfaces

- **Consumes:** `xcode-build-expert`; coding-standards MacroTesting §10.5; Phase 2 resolver
- **Produces:** `.claude/scripts/parse-test-log.sh`; `coding-standards/scripts/discover-macro-recording.sh`; `xcode-build-expert/scripts/list-schemes.sh`

### Prerequisites

Phase 4 checklist all `[x]`.

### Judge

- `parseOldXcodeSummary` / `parseNewXcodeCaseLine` / `parseSwiftTestSummary` / `parseIgnoresNoise` in `parse-test-log.bats`
- `discoverPrintsEnvAndTarget` / `discoverDoesNotWriteFiles` in `discover-macro-recording.bats`
- `listSchemesParsesStubbedList` / `listSchemesEmptyIsOne` in `list-schemes.bats`

> These must fail (RED) before the implementation steps begin and pass (GREEN) after.

### Steps

1. `parse-test-log.sh`: read a log file or stdin. Emit KEY=value
   (`TESTS_TOTAL`, `TESTS_PASSED`, `TESTS_FAILED`, `TESTS_SKIPPED`, `FORMAT=old-xcode|new-xcode|swift-test|unknown`).
   Recognize at least: legacy `Executed N tests, with K failures`; new
   `Test case '…' passed/failed on '…'`; `swift test` `✔`/`✘` / `Test run started`
   suite totals if present. Ignore xcpretty chrome. Exit 0 on parse, 1 on I/O.
2. `discover-macro-recording.sh`: given `--file` / `--suite` / `--test` / `--target`,
   print `MACRO_TESTING_RECORD=…` and the suggested `swift test` / MCP invocation.
   Refuse to edit any `.swift` file. Point at §10.5 in the header.
3. `list-schemes.sh`: run `xcodebuild -list` (or a `XCODEBUILD` override for tests).
   Print scheme names, one per line. Do not pick a default. Isolation + resolver.
4. Update `xcode-build-expert` and `coding-standards` references to name the
   scripts (full prose can wait for Phase 7 if the headers are enough to call).

### Checklist

- [x] Golden-line bats only — no live `xcodebuild` / `simctl` in unit tests
- [x] Discovery script writes nothing under the fixture
- [x] Scheme parser does not invent a “first scheme” default
- [x] Verified by — the three bats named in Judge
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `/script-review` run on changed `.sh`; Must-fix violations fixed

---

## Phase `phase-6` — [x]

> **Depends on:** phase-5

**Name:** Plan-structure preflight, STOP codes, store-health

### Goal

Add a cheap plan-structure grep gate, typed STOP codes for triage, and broader
hermetic store-health checks.

### Interfaces

- **Consumes:** `plan-review`, `plan-create` template headings, `plan-stop-triage.sh`, `plan-implement` JS/Rhai, `plan-bug-verify.sh`
- **Produces:** `check-plan-structure.sh`; `plan-stop-triage.sh --code` and `STOP_CODE=`; `plan-bug-verify.sh` subcommands `tool`, `snapshot`, `lock`, `leftover-open`; STOP table in `issue-triage/references/stop-protocol.md`

### Prerequisites

Phase 5 checklist all `[x]`.

### Judge

- `planStructureFlagsMissingJudge` / `planStructureFlagsMissingRelease` / `planStructureAllowsCompletePhase` in `check-plan-structure.bats`
- `stopTriageAcceptsCode` / `stopTriageSignatureIncludesCode` / `stopTriageClassStillWorks` in `plan-stop-triage.bats`
- `verifyToolPresent` / `verifyLeftoverOpenAfterMerge` / `verifyLandedImpliesClosedStillDefault` in `plan-bug-verify.bats` (hermetic fixture store only)

> These must fail (RED) before the implementation steps begin and pass (GREEN) after.

### Steps

1. `check-plan-structure.sh <plan.md>`: require header `Release:` line; at least
   one `### Judge` in every non-exempt phase (0 / Exports / Commit & Tag, or a
   `> Judge: exempt —` note); a non-empty checklist (`- [ ]` / `- [x]`) per
   implementation phase. Exit 1 with one finding per miss. Wire as
   `plan-review` Step 0 (before dimension fan-out) and as a `plan-create`
   write-checklist hint.
2. `plan-stop-triage.sh`: add optional `--code entry|impl|verify|accept|abort`.
   When present, include it in the signature and printed `STOP_CODE=`. Keep
   `--class` mapping. Update JS + Rhai `plan-implement` STOP handoff to print
   `STOP_CODE=` when the stage is known; if unknown, omit (do not invent).
3. `plan-bug-verify.sh` subcommands (keep `landed-implies-closed` as default
   when invoked that way):
   - `tool` — `git bug` on PATH, version printable
   - `snapshot` — snapshot helper readable (no live enumerate if fixture says so)
   - `lock` — lock file / helper sourceable
   - `leftover-open` — given a fixture “merged” label set, fail on open
     `kind:plan` that should be closed
   Split the file if 300/50 would break. Hermetic bats only (`PROJECT_ROOT`
   fixture). Do not take the live store lock.
4. Document the STOP table (D6) in `issue-triage/references/stop-protocol.md`
   as an additive section; do not replace the existing Workflow halt protocol.

### Checklist

- [x] `plan-review` runs structure preflight before agents
- [x] Existing `--class` triage tests still pass
- [x] Store-health bats never touch live `refs/bugs`
- [x] Verified by — the bats named in Judge
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `/script-review` run on changed `.sh`; Must-fix violations fixed
- [x] `js-syntax-gate.sh` + `/workflow-review` (and Rhai parity) on changed `plan-implement` workflows — mandatory in this phase

---

## Phase `phase-7` — [x]

> **Depends on:** phase-6

**Name:** Exports, Docs, CHANGELOG

### Goal

Point existing skills and first-time setup at the new scripts; record the
CHANGELOG; regenerate the executable index.

### Prerequisites

Phase 6 checklist all `[x]`.

> Judge: exempt — documentation and export phase.

### Steps

1. No new public Swift symbols. Skip DocC comments and Vision.md. Do **not** skip
   the CHANGELOG “Evolution series — overall progress” table — add a row for this
   plan (patch / in-progress → complete at land).
2. Update skills (name the script, do not paste procedures):
   - `coding-standards` — isolation convention, hazards, MacroTesting discovery, `yq` via helper
   - `script-review` — `check-bash-hazards.sh`
   - `markdown-review` — cycles + `check-md-structure.sh`
   - `plan-review` / `plan-create` — structure preflight
   - `xcode-build-expert` — `list-schemes.sh`, `parse-test-log.sh`
   - `git-commit` — hazards; cycles only if D5 promoted them
   - `plan-implement` — `STOP_CODE=`
3. CLAUDE.md / AGENTS.md first-time brew list: add `yq`. Keep the two files in
   sync (`check-agents-claude-sync.sh`). Flip the Phase 2 `cli-preflight.sh` `yq`
   line from advisory to fail-closed. Remove any stale skill references this plan
   introduced or rendered obsolete.
4. `/context-review` on changed skill descriptions / CLAUDE.md; fix Must-fix.
5. `build-executable-index.sh` so INDEX lists every new approved executable.
6. CHANGELOG Unreleased: verify an entry exists for every completed phase (1–6)
   and backfill any missing ones; then add this docs-phase entry.
7. Do not stage `plans/INDEX.md`.

### Checklist

- [x] No new skill directory
- [x] DocC comments N/A — no new public Swift symbols
- [x] CLAUDE.md API overview table N/A — no product API change
- [x] Stale skill references removed from CLAUDE.md (or confirmed none)
- [x] CHANGELOG “Evolution series — overall progress” row added for this plan
- [x] CLAUDE.md and AGENTS.md both list `yq`; sync script clean
- [x] `cli-preflight.sh` `yq` line fail-closed
- [x] `.claude/scripts/INDEX.md` regenerated
- [x] CHANGELOG Unreleased verified for phases 1–6 and backfilled; docs-phase entry added
- [x] `/context-review` Must-fix resolved
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] Swift `code-review` N/A — no product Swift. `/markdown-review` + `/script-review` run on changed files; Must-fix fixed

---

## Phase `phase-8` — [x]

> **Depends on:** phase-7

**Name:** Commit & Tag

### Goal

Create the plan-final commit on the feature branch. The annotated release tag is
not created here — it is computed at land from the header `Release:` kind and
origin's max tag.

### Prerequisites

Phase 7 checklist all `[x]`.

> Judge: exempt — commit-and-tag phase has no testable unit.

### Steps

1. `git status` — confirm working tree is clean (or only intentional final files).
2. Stage any files not yet committed (never `plans/INDEX.md`).
3. Commit with message naming the plan **label**, not an invented version:

   ```text
   Plan 2026-08-13-portable-aiprompts-harness-mechanisms · Phase 8 — Commit & Tag

   Isolation, hazards, cycles, diagnostics, test-log parse, MacroTesting
   discovery, scheme list, tool resolver, plan-structure preflight, STOP codes,
   store-health, section- and file-size review gate, and a helper-only yq library.
   Release kind: patch (concrete version assigned at land)
   ```

4. Do **not** run `git tag -a` on the feature branch. Land path /
   `plan-tag-on-merge` stamps the version on the master merge commit and fills
   `> **Landed:** X.Y.Z`.

### Checklist

- [x] Working tree clean after final commit
- [x] Commit message names plan label and release kind
- [x] No release annotated tag created on this branch
- [x] Header still has `> **Release:** patch` and `> **Landed:** _assigned at land_`

---

## Open Questions

None — Group A–G, the three lock questions, and the 800-line file cap are recorded
as D1–D10.
