# Decision matrix

*Plan §5.* Up: [Map](README.md)

The **verified how** column says how each row was established. A decision with no reproduction is a
belief, so anything asserted without one belongs in [§5.2](#52-open) until it has a citation.

- **probe** — re-derived against the live toolchain, with the command recorded
- **count** — re-derived from the tree ([audit §1](audit/01-verified-claims.md))
- **judgment** — a preference of yours; nothing to verify, and that is fine
- **⚠ unsourced** — asserted, reproducible by nobody; these are now in [§5.2](#52-open)

## 5.1 Settled

| Question | Decision | Verified how | Consequence |
|---|---|---|---|
| `plan-lifecycle` scope | Ships with every project | judgment | First-class pack: 15 skills + 8 specs |
| Runtime strategy | Multi-runtime, open-ended, ACP-based | judgment | 3 runtimes / 2 emitters; clients are free |
| QuillCode workflow surface | Authorable, greenfield | judgment | Reference implementation; spec targets the ceiling |
| Repo layout | `core` separate, rest mono | probe | Native via `git-subdir` pinning ([§7.1](06-reference-schemas.md)) |
| Third-party skills | Fork and harden | judgment | `vendor` tier with `upstream.lock` + delta; [B11](05-steps/b11-vendor-tier.md) |
| Platform | macOS + Homebrew assumed | judgment | [F6](02-findings/06-homebrew-prefix.md) reduced to the prefix fix |
| Invoke/discover split | Adopted as `metadata.invocation` axis | probe | Drives command extraction + collapse; emits `disable-model-invocation` |
| Cross-pack resolution | `harness exec`, shipped as `core/bin/harness` | probe | [F10](02-findings/10-plugin-root-insufficient.md); the CLI precedes the first extraction ([B0](05-steps/b0-harness-exec.md)) |
| **`harness exec` resolution order** | **Four arms: `$HARNESS_DEV_ROOT` → worktree → installed pack set → loud failure** | probe | Without the working-tree arms the tree is unusable between [B2](05-steps/b2-relocatability.md) and [B7](05-steps/b7-extract-core.md) |
| **How `harness` reaches `PATH`** | **`core/bin/` for Claude Code (automatic) + a `~/.local/bin` symlink for Grok and QuillCode** | probe | The automatic half is [empirical, not documented](08-native-mechanisms.md) |
| **Pack dependency declaration** | **Native `dependencies` in `plugin.json`** | probe | The `dependencies` field is native; the `requires:` convention and its `doctor` check are dropped ([§8](08-native-mechanisms.md)) |
| Grok delivery | Sync + provenance stamp + drift check | judgment | [Rec B](03-recommendations/B-pack-repos.md); `.grok/workflows/` gitignored |
| **LLM hooks** | **Distributed per pack, not all to core** | judgment | 8 handlers over 5 packs; project declarations deleted in the same commit ([B8](05-steps/b8-migrate-hooks.md)) |
| **Git hooks** | **`core.hooksPath` → a synced `.githooks/`; `post-rebase` renamed `post-rewrite`** | probe | A plugin cannot install a git hook; `post-rebase` is not a git hook name and has never fired |
| **`standards` pack** | **`coding-standards` + the whole `references/` tree splits out of `swift`** | count | Fan-in 27 spanning every pack made `core → swift` an inversion; a standards pack owning its own checker has zero cross-pack edges |
| Pack assignment | All 71 assigned ([Rec B](03-recommendations/B-pack-repos.md)) | count | 3 project-local, not 5 |
| Spec origin | **Authored** — `*.workflow.toml` is canonical | judgment | JS *and* Rhai both generated; no host is privileged |
| **Language policy** | **Authored: Markdown · Swift · bash 5. Interop (js · rhai · …): generated, never hand-written** | probe | [§10](10-language-policy.md); already enforced by `check-scripting-language-policy.sh` |
| **Emitter shape** | One front end, two printers; goldens + stub-agent runs | judgment | [Rec J](03-recommendations/J-emitter-implementation.md); [A3](05-steps/a3-emitters.md) builds it |
| **Parity gate after the emitters** | **Repointed to regenerate-and-diff** | judgment | Name-parity is vacuous once one spec produces both dialects ([A4](05-steps/a4-migrate-workflows.md)) |
| **bash lookup** | **`#!/usr/bin/env bash` + a guard that finds any bash 5 on `PATH` (Homebrew prefixes only as fallback), else exit 78** | probe | Asserts the version at runtime — bash 3 can never reach line 12. Facet (a) of the gate is amended to match ([§10.4](10-language-policy.md#104-the-bash-5-guarantee-and-one-open-conflict)) |
| **Config formats** | **YAML for anything we author; JSON only where a host mandates it** | probe | One tool — mikefarah `yq` reads JSON too, so `jq` is dropped ([§10.1](10-language-policy.md#101-two-tiers-and-the-line-between-them)) |
| Rules ownership | `core` ships defaults, project overrides | judgment | `core/rules/{claude,grok,quill}.md` + project-local append |
| `stop-review-sweep` | Live — reached via the executable index | count | [F11](02-findings/11-executable-index.md); a fourth invocation path |
| Spec expression grammar | Rhai-emittable only, **plus arithmetic and string concat** | judgment | [Rec H](03-recommendations/H-spec-format-and-grammar.md); compose a string, never decompose one |
| Spec authoring tooling | JSON Schema + taplo + `spec-gate.sh` + `harness workflow` | probe | [Rec I](03-recommendations/I-authoring-tooling.md); one new dep (taplo) |
| `invocation` derivation | Complete: 43 discovered · 17 explicit · 8 both · 3 out of scope | count | [Rec D](03-recommendations/D-command-split-and-collapse.md) |
| Spec runner location | **In-fork for now**, extraction left open | judgment | Revisit if the `swift-acp` boundary rule bites; no step depends on it |
| `inductive-keypath`, `law-verify` | Out of initial scope — stay in `.claude/` | judgment | Still need the [B2](05-steps/b2-relocatability.md) `harness exec` rewrite |
| **Primitive set** | **Closed, AST-derived; `complete` does not exist** | count | [A0](05-steps/a0-freeze-grammar.md) is the half-day read-through that closes it |

## 5.2 Open

1. **Xcode's ACP support.** **⚠ unsourced** — asserted, but confirmed by whom, where? It is load-bearing for
   [Rec A, Move 3](03-recommendations/A-workflows-orchestrate.md): if Xcode does not speak ACP, the
   primary surface cannot reach QuillCode over a standard seam and the client row stops being free.
   Add a citation to [00-sources.md](00-sources.md), or treat Move 3 as aspirational.
   → [SR-B11](audit/07-second-review.md#b11--two-settled-decisions-rested-on-unsourced-premises)
2. **`xcode-build-expert` deferral.** Rests on "**likely** subsumed by Xcode's built-in MCP
   services". **⚠ unsourced**, and "likely" is not a decision. Deferring it drops a skill from the
   port and orphans two prose cross-references. Verify the MCP actually covers it, or port it.
3. **What language is the emitter written in?** [Rec J](03-recommendations/J-emitter-implementation.md) says Node — which
   [§10.4](10-language-policy.md#104-the-bash-5-guarantee-and-one-open-conflict) shows violates the repo's
   own scripting-language gate. Three candidates: bash 5 + jq (default, consistent), an explicit
   policy amendment for `.mjs`, or **Swift** — the only one that also serves QuillCode's in-fork spec
   runner instead of building the same tree walk twice. Decide before [A3](05-steps/a3-emitters.md).
4. **Index emit format.** [F11](02-findings/11-executable-index.md) — the mechanism is agreed (it
   becomes a `harness sync` artifact generated from the installed pack set), but the emit format and
   the per-pack `whenToUse` merge order are not yet specified. Blocks nothing before
   [B8](05-steps/b8-migrate-hooks.md).
5. **Is `dependencies` install genuinely transitive?** The field is real and validated
   ([§8](08-native-mechanisms.md)), and `claude plugin prune` implies auto-install. Whether
   `claude plugin install` actually resolves the array is the one thing not probed.
   [B5](05-steps/b5-prove-the-loop.md) answers it, and the answer decides how much of
   `harness doctor` survives.
6. **Repo visibility, GitHub handle, install scope.** Three sysadmin decisions
   [B4](05-steps/b4-repos-and-marketplace.md) cannot start without, and the plan left all three
   implicit: is `rvs-harness-core` public or private; is `rvs` the real handle; and is each pack
   enabled at `user`, `project` or `local` scope.

---

**See also:** [audit §5 — resolved in the follow-up interview](audit/05-interview-resolutions.md) ·
[audit §6 — still open after review 1](audit/06-still-open.md) ·
[audit §7 — the second review](audit/07-second-review.md)
