# Audit §2 — Design holes (H1–H4)

*REVIEW-FINDINGS §2.* Up: [Audit index](README.md) · [Map](../README.md)

Two of these invalidate the migration sequence as originally written.

## H1 — Cross-pack resource resolution has no mechanism *(blocker)*

→ became plan [§3.10 / F10](../02-findings/10-plugin-root-insufficient.md)

44 skills reach resources via `$(git rev-parse --show-toplevel)/.claude/…`. These split three ways,
and only the first two are fixed by `${CLAUDE_PLUGIN_ROOT}` (which resolves the *calling* pack's
root, not another pack's):

| Class | Fixed by `${CLAUDE_PLUGIN_ROOT}`? |
|---|---|
| own-resource (skill → its own `scripts/`) | yes — 9 skills already use `${CLAUDE_SKILL_DIR}` |
| cross-skill, same pack | yes |
| **cross-pack** | **no** |

`check-portability.sh` only ever detected the first class — hence the plan's assumption that step 1
is mechanical. Confirmed executable cross-pack calls:

```text
core/script-review     → meta/skill-review/scripts/check-portability.sh
core/script-extract    → meta/skill-review/scripts/decision-signals.sh
core/script-review     → plan-lifecycle/plan-archive/scripts/plan-index.sh
vcs/git-commit         → meta/skill-review/scripts/skill-signals.sh
knowledge/wiki-ingest  → vcs/git-commit/scripts/markdown-gate.sh
meta/workflow-review   → swift/coding-standards/references/workflow/01-WorkflowRouteDiscipline.md
```

plus 8 skills calling `core`'s `enforce-worktree-branch.sh` and the dual-dispatch template's
`detect-agent-harness.sh` (adopted by 10 skills) through the same repo-relative form.

**Resolution adopted:** `core` installs a `harness` shim on PATH; every cross-pack call becomes
`cc-harness exec <script> [args]`. Consequence: `harness` must exist before any extraction, so
`cc-harness doctor` / `cc-harness exec` move ahead of the `core` extraction in the sequence.

## H2 — The pack decomposition is not a DAG *(blocker)*

→ became plan [§3.9 / F9](../02-findings/09-not-a-dag.md)

[Rec B](../03-recommendations/B-pack-repos.md)'s diagram draws `core → {meta, vcs, swift, knowledge, plan}`
and `vcs → plan`. Enumerating every `.claude/skills/<name>` reference across all 71 SKILL.md files
yields 25 cross-skill edges, of which **9 cross pack boundaries** and three form cycles:

```text
core  → meta            (script-review, script-extract → skill-review)   ← inverts the stated DAG
core  → plan-lifecycle  (script-review → plan-archive)                   ← inverts the stated DAG
meta  → plan-lifecycle  (session-audit → issue-create)
plan  → meta            (plan-review → skill-review)                     ← cycle with the above
meta  → swift           (workflow-review → coding-standards; skill-review → code-review)
swift → plan-lifecycle  (swift-project-rules → phase-implement; code-review → issue-create)
plan  → swift           (phase-implement → swift-project-rules)          ← cycle with the above
vcs   → meta            (git-commit → skill-review)
know  → vcs             (wiki-ingest → git-commit)
```

`core → meta` and `core → plan-lifecycle` are the serious ones: `core` is defined as the substrate
everything else sits on, and it currently calls *out* to two packs above it. The single largest
cause is that `check-portability.sh` — the classifier the whole relocatability story runs on, and a
declared input to `cc-harness doctor` — lives inside the `skill-review` skill, i.e. in `meta`.

**Resolution:** move `check-portability.sh`, `decision-signals.sh` and `skill-signals.sh` into
`core/scripts/` before extraction; break `core → plan-archive` by having `script-review` call
`cc-harness exec plan-index` only when `plan-lifecycle` is installed, or by moving `plan-index.sh` to
core. The remaining 6 edges are legitimate upward calls and are satisfied by `cc-harness exec`.

## H3 — Grok delivery re-vendors pack content per project

> **Largely dissolved in rev 5.** Grok reads the pack directly, so only *workflows* are ever synced —
> and they can go to `~/.grok/workflows/` (user scope) instead of into each repo. The provenance stamp
> and `--sync-drift` survive; "gitignore `.grok/workflows/`" becomes unnecessary in the common case.
> → [§9.5](../09-target-state.md#95-workflows--the-one-component-that-still-needs-sync)

→ mitigation recorded in [Rec B](../03-recommendations/B-pack-repos.md); tension noted in
[Rec F](../03-recommendations/F-git-mechanics.md)

`cc-harness sync --grok` writes pack-owned `.rhai` into each consuming repo, which is the same
re-vendoring [§4.6](../03-recommendations/F-git-mechanics.md) forbids for packs. Adopted mitigation: a
provenance header stamping source pack + version, a `cc-harness doctor --sync-drift` check that fails
when the installed pack version differs from the stamp, and `.grok/workflows/` gitignored so the
pack stays the only source of truth.

## H4 — The executable index does not survive extraction *(found while checking C6)*

→ became plan [§3.11 / F11](../02-findings/11-executable-index.md)

`.claude/scripts/INDEX.md` is generated by `build-executable-index.sh` — a 76-entry catalog of every
shared `.claude/scripts/*.sh` and `.claude/workflows/*.js` — and loaded into every session by the
`surface-executable-index.sh` SessionStart hook. It is how an executable with no skill caller stays
reachable, and it is a **fourth invocation path** the `explicit`/`discovered`/`both` axis does not
model: discovered through a generated catalog injected at session start.

Extraction breaks all three of its moving parts: the scan roots (`.claude/scripts`,
`.claude/workflows`) cease to exist; the catalog must become relative to the *installed pack set*
rather than a tree walk, or it advertises tooling the project does not have; and the hook resolves
`${CLAUDE_PROJECT_DIR}` (with a `git rev-parse` fallback — itself an H1 violation) to locate a file
that, once the hook lives in `core/hooks/hooks.json`, will not be under `${CLAUDE_PLUGIN_ROOT}`.

**Resolution:** the index becomes a `cc-harness sync` artifact emitted from the installed pack set;
`build-executable-index.sh` moves to `core` and takes the pack set as input instead of scanning.
Folded into [step B8](../05-steps/b8-migrate-hooks.md) so the hook and its data source move
together. Recorded as plan §3.11.
