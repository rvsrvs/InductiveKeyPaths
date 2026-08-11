# Portable Pack Deployment Design

**Date:** 2026-08-10
**Status:** Approved — implements `2026-08-10-portable-pack-deployment`
**Prerequisite:** `2026-08-10-portability-enforcement-and-skill-workflow-script-scoping` (all phases `[x]`)

---

## Background

The portability-enforcement plan (`2026-08-10-portability-*`) delivers a classifier
(`check-portability.sh`) that derives the portability scope of any individual artifact and
verifies optional `portable:` / `# portability: any` declarations against a closure check.
It stops at "portable in place" — the enforcement plan proves an artifact *can* move; it does
not move it.

This plan delivers the missing half: a **deployment mechanism** that materialises the
portable-closure set into user scope (`${CLAUDE_CONFIG_DIR:-$HOME/.claude}`), idempotently
and reproducibly, driven by the same classifier so the deployed set can never drift from the
verified truth.

Five architectural decisions (D1–D5) are recorded here so later phases do not re-litigate
closed choices. Implementation rules live in the scripts themselves; this document explains
*why* those rules were chosen.

---

## D1 — Direction: IKP source → user scope (one-way)

**Decision:** The InductiveKeyPath repository's `.claude/` tree is the **source of truth**.
`${CLAUDE_CONFIG_DIR:-$HOME/.claude}` is the **deployed consumer**. The direction is
permanently one-way: source → user scope. Edits are made in source and re-deployed; edits
made directly in user scope are reported as drift by `deploy --verify`, not merged back.

**Options considered:**

1. Author-in-place in `~/.claude` directly (no copy step).
2. Standalone pack repository (neither IKP nor `~/.claude`).
3. One-way copy IKP → `~/.claude`, IKP stays the source.
4. Bidirectional sync (edits in `~/.claude` flow back to IKP).

**Outcome:** Option 3 — one-way copy.

**Rationale:** The enforcement gating (shellcheck, shfmt, skill-review, bats) lives in IKP.
Running that gate inside `~/.claude` would require replicating the CI infrastructure there.
Bidirectional sync (option 4) creates a two-source-of-truth problem: a skill edited in both
places simultaneously diverges, and there is no safe merge policy for agent-generated files.
A standalone pack repo (option 2) is a third location with no existing infrastructure. The
one-way discipline is simple and auditable: `git diff` against the source commit tells you
exactly what drift has accumulated.

---

## D2 — Manifest-driven, not hand-listed

**Decision:** The deployed set is exactly and only `check-portability.sh --list-portable`'s
output. No hand-maintained artifact list exists anywhere in this plan.

**Options considered:**

1. A checked-in `MANIFEST.txt` listing every artifact to deploy.
2. The `portable:` / `# portability: any` declarations alone (no classifier re-run).
3. `check-portability.sh --list-portable` — the classifier's batch output as the live manifest.

**Outcome:** Option 3 — live manifest from the classifier.

**Rationale:** A hand list (option 1) drifts silently as new artifacts are added or ported.
Declarations-only (option 2) would bypass the closure check — a skill could declare
`portable: true` while depending on a project-bound shared script, and the deploy would copy
it without catching the violation. The classifier already performs both the declaration check
and the closure walk; consuming its output directly means the deployed set is always the
*verified* portable-closure set, not an approximation.

---

## D3 — Deploy is a `portable-pack` skill

**Decision:** Deployment is implemented as a project-scoped skill
(`.claude/skills/portable-pack/`) backed by `scripts/deploy.sh`, with the harness exposing
`deploy`, `--dry-run`, and `--verify` sub-modes. The skill is project-scoped (not itself
deployed to user scope), because deploying the deploy tool creates a circular dependency.

**Options considered:**

1. A bare shared script in `.claude/scripts/deploy-portable-pack.sh`.
2. A dedicated `portable-pack` skill with a bundled `deploy.sh`.

**Outcome:** Option 2 — `portable-pack` skill.

**Rationale:** A skill is the natural wrapper for a multi-mode agent-facing tool: it carries
its SKILL.md description for discoverability, bundles `deploy.sh` portably (own resources
via `${CLAUDE_SKILL_DIR}`), and passes `/skill-review` automatically. A bare script is
harder to discover and harder to gate. The skill itself is project-scoped — it operates on
its source tree, not on itself — so the circularity is avoided.

---

## D4 — Provenance stamp

**Decision:** Each `deploy` run writes a provenance file at
`${CLAUDE_CONFIG_DIR:-$HOME/.claude}/.portable-pack-provenance` recording the source commit
SHA and the deployment timestamp (passed in by the caller, not read from the system clock
inside the script, to keep the script testable). The format is a flat key-value block:

```text
source_commit=<full SHA>
deployed_at=<ISO-8601 timestamp>
source_repo=<absolute path of the IKP repo at deploy time>
```

**Options considered:**

1. No provenance — rely on `deploy --verify` to surface drift.
2. A git tag in the IKP repo marking the deployed version.
3. A provenance file in `${CLAUDE_CONFIG_DIR}` (chosen).

**Outcome:** Option 3 — file in `${CLAUDE_CONFIG_DIR}`.

**Rationale:** `deploy --verify` compares deployed file bytes against source bytes, so drift
is always detectable regardless of provenance. The provenance stamp adds the *which commit*
dimension: a reader can `git show <source_commit>` to see exactly what was deployed without
diffing every file. A git tag (option 2) would be appropriate for a release artifact but not
for a user-scope snapshot that may be re-deployed frequently at arbitrary commits. The
provenance file lives *beside* the deployed artifacts, not inside any skill or script
directory, so it is not treated as a deployable artifact itself.

---

## D5 — Write-scope fence

**Decision:** `deploy.sh` must refuse to write outside the allowed subdirectories
of `${CLAUDE_CONFIG_DIR}`. As of Phase 3 (D5 branch: not loadable), the fence covers
two subdirectories:

```text
${CLAUDE_CONFIG_DIR}/skills/
${CLAUDE_CONFIG_DIR}/scripts/
```

`${CLAUDE_CONFIG_DIR}/workflows/` was an originally-planned third prefix, but Phase 3's
D5 spike result ("Does not load") removed it — see "D5 Branch Selection" below. Any
manifest row whose computed target path resolves outside these prefixes causes `deploy.sh`
to abort with a non-zero exit, regardless of how the row was generated.

The following paths are explicitly never written:

- `settings.json`, `settings.local.json` — user configuration; overwriting would break
  Claude Code's own settings.
- `projects/` — project-specific state managed by Claude Code.
- Cache directories and ephemeral state.
- `pfw-*` entries — Point-Free vendor symlinks; their names are filtered out at manifest
  generation time (`check-portability.sh --list-portable` never emits them).

**Options considered:**

1. No fence — trust the manifest to only contain correct targets.
2. A fence verified in tests only (not enforced at runtime).
3. A runtime fence in `deploy.sh` that aborts on any out-of-scope target (chosen).

**Outcome:** Option 3 — runtime fence.

**Rationale:** The manifest is the single correct enumeration in normal operation, but a
bug in the classifier or a test fixture leaking into a real run could produce an unexpected
target. A runtime fence converts a latent data-corruption risk into an immediate, auditable
failure. The fence is also the property that makes `deploy --verify` trustworthy: a reader
knows the tool is physically incapable of touching settings or project state.

---

## Manifest format

`check-portability.sh --list-portable <claude-dir>` emits one row per portable artifact on
stdout, with three tab-separated fields:

```text
<kind>\t<source-path>\t<target-path>
```

(`\t` denotes a literal tab character; each row is three tab-separated fields.)

| Field | Values | Notes |
|---|---|---|
| `kind` | `skill`, `shared-script`, `workflow` | Determines copy strategy |
| `source-path` | Absolute path to the artifact in the source tree | Skill: directory; script/workflow: file |
| `target-path` | Path relative to `${CLAUDE_CONFIG_DIR}` root | e.g. `skills/skill-name`, `scripts/foo.sh` |

**Target-path rules:**

| Kind | Target path | Copy strategy | Deployed? |
|---|---|---|---|
| `skill` | `skills/<skill-name>/` | Recursive directory copy; bundled scripts travel with the skill | Yes |
| `shared-script` | `scripts/<script-name>.sh` | Single-file copy | Yes |
| `workflow` | `workflows/<workflow-name>.js` | Single-file copy | No — excluded by D5 (see "D5 Branch Selection") |

The manifest is the exhaustive classifier output. `deploy.sh` deploys all `skill` and
`shared-script` rows; `workflow` rows are silently skipped (D5 branch: not loadable at
user scope). No artifact outside the deployed rows is written by `deploy.sh`.

---

## D5 Branch Selection — Workflow Deployment Contingency

**Phase:** Phase 3 of this plan (2026-08-10-portable-pack-deployment)

**Spike source:** Decision D5 of `2026-08-10-portability-resolution-design.md`
(enforcement plan Phase 5 spike result).

**Recorded result:** Does not load.

User-scope workflow discovery via `~/.claude/workflows/` is not a supported Claude Code
harness discovery root. The harness discovers workflows exclusively from the project's
`.claude/workflows/` directory. No user-scope loading mechanism was identified.

**Branch selected: Deterministic-tier-only at user scope.**

Consequences recorded here so Phase 3 through the final phase do not re-derive them:

1. `deploy.sh` skips all `workflow` kind rows from the `check-portability.sh --list-portable`
   manifest. The `workflows/` subdirectory is never created under `${CLAUDE_CONFIG_DIR}`.
   The write-scope fence's allowed prefixes are `skills/` and `scripts/` only — `workflows/`
   is removed from the fence to prevent any accidental workflow deployment.

2. `skill-review`'s **judgment fan-out tier** (`skill-review.js` and its siblings) is
   inherently project-scoped: the workflow must be installed in the project's `.claude/workflows/`
   directory to be invoked. This is now documented as a known, intentional constraint —
   not a defect. The skill's invocation table in `skill-review/SKILL.md` notes
   "judgment tier requires `.claude/workflows/skill-review.js`" (project-scoped).

3. `skill-review`'s **deterministic tier** (`skill-signals.sh`, `vale-signals.sh`,
   `decision-signals.sh`, `refresh-graph.sh`) runs fully at user scope via
   `${CLAUDE_SKILL_DIR}` references in the skill markdown. A user-scope installation of
   `skill-review` provides a working gate for the deterministic checks without the
   judgment fan-out.

4. The `check-portability.sh --list-portable` classifier still emits `workflow` rows for
   completeness (they are portable in place; the classifier's scope analysis is correct).
   The deploy-time exclusion is a deployment policy, not a portability classification.

5. If a future Claude Code harness version adds user-scope workflow discovery, this exclusion
   can be reversed: remove the `workflow` kind skip in `deploy.sh` and add `workflows/`
   back to `ALLOWED_PREFIXES`. The bats tests in `deploy.bats` (Phase 3 d5-* cases) will
   need to be updated or removed to reflect the new loadable branch.

---

## Regression contract

These invariants must remain true after every phase of this plan:

1. The InductiveKeyPath repo's own project-scoped skills, workflows, and scripts keep
   working in-repo and unchanged; the source tree is read, never rewritten, by deployment.
2. The enforcement tooling (classifier, `portability` rule family, bats suite) is consumed,
   not modified, by this plan.
3. `~/.claude`'s already-tracked artifacts (`project-*`, `skill-creator`) keep working; a
   deploy overwrites them with byte-identical source (idempotent), never a divergent copy.
4. Point-Free `pfw-*` entries and every ephemeral/secret path in `~/.claude`
   (`settings.json`, `projects/`, caches) are never touched.
5. Claude Code's native location-based scope resolution is unchanged.
6. `workflows/` is never written under `${CLAUDE_CONFIG_DIR}` (D5 branch selected;
   see "D5 Branch Selection" section above).
