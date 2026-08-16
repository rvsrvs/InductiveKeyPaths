# Scripts Coding Standards

## Purpose

`01-ScriptDevelopment.md` defines the coding standards for shell scripts in a Swift project. These standards ensure
that the scripts directory remains organized, maintainable, and free of temporary or experimental scripts that
clutter the codebase.

## Table of Contents

- 5.1. [Script Organization Principles](#51-script-organization-principles)
- 5.2. [Script Categorization](#52-script-categorization)
- 5.3. [Function Precedence Over New Scripts](#53-function-precedence-over-new-scripts)
- 5.4. [One-Time Use Script Removal](#54-one-time-use-script-removal)
- 5.5. [Script Consolidation Guidelines](#55-script-consolidation-guidelines)
- 5.6. [Documentation Requirements](#56-documentation-requirements)
- 5.7. [Testing Requirements](#57-testing-requirements)
- 5.8. [PR Preparation Requirements](#58-pr-preparation-requirements)
- 5.11. [Script and Function Length Limits](#511-script-and-function-length-limits)

---

## 5.1. Script Organization Principles

### 5.1.1 Script Hierarchy

All scripts MUST be categorized into one of three levels:

1. **Top-Level Scripts**: Called directly by AI prompts or referenced in user-facing documentation
2. **Lower-Level Scripts**: Called by other scripts and serve a specific purpose within a workflow
3. **Utility Libraries**: Sourced by multiple scripts to provide shared functionality

The comments at the top of the script must designate the category.

### 5.1.2 Single Responsibility Principle

Each script MUST have a single, well-defined purpose. Scripts should not combine multiple unrelated operations.

✅ **ALLOWED:**

```bash
#!/usr/bin/env bash
# … bash-5 guard preamble, verbatim (§5.1.5.1) …
# Script builds and runs all tests with coverage
source "$(dirname "$0")/error-handling-utils.sh"
# ... test execution logic ...
```

❌ **PROHIBITED:**

```bash
#!/usr/bin/env bash
# … bash-5 guard preamble, verbatim (§5.1.5.1) …
# Script builds, tests, generates docs, and deploys (too many responsibilities)
# ... multiple unrelated operations ...
```

### 5.1.3 Clear Boundaries

Scripts that are ONLY called by one other script SHOULD be incorporated as functions within the calling script, NOT
maintained as separate files.

### 5.1.4 Bash-Only Mechanism-Scripting Mandate

Every deterministic mechanism script — under any skill's `scripts/` directory or under
`.claude/scripts/` — MUST be a bash `.sh` file. No Python, Node, Ruby, or other scripting
language is permitted for mechanism. The Workflow tool's orchestration `.js` files are the sole
exception: they are the Workflow tool's own surface, not mechanism scripts, and remain `.js`.
See [`../workflow/01-WorkflowRouteDiscipline.md`](../workflow/01-WorkflowRouteDiscipline.md) for
the route-discipline vocabulary this mandate supports.

### 5.1.5 Scripting-Language Policy (bash-5 standard, deterministically enforced)

**Hard rule.** One policy, four facets, applied to every script and ad-hoc command:

1. **bash-5 only — never zsh, never stock macOS bash 3.2.** Every shell script MUST start with
   `#!/usr/bin/env bash` **and carry the bash-5 guard preamble before any other executable line**
   (§5.1.5.1). The shebang alone is not enough: a hook or MCP server can run with a reduced
   `PATH` that has no `/opt/homebrew/bin` on it, and Apple's `/bin/bash` is 3.2. The preamble
   re-execs under whatever bash 5 it can find — `PATH` first, then both Homebrew prefixes — and
   exits **78** if there is none, so the version is *asserted at runtime* rather than inferred
   from an interpreter path. Invoke scripts as `./script.sh` (the shebang plus the guard does the
   rest) or `/opt/homebrew/bin/bash path/to/script.sh`. **Forbidden:** zsh (including using the
   agent tool’s default shell as the execution environment for project logic), stock `/bin/bash`
   (3.2), bare `bash` (PATH may resolve to 3.2), and any assumption that the agent `Bash` /
   `run_terminal_command` tool is bash 5. The agent shell often **starts** in zsh — treat it as an
   untrusted launcher and re-enter brew bash 5 immediately (`/opt/homebrew/bin/bash -c '…'` or a
   checked-in script).
2. **No bash-5-only builtins in the raw agent tool shell.** `mapfile` / `readarray` (and other
   bash-5-only features) MUST run under `/opt/homebrew/bin/bash`, never inline in the raw tool
   shell. In zsh, `mapfile` is missing and can yield a silent empty array; expanding it then
   runs unscoped destructive commands.
3. **JavaScript is harness-only.** A `.js` file is permitted only under `.claude/workflows/`
   (Workflow-tool harness code); any other `.js` is prohibited — see
   [`../workflow/01-WorkflowRouteDiscipline.md`](../workflow/01-WorkflowRouteDiscipline.md)
   § JavaScript Is Harness-Only.
4. **No other interpreters.** Python, Perl, and other interpreters are not used for scripting
   or ad-hoc terminal commands.

#### 5.1.5.1 The bash-5 guard preamble

This block is the *only* accepted form. It goes after the shebang and after the `# when:` header
comment block, and before every other executable line — `set -euo pipefail` included:

```bash
#!/usr/bin/env bash
# when: …
# usage: …
# approved: yes
# Re-exec under bash 5+ if PATH resolved an older bash (hooks/MCP can carry a stripped PATH).
if ((BASH_VERSINFO[0] < 5)); then
    # shellcheck disable=SC2016  # ${BASH_VERSINFO[0]} expands in the probed shell, not here.
    for _b in $(command -v -a bash 2>/dev/null) /opt/homebrew/bin/bash /usr/local/bin/bash; do
        [ -x "$_b" ] || continue
        _v=$("$_b" -c 'echo ${BASH_VERSINFO[0]}' 2>/dev/null) || continue
        [ "${_v:-0}" -ge 5 ] && exec "$_b" "$0" "$@"
    done
    echo "requires bash 5+ (found $BASH_VERSION; none on PATH or either Homebrew prefix)" >&2
    exit 78
fi
set -euo pipefail
```

Three properties are load-bearing, and the gate checks all three:

- **The `exec` forwards `"$@"`.** Drop it and every script silently loses its arguments on the
  re-exec path — a quiet failure replacing a loud one.
- **The preamble is itself bash-3.2-parseable and comes before any other executable line.** It
  runs under 3.2 for the few milliseconds before the `exec`, so it uses no `declare -A`, no
  `${x,,}` — and bash reads the file in blocks, so bash-5-only *syntax* appearing earlier could be
  parsed before control reaches the guard.
- **It is copied verbatim.** The gate compares the block character for character; an
  "improvement" to it is a policy violation, because the invariant is that every line after the
  guard runs under bash 5 or the script does not run at all.

This policy is enforced deterministically by:

- `.claude/scripts/check-scripting-language-policy.sh` — commit-gate shebang + guard-preamble /
  file-set check (`git-commit` non-Swift gate Step 6b)
- `.claude/hooks/block-scripting-language-policy.sh` — `PreToolUse` deny for non-harness `.js`,
  `python`/`perl`, bare `bash`, `/bin/bash`, `zsh`, and unwrapped `mapfile`/`readarray`

If a task genuinely requires an interpreter beyond this policy, request a `governance/` exception
rather than working around the guard.

---

## 5.1.6 Script Portability and Resource Resolution (Bucket 2 + Shared Script Rules)

**Hard rule — see canonical rulebook:** `skill-creator/references/resource-resolution.md`.
This section names the two script-specific rules; all bucket definitions live in the rulebook.

### Bundled scripts (Bucket 2) — BASH_SOURCE self-location

Every `.sh` file bundled inside `<skill>/scripts/` must locate its own directory with
`BASH_SOURCE`, never with `git rev-parse --show-toplevel`:

```bash
#!/usr/bin/env bash
# … bash-5 guard preamble, verbatim (§5.1.5.1) …
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# reach a sibling script:
source "${SCRIPT_DIR}/util.sh"
# reach the skill's own references/:
SKILL_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
```

**Prohibited pattern:**

```bash
REPO=$(git rev-parse --show-toplevel)
source "${REPO}/.claude/skills/<name>/scripts/util.sh"   # ← anti-pattern: own resource via toplevel
```

`${BASH_SOURCE[0]}` resolves to the script's own path regardless of working directory or
repository location. It is portable across every project that bundles the skill; the `git
rev-parse` form resolves to the *consuming* project's root and silently misfires at user scope.

**Note:** `${CLAUDE_SKILL_DIR}` is a harness-side substitution in skill markdown (`SKILL.md`
body and `allowed-tools`); it is **not** exported into the shell environment when a `.sh` runs.
Its presence inside a `.sh` file is always a bug — use `BASH_SOURCE` instead.

### Shared scripts (Bucket 4) — portability declaration

A script in `.claude/scripts/` (the shared directory) is classified independently by
`check-portability.sh`. If it is intended to be portable:

1. Declare `# portability: any` as the first comment line after the shebang.
2. Locate *its own* peer scripts with `BASH_SOURCE` (Bucket 2 rule above).
3. Do **not** use `git rev-parse --show-toplevel` to locate `.claude/scripts/` resources.

A shared script that declares `# portability: any` but uses the anti-pattern is a
**Must-fix contradiction** — the classifier (`check-portability.sh`) will exit non-zero.

---

## 5.2. Script Categorization

### 5.2.1 Classification Requirements

Before creating any new script, determine its classification:

**Top-Level (User-Facing) Scripts:**

- Referenced in project skills and agent docs
- Referenced in `scripts/README.md` as main entry points
- Called directly by development workflows
- Example: `build.sh`, `test.sh`, `prepare-pr.sh`

**Lower-Level (Internal) Scripts:**

- Called by other scripts only
- Not referenced in skills or agent docs or main documentation
- Candidates for consolidation into functions
- Should be eliminated if only called from one script

**Utility Libraries:**

- Sourced by `source` statements in multiple scripts
- Provide shared functionality
- Must remain as standalone files to avoid duplication
- Example: `error-handling-utils.sh`, `git-utils.sh`

### 5.2.2 Documentation Requirements

All scripts MUST be documented in one of these places:

- Top-level scripts: Documented in `scripts/README.md` or skills or agent docs
- Lower-level scripts: Documented in comments within the calling script
- Utility libraries: Documented with detailed comment headers

---

## 5.3. Function Precedence Over New Scripts

### 5.3.1 Primary Rule

**NEW FUNCTIONALITY MUST BE IMPLEMENTED AS A FUNCTION WITHIN AN EXISTING SCRIPT UNTIL IT IS NEEDED BY ANOTHER SCRIPT.**

When adding new functionality, the default approach MUST be:

1. Add a function to an existing appropriate script
2. Only create a new script if the functionality is needed by TWO OR MORE different scripts

### 5.3.2 Decision Tree

```text
Need to add new functionality?
  ↓
Can it be added as a function in an existing script?
  ├─ YES → Add function to existing script
  │         ✅ DONE
  │
  └─ NO → Is the functionality needed by 2+ different scripts?
           ├─ YES → Create new utility script
           │         ✅ ALLOWED
           │
           └─ NO → Still add to existing script as function
                    ⚠️ Do NOT create a new script
```

### 5.3.3 Function Naming Standards

Functions should be descriptive and indicate their purpose:

✅ **ALLOWED:**

```bash
# Function names follow snake_case, are descriptive
generate_coverage_json() {
    # Generates coverage data in JSON format
    # ...
}

update_readme_badge() {
    # Updates coverage badge in README.md
    # ...
}
```

❌ **PROHIBITED:**

```bash
# Too generic or unclear
do_stuff() {
    # ...
}

helper() {
    # ...
}
```

### 5.3.4 Function Placement

Functions within scripts should be:

- Grouped logically (all coverage functions together, all distribution functions together)
- Place before main script logic or use sourced utility files
- Documented with clear comments explaining purpose and parameters

---

## 5.4. One-Time Use Script Removal

### 5.4.1 Strict Requirement

**ALL ONE-TIME USE SCRIPTS MUST BE REMOVED BEFORE CREATING A PULL REQUEST.**

This is a **MANDATORY** requirement. Scripts created for:

- One-time migrations
- Experimental features that didn't pan out
- Temporary development tasks
- Testing specific workflows

MUST be deleted before submitting a PR.

### 5.4.2 What Qualifies as "One-Time Use"

A script is considered one-time use if it:

- Was created to test a hypothesis or feature
- Serves a migration or setup purpose that's already complete
- Is experimental and not part of the regular workflow
- Is a test script that duplicates functionality in other test scripts

✅ **EXAMPLES OF REMOVALS:**

- `auto-update-plan-status.sh` - Experimental monitoring, not used
- `test-plan-workflow-simple.sh` - Redundant with other test scripts
- `detect-plan-completion.sh` - Superseded by manual workflow
- `plan-commit-metadata.sh` - Duplicates existing functionality
- `prepare-pr-merge.sh` - Not needed for squash merges

❌ **NOT REMOVAL TARGETS:**

- Scripts actively used in AI prompts
- Scripts documented in `scripts/README.md`
- Test scripts that provide unique validation
- Utility scripts sourced by multiple other scripts

### 5.4.3 Removal Checklist

Before removing a script:

- [ ] Verify the script is not called by any other script
- [ ] Verify the script is not referenced in skills or agent docs
- [ ] Verify the script is not documented in `scripts/README.md`
- [ ] Confirm functionality is available elsewhere or no longer needed
- [ ] Remove the script file
- [ ] Update any dependent files that reference the script
- [ ] Update documentation if necessary

### 5.4.4 Handling Dependencies

If removing a script breaks other scripts:

1. If the functionality is still needed: convert to a function within the calling script
2. If the functionality is no longer needed: remove the references in dependent files
3. If the functionality was experimental: remove both the script and its references

---

## 5.5. Script Consolidation Guidelines

### 5.5.1 When to Consolidate

Lower-level scripts should be consolidated into their calling scripts when:

- The script is called from **exactly ONE** other script
- The script has a clear, single responsibility
- Consolidation would simplify the scripts directory
- The functionality is not needed elsewhere

### 5.5.2 Consolidation Process

1. **Read and understand** the lower-level script's functionality
2. **Analyze dependencies** to ensure no other scripts call it
3. **Convert to function** with descriptive name
4. **Integrate function** into calling script
5. **Test thoroughly** to ensure functionality is preserved
6. **Remove standalone script** file
7. **Update documentation** to reflect the new organization

### 5.5.3 What NOT to Consolidate

Scripts that MUST remain standalone:

- Called from 2+ different scripts
- Used as utility libraries (sourced by multiple scripts)
- Referenced in skills or agent docs or user-facing documentation
- Core infrastructure scripts (build, test, lint)

✅ **EXAMPLES OF PRESERVED SCRIPTS:**

- `link-plan-in-readme.sh` - Called by 15+ different scripts
- `error-handling-utils.sh` - Sourced by multiple scripts
- `git-utils.sh` - Both top-level AND sourced by others
- `run-swiftlint.sh` - Referenced in skills or agent docs

---

## 5.6. Documentation Requirements

### 5.6.1 Inline Documentation

All scripts MUST include:

- Header comment explaining the script's purpose
- Function-level documentation for each function
- Clear parameter documentation for functions
- Example usage comments where helpful

✅ **ALLOWED:**

```bash
#!/usr/bin/env bash
# … bash-5 guard preamble, verbatim (§5.1.5.1) …
#
# Script: run-coverage.sh
# Purpose: Orchestrates the complete code coverage workflow
# Usage: skills or agent docs/Roles/Tester/scripts/run-coverage.sh
# Dependencies: generate-coverage.sh, update-coverage-badge.sh
#

source "$(dirname "$0")/error-handling-utils.sh"

# Generates coverage data in JSON format
# Outputs to .coverage/coverage.json
generate_coverage_json() {
    # ...
}
```

### 5.6.2 README Documentation

All top-level scripts MUST be documented in `scripts/README.md`:

- What the script does
- When to use it
- Command-line usage
- Dependencies or requirements
- Example outputs

### 5.6.3 skills or agent docs Documentation

Scripts referenced in project skills and agent docs MUST:

- Have clear, unambiguous names
- Be listed in the skills or agent docs where they're used
- Have usage documented in the skills or agent docs

---

## 5.7. Testing Requirements

### 5.7.1 Script Functionality Testing

**MANDATORY REQUIREMENT:** Every script MUST have a test script created at the same time as the script itself. A script
cannot be committed without its corresponding test script.

**Test Script Requirements:**

- Test script MUST be in `tests/` subdirectory underneath the directory containing the production script
- Test script MUST be created BEFORE committing the production script
- Test script MUST prove the script performs as promised
- Test script and production script are committed together in the same commit

All scripts MUST be tested after any changes:

- Verify script executes successfully
- Verify all expected outputs are created
- Verify exit codes are correct
- Verify error handling works as expected
- Verify cleanup happens when appropriate
- **CRITICAL:** Verify test script exists and tests all functionality

### 5.7.2 Consolidation Testing

When consolidating scripts into functions:

- Run the calling script with full integration
- Verify all functionality from the original script is preserved
- Test error cases and edge conditions
- Verify all file outputs match expected results
- Confirm no warnings or errors in output

✅ **TESTING CHECKLIST:**

```bash
# Comprehensive testing example from SimplifyScriptsPlan
- [x] Test 6a: Run script from project root
- [x] Test 6b: Verify expected outputs created
- [x] Test 6c: Verify file contents match expectations
- [x] Test 6d: Verify exit codes
- [x] Test 6e: Verify error handling
- [x] Test 6f: Verify no warnings in output
```

### 5.7.3 Integration Testing

Test entire workflows, not just individual scripts:

- Test complete workflows end-to-end
- Verify dependencies between scripts
- Test error propagation through workflows
- Verify cleanup of intermediate artifacts

---

## 5.8. PR Preparation Requirements

### 5.8.1 Mandatory Script Cleanup

**Before creating any pull request:**

1. **Remove all one-time use scripts** from the scripts directory
2. **Remove all experimental/obsolete scripts** that are no longer used
3. **Verify no standalone scripts** that should have been consolidated remain
4. **Update all references** in dependent scripts or documentation
5. **Test all remaining scripts** to ensure nothing is broken

### 5.8.2 PR Preparation Checklist

When preparing a PR involving scripts:

- [ ] All one-time use scripts removed
- [ ] All obsolete scripts removed
- [ ] All references to removed scripts updated
- [ ] Scripts directory count verified (comparing before/after)
- [ ] All top-level scripts tested and working
- [ ] Scripts/README.md updated if scripts were added/removed
- [ ] skills or agent docs updated if scripts were referenced
- [ ] No broken references remain

### 5.8.3 Script Inventory

Before and after major changes:

- Maintain a count of scripts in the directory
- Document which scripts were removed
- Document which scripts were consolidated
- Update `scripts/README.md` with accurate counts

**Example from SimplifyScriptsPlan:**

- Before: 54 scripts
- After: 38 active scripts
- Removed: 15 temporary/experimental scripts + 1 service file

### 5.8.4 Git Status Verification

Before PR submission:

```bash
# Verify scripts directory only contains committed scripts
git status scripts/

# Should show:
# - Modified scripts (expected)
# - No untracked temporary scripts
# - No deleted scripts that should have been staged
```

---

## 5.9. Best Practices Summary

### 5.9.1 Golden Rules

1. **Function first**: Add functions to existing scripts before creating new ones
2. **Consolidate when possible**: Merge lower-level scripts into their callers
3. **Remove one-time use scripts**: Clean up experimental scripts before PR
4. **Document everything**: Comment your code, update README, update skills or agent docs
5. **Test thoroughly**: Verify all changes work end-to-end

### 5.9.2 Red Flags

Watch for these anti-patterns:

❌ Creating a new script when a function would suffice ❌ One-time use scripts remaining in the directory ❌ Scripts called
from only one location (should be functions) ❌ Undocumented scripts or functions ❌ Untested scripts in PRs ❌ Broken
references to deleted scripts

### 5.9.3 Success Metrics

A well-organized scripts directory:

- Contains only actively-used scripts
- Has clear organization (top-level, utilities)
- Contains no one-time use scripts
- Is fully documented
- All scripts are tested and working
- No broken references exist

---

## 5.10. Enforcement

### 5.10.1 During Development

These standards must be followed during all development:

- New scripts require justification (why not a function?)
- One-time use scripts MUST be removed before PR
- All changes require testing
- All changes require documentation updates

### 5.10.2 PR Review

PRs will be checked for:

- Presence of one-time use scripts
- Scripts that should have been consolidated
- Missing documentation
- Broken references
- Untested changes

### 5.10.3 Continuous Improvement

Regular maintenance:

- Periodic audit of scripts directory
- Remove obsolete or unused scripts
- Consolidate opportunities
- Update documentation

---

## 5.11. Script and Function Length Limits

**Hard rule.** Every shell script (skill-local `scripts/*.sh`, shared `.claude/scripts/*.sh`,
and tracked `*.bash` test libraries) MUST stay within:

- **300 lines** per file (`wc -l`)
- **50 lines** per function (declaration through matching close, brace-depth counted)

Override for a one-off audit only, never as a standing exception:

- `MAX_FILE_LINES` — default `300`
- `MAX_FUNC_LINES` — default `50`

There is **no grandfathering**. A file or function already over the cap is still a
violation the first time it is staged. Split an oversized file into a driver plus
`lib/` helpers, or decompose the oversized function.

Mechanical enforcement:

- `.claude/scripts/check-bash-length.sh` — args-optional checker (explicit files, or
  tracked `*.sh` and `*.bash` with no args)
- `git-commit` Step 7b — always-on over the staged `.sh` and `*.bash` subset (skipped when empty)
- `script-review` Step 1 — Must-fix per reviewed file

A heredoc body with unbalanced literal `{`/`}` can fool the brace-depth counter. Route
a real false positive through the `governance/` exception process.

---

---

**Applies To:** All shell scripts in the project's `scripts/` directory
