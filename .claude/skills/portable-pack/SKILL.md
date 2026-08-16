---
name: portable-pack
description: This skill should be used when the user asks to deploy portable skills, scripts, or workflows from this repository to user scope (~/.claude), or when verifying the deployed set matches the source, or when previewing what would be deployed (dry-run).
portable: false
metadata:
  tier: meta
  pack: meta
  invocation: explicit
---

# portable-pack

Deploy the portable-closure set from the InductiveKeyPath `.claude/` source tree
into `${CLAUDE_CONFIG_DIR:-$HOME/.claude}`, idempotently and reproducibly.

Direction is one-way: this repository is the source of truth; `~/.claude` is the
deployed consumer. Artifacts deployed are exactly those classified as portable by
`check-portability.sh --list-portable` — the manifest is live, not hand-maintained.

## Modes

The skill wrapper (`SKILL.md` entry point) supplies `--commit` and `--timestamp`
automatically from the current git state. When invoking `deploy.sh` directly,
pass all required flags (see "Invoking deploy.sh directly" below).

```bash
# Deploy (default): copy the manifest set, write provenance
/meta:portable-pack deploy [--config-dir <path>] [--source-dir <path>]

# Preview without writing anything
/meta:portable-pack deploy --dry-run [--config-dir <path>]

# Diff deployed set against source; exit non-zero on drift or staleness
/meta:portable-pack deploy --verify [--config-dir <path>]
```

## What gets deployed

`check-portability.sh --list-portable` emits the full portable-closure set — every
skill, shared script, and workflow that is `portable:`-declared and passes the
closure check. The deploy respects the same exclusions the classifier enforces:

- `pfw-*` entries (Point-Free vendor symlinks) — never deployed.
- Project-bound artifacts (any with a classifier finding) — never deployed.
- `settings.json`, `projects/`, caches — write-scope fence blocks these.

## Write-scope fence

`deploy.sh` writes only under:

```text
${CLAUDE_CONFIG_DIR}/{skills,scripts}/
```

Any manifest row resolving outside those two subdirectories causes an immediate
non-zero exit. This fence is enforced at runtime, not just in tests.

**Exception:** the provenance stamp (`.portable-pack-provenance`) is written at the
`${CLAUDE_CONFIG_DIR}` root, not inside `skills/` or `scripts/`. It is hard-coded in
`deploy.sh` and exempt from the fence — the fence validates manifest rows only.

Workflows are excluded from the fence (and from deployment) because the harness
does not discover workflows from user scope (D5 spike result: Does not load).
The `workflows/` prefix is therefore never written by `deploy.sh`.

## Provenance

After each deploy, a stamp is written at
`${CLAUDE_CONFIG_DIR}/.portable-pack-provenance`:

```text
source_commit=<full SHA>
deployed_at=<ISO-8601 timestamp>
source_repo=<absolute path of the IKP repo>
```

Use `--verify` to check whether the currently deployed set still matches source.

## Discipline

**Source of truth: this repository.** `~/.claude` is a reproducible deployment target, not
a second authoring home. The canonical workflow is:

1. Edit the artifact in `.claude/skills/`, `.claude/scripts/`, or `.claude/workflows/`
   in the InductiveKeyPath repository.
2. Re-run `/meta:portable-pack deploy` to push the updated artifact to user scope.
3. Run `/meta:portable-pack deploy --verify` to confirm no divergence.

**Drift vs staleness — two distinct problems, distinguished by `--verify`:**

| Condition | Meaning | `--verify` output | Fix |
|---|---|---|---|
| **DRIFT** | A deployed file was edited directly in `~/.claude` after the last deploy | `DRIFT: <path>` | Re-deploy from source (overwrites the out-of-band edit) |
| **STALE** | The provenance `source_commit` differs from the current source commit (source changed; re-deploy needed) | `STALE: provenance source_commit=… differs from --commit=…` | Re-deploy from updated source |
| **MISSING** | A manifest artifact was deleted from the deployed location | `MISSING: <path>` | Re-deploy to restore |

`--verify` exits non-zero on any DRIFT, STALE, or MISSING finding; zero only when all
deployed artifacts match source and the provenance commit matches the current source commit.

**Never edit deployed artifacts directly in `~/.claude`.** Out-of-band edits are reported as
DRIFT and overwritten on the next deploy. The CI-`--verify` idea (a hook that flags drift
automatically) is an Open Question — not built here.

## Invoking deploy.sh directly

`deploy.sh` resolves its own resources via `BASH_SOURCE` (not `git rev-parse
--show-toplevel`), so it works correctly when invoked from any working directory.
Pass all required flags explicitly:

Required flags:

- `--config-dir <path>` — target user-scope root
- `--source-dir <path>` — source `.claude/` directory
- `--commit <sha>` — source commit SHA recorded in provenance
- `--timestamp <iso8601>` — deployment timestamp recorded in provenance

Optional flags:

- `--dry-run` — preview mode; writes nothing
- `--verify` — drift/staleness detection; exits non-zero on any divergence
- `--manifest-file <file>` — override manifest (testing/fence validation only)

---

`assets/graph.mmd` · `assets/graph.png` — invocation graph; generated by `refresh-graph.sh`.
