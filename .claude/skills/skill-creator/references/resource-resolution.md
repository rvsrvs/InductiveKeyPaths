# Resource Resolution Rulebook

**Single canonical source.** Every skill, workflow, and script in `.claude/` must cite
`skill-creator/references/resource-resolution.md` for resolution rules rather than restating
them. No other file in this repository contains an authoritative description of the five
resolution buckets, the derived-scope algorithm, or the declared-contract semantics.

**Cross-reference example (dogfood).** A script bundled in `skill-creator` references a sibling
resource via:

```bash
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# sibling in the same scripts/ directory:
source "${SCRIPT_DIR}/util.sh"
# reference doc in the same skill:
cat "${SCRIPT_DIR}/../references/resource-resolution.md"
```

That pattern — `${BASH_SOURCE[0]}` to locate the script itself, then `../` to reach peer
directories — is the rulebook's own mechanism, applied here as its first dogfood example.

---

## The Five Resolution Buckets

Every `.claude/` artifact resolves resources in exactly one of five ways. Picking the wrong
bucket is the root cause of the portability anti-pattern.

### Bucket 1 — Own Markdown / `allowed-tools` (Skill)

**Artifact kind:** Skill `SKILL.md` body text and `allowed-tools` frontmatter entries.

**Correct mechanism:** `${CLAUDE_SKILL_DIR}/…`

The harness substitutes `${CLAUDE_SKILL_DIR}` with the absolute path of the directory containing
`SKILL.md` before passing the body to the model. Use it to reference bundled scripts and
references:

```text
allowed-tools:
  - Bash(${CLAUDE_SKILL_DIR}/scripts/foo.sh)
```

```markdown
See `${CLAUDE_SKILL_DIR}/references/bar.md` for details.
```

**Anti-pattern (must not appear in portable skills):**

```text
$(git rev-parse --show-toplevel)/.claude/skills/<name>/scripts/foo.sh
```

This resolves to the _consuming_ project's toplevel, not the skill's own directory, breaking
every user-scope install and cross-repo invocation.

### Bucket 2 — Own Script (Bundled)

**Artifact kind:** A `.sh` file under `<skill>/scripts/` or any bundled shell script.

**Correct mechanism:** `BASH_SOURCE` self-location.

```bash
#!/usr/bin/env bash
# … bash-5 guard preamble, verbatim (coding-standards → bash/01-ScriptDevelopment.md §5.1.5.1) …
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# reach a sibling script:
source "${SCRIPT_DIR}/util.sh"
# reach the skill's own references/:
SKILL_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
cat "${SKILL_DIR}/references/resource-resolution.md"
```

`${BASH_SOURCE[0]}` always resolves to the script's own path regardless of the calling
working directory or where the repository is checked out. It is portable across every project
that bundles the skill.

**Anti-pattern:**

```bash
REPO=$(git rev-parse --show-toplevel)
source "${REPO}/.claude/skills/<name>/scripts/util.sh"
```

### Bucket 3 — Sibling Skill (Co-located)

**Artifact kind:** A skill or script that depends on a _different_ skill in the same `.claude/`
installation.

**Correct mechanism — skill markdown:** `harness exec <script>`. It resolves the script to the
pack that owns it through four arms ($HARNESS_DEV_ROOT, the enclosing worktree, the installed
pack set, then a failure naming the owning pack), so the same call site works in the working
tree, in a `@skills-dir` pack, and in the plugin cache:

```text
harness exec foo.sh <args>
```

Do **not** use `${CLAUDE_PLUGIN_ROOT}` for this. It expands to the _calling_ pack's cache
directory and is unset until the pack is installed as a plugin; the only artifact that may use
it is `hooks/hooks.json`, which exists only once a pack is a plugin.

A library that is _sourced_ rather than run takes the path-only form:

```bash
source "$(harness exec --path lib/wiki-root.sh)"
```

**Correct mechanism — bundled script:** navigate from `${SCRIPT_DIR}/..` up one level, then
descend into the sibling (`${CLAUDE_SKILL_DIR}` is a markdown-only substitution and must never
appear inside a `.sh`):

```bash
SIBLING_DIR="$(cd "${SCRIPT_DIR}/../../<other-skill>/scripts" && pwd)"
"${SIBLING_DIR}/foo.sh"
```

**Co-location requirement:** A skill that references a sibling skill at a relative path requires
both to be installed side-by-side in the same parent directory. This co-location requirement must
be stated in the skill's Additional Resources or Prerequisites section. A `portable: true`-declared
skill may depend only on siblings that are also `portable: true`; the classifier enforces this as
a transitive-closure edge.

**Anti-pattern:**

```text
$(git rev-parse --show-toplevel)/.claude/skills/<other-skill>/scripts/foo.sh
```

### Bucket 4 — Shared Infrastructure Script

**Artifact kind:** A skill or workflow that calls a script from `.claude/scripts/` (the shared
scripts directory), not from its own bundled `scripts/`.

**Correct mechanism:** `harness exec <script>` — the same command as Bucket 3, for the same
reason. It is the one form that resolves a script the caller does not own, whether the callee is
still in `.claude/scripts/` in the working tree or has been extracted into an installed pack:

```bash
harness exec detect-agent-harness.sh
```

A **workflow** does not run `harness exec` itself: it receives an absolute `scriptPath` in
`args` from the invoking skill, which resolves it (see the Workflow `args` Variant below).

Bucket 4 rule: the portability of a chain is the minimum of all its links — a caller reaching
`.claude/scripts/foo.sh` through `harness exec` is portable only if `foo.sh` itself declares
`# portability: any`.

**Anti-pattern:**

```bash
REPO=$(git rev-parse --show-toplevel)
"${REPO}/.claude/scripts/detect-agent-harness.sh"
```

**Degrade-if-absent pattern:** Portable callers that optionally use shared infrastructure must
guard against absence so the skill works even when the owning pack is not installed:

```bash
if harness exec --path detect-agent-harness.sh >/dev/null 2>&1; then
  harness exec detect-agent-harness.sh
fi
```

Without the guard, `harness exec` still fails loudly and names the pack that owns the script and
the install command for it — which is the right default when the call is not optional.

### Bucket 5 — Subject Repository

**Artifact kind:** A skill that operates on the _user's project_ (the repo the agent is helping
with). Examples: `git-commit`, `gh-pr-create`, `phase-implement`, `issue-fix`.

**Correct mechanism:** `${CLAUDE_PROJECT_DIR}` in skill markdown; `git rev-parse --show-toplevel`
inside a `.sh`, where no substitution happens.

```text
git -C "${CLAUDE_PROJECT_DIR}" status
```

```bash
PROJECT_ROOT=$(git rev-parse --show-toplevel)
git -C "${PROJECT_ROOT}" status
```

Bucket 5 covers the _files_ of the user's project — `Sources/`, `plans/`, `.build/`. It does
**not** cover `.claude/` artifacts: a script under `.claude/scripts/` is Bucket 4 and is reached
with `harness exec plan-bug-enumerate.sh`, never as `${CLAUDE_PROJECT_DIR}/.claude/scripts/…`.

**This bucket is never flagged by the portability classifier.** Resolution that navigates to the
user's project root is correct by design — these skills are inherently project-bound and do not
declare `portable: true`. The classifier distinguishes subject-repo resolution from own-resource
resolution by requiring a `/.claude/skills` or `/.claude/scripts` suffix after the toplevel: only
the latter is the anti-pattern.

---

## Workflow `args` Variant

**Artifact kind:** A `.claude/workflows/*.js` file that needs its own skill directory or the
subject project directory.

**Correct mechanism:** Receive paths through `args` passed by the invoking skill. The workflow
itself must not reconstruct these paths from `git rev-parse`.

Invoking skill (SKILL.md body):

```text
Run the workflow at ${CLAUDE_SKILL_DIR}/../../workflows/my-workflow.js
with args: { "skillDir": "${CLAUDE_SKILL_DIR}", "projectDir": "${CLAUDE_PROJECT_DIR}" }
```

Workflow (`.js` body):

```javascript
const skillDir = args.skillDir;       // own skill directory
const projectDir = args.projectDir;   // subject project root
const scriptPath = `${skillDir}/scripts/helper.sh`;
```

**Anti-pattern (workflow):**

```javascript
const { execSync } = require('child_process');
const repo = execSync('git rev-parse --show-toplevel').toString().trim();
const scriptPath = `${repo}/.claude/skills/<name>/scripts/helper.sh`;
```

---

## Script Portability Rules

### Bundled Scripts — Inherit Their Skill's Contract

A script bundled inside `<skill>/scripts/` has no independent portability classification.
Its portability is determined entirely by the owning skill's derived scope. Only the skill
declares `portable: true`; individual bundled scripts do not.

A bundled script must use Bucket 2 (`BASH_SOURCE`) for self-location and Bucket 3
(`${SCRIPT_DIR}/../`) for sibling-skill resources. It must never use `git rev-parse`
to locate its own skill's resources.

### Shared Scripts — Declare Their Own Contract

A script in `.claude/scripts/` (the shared directory) has no owning skill. It is classified
independently by `check-portability.sh` and must declare its portability explicitly if
it is portable:

```bash
#!/usr/bin/env bash
# portability: any
# ^ Declares this script is portable (no project-bound deps, no git rev-parse for own resources).
# … then the bash-5 guard preamble, verbatim (coding-standards → bash/01-ScriptDevelopment.md
#   §5.1.5.1) — the header comment block comes first so the classifier still reads it …
```

A shared script that lacks this comment is treated as `project-bound` (derive-and-report only;
no enforcement). A shared script that declares `# portability: any` but uses a project-bound
pattern is a **Must-fix contradiction** — the classifier will exit non-zero.

---

## Derived-Scope Algorithm

The classifier (`check-portability.sh`) derives the effective scope for any artifact using the
following algorithm. Implement this algorithm verbatim in Phase 2.

### Inputs

- `ARTIFACT_PATH` — absolute path to the artifact (a skill directory, a `.js` workflow, or
  a `.sh` shared script).
- `ARTIFACT_KIND` — one of `skill`, `workflow`, `shared-script` (inferred from the path if
  not supplied).

### Step 1 — Own-Resource Anti-Pattern Scan

Search all source files belonging to the artifact for lines matching:

```text
$(git rev-parse --show-toplevel)/.claude/skills
$(git rev-parse --show-toplevel)/.claude/scripts
```

**Strictly:** the match requires the `/.claude/skills` or `/.claude/scripts` suffix immediately
after the toplevel substitution. A bare `$(git rev-parse --show-toplevel)` or a
`${CLAUDE_PROJECT_DIR}` reference without this suffix is **not** flagged (it is Bucket 5 —
subject-repo resolution).

If any match is found: `SCOPE=project`, emit `OWN_RESOURCE_TOPLEVEL_REF` finding(s), continue
to Step 4.

### Step 2 — Dependency Edge Walk

For `portable`-declared artifacts only:

1. Extract the set of sibling-skill references from the artifact source
   (lines containing `${CLAUDE_SKILL_DIR}/../` or equivalent).
2. Extract the set of shared-script calls
   (lines containing `${CLAUDE_CONFIG_DIR` or an absolute `~/.claude/scripts/` path).
3. For each dependency:
   - If the dependency is a sibling skill: recursively derive the sibling's scope.
   - If the dependency is a shared script: check for the `# portability: any` declaration
     in the shared script.
4. If any dependency derives `project-bound` or lacks `# portability: any`:
   emit `CLOSURE_VIOLATION` finding and set `SCOPE=project`.

### Step 3 — `${CLAUDE_SKILL_DIR}` in Script Check

If the artifact is a `.sh` file (bundled or shared), scan for literal `${CLAUDE_SKILL_DIR}`.
This variable is a harness-side substitution in skill markdown; it is not exported into the
shell environment when the script runs. Its presence in a `.sh` file is always a bug.

If found: emit `SKILLDIR_IN_SCRIPT` finding, set `SCOPE=project`.

### Step 4 — Derive Scope

```text
if no findings:
    SCOPE=portable
else:
    SCOPE=project
```

### Step 5 — Check Declared Contract

- **Skill:** if `portable: true` is present in the frontmatter and `SCOPE=project`:
  exit non-zero with `DECLARED_PORTABLE_BUT_DERIVED_PROJECT` — Must-fix contradiction.
- **Shared script:** if `# portability: any` is present in the header and `SCOPE=project`:
  exit non-zero with `DECLARED_PORTABLE_BUT_DERIVED_PROJECT` — Must-fix contradiction.
- **Absent declaration:** exit zero regardless of `SCOPE` (derive-and-report only;
  no enforcement for un-declared artifacts).

### Step 6 — Output

Emit to stdout:

```text
SCOPE=portable|project
ARTIFACT=<path>
KIND=<skill|workflow|shared-script>
FINDINGS=<space-separated finding keys, or "none">
```

Exit 0 if no contract violation; exit 1 if Must-fix contradiction.

---

## Optional Declared Contract

Declaration is **optional** and applies only to the intended-portable set. Its only value is
that the gate holds the artifact to its derived reality — a declared-but-project-derived
artifact is caught immediately.

```text
absent      → derive + report; enforce only the universal own-resource rule (Bucket 1/2/4)
portable:true  (skill frontmatter)        → assert derived == portable; contradiction ⇒ Must-fix
# portability: any  (shared script header) → assert derived == portable; contradiction ⇒ Must-fix
```

Do not add `portable: true` to project-bound skills. The declaration is a checked contract,
not a label — adding it to a skill that calls `git rev-parse` on its own resources creates an
immediate Must-fix finding with no upside.

---

## Portability Definition (Closure Rule)

An artifact is **portable** if and only if:

1. It uses only Bucket 1, 2, 3, or 4 (never Bucket 5) for its own resources.
2. Every artifact it transitively invokes also satisfies condition 1.
3. No bundled `.sh` file contains `${CLAUDE_SKILL_DIR}` (a script-environment non-variable).

This is the **closure definition**: portability is a property of the dependency graph, not of
an artifact in isolation. A skill that looks clean in its own `SKILL.md` but calls a shared
script that uses `git rev-parse` to locate its own resources is project-bound by closure.

---

## Key Vocabulary

| Term | Definition |
|---|---|
| **Own resource** | A file bundled with the artifact itself (scripts/, references/, assets/) |
| **Subject repo** | The user's project the agent is helping with |
| **Bundled script** | A `.sh` inside `<skill>/scripts/`; inherits the skill's portability contract |
| **Shared script** | A `.sh` in `.claude/scripts/`; classified independently |
| **Derived scope** | The scope inferred by the classifier from source analysis (`portable` or `project-bound`) |
| **Declared contract** | An optional `portable: true` (skill) or `# portability: any` (shared script) assertion |
| **Closure violation** | A portable-declared artifact that depends on a project-bound artifact |
| **Must-fix contradiction** | Declared portable + derived project-bound — classifier exits non-zero |
| `${CLAUDE_SKILL_DIR}` | Harness substitution in skill markdown; NOT an env var in running `.sh` files |
| `${CLAUDE_PROJECT_DIR}` | Harness-provided path to the subject repo; use only in Bucket 5 artifacts |
