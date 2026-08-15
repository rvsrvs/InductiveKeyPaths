# Decision matrix

*Plan §5.* Up: [Map](README.md)

## 5.1 Settled

| Question | Decision | Consequence |
|---|---|---|
| `plan-lifecycle` scope | Ships with every project | First-class pack: 15 skills + 8 specs |
| Runtime strategy | Multi-runtime, open-ended, ACP-based | 3 runtimes / 2 emitters; clients are free |
| QuillCode workflow surface | Authorable, greenfield | Reference implementation; spec targets the ceiling |
| Primary client | Xcode — **confirmed ACP support** | Free client, no shim. Removes the last unverified premise under [Move 3](recommendations/A-workflows-orchestrate.md) |
| Repo layout | `core` separate, rest mono | Native via `git-subdir` pinning |
| Third-party skills | Fork and harden | `vendor` tier with `upstream.lock` + delta |
| Platform | macOS + Homebrew assumed | [F6](findings/06-homebrew-prefix.md) reduced to the prefix fix |
| Invoke/discover split | Adopted as `metadata.invocation` axis | Drives command extraction + collapse verdicts; emits `disable-model-invocation` |
| Cross-pack resolution | `harness exec` shim installed by `core` | [F10](findings/10-plugin-root-insufficient.md); reorders the sequence — the CLI precedes the first extraction |
| Grok delivery | Sync + provenance stamp + drift check | [Rec B](recommendations/B-pack-repos.md); `.grok/workflows/` gitignored |
| Hooks | All 5 move to `core/hooks/hooks.json` | Project declarations deleted in the same commit |
| Pack assignment | All 71 assigned ([Rec B](recommendations/B-pack-repos.md)) | 3 project-local, not 5 |
| Spec origin | **Authored** — `*.workflow.toml` is canonical | JS *and* Rhai both generated; one-time migration of 13 workflows; no host is privileged |
| bash lookup | Probe both Homebrew prefixes, then fail | [F6](findings/06-homebrew-prefix.md); survives a stripped `PATH` in hook context |
| Rules ownership | `core` ships defaults, project overrides | `core/rules/{claude,grok,quill}.md` + project-local append |
| `stop-review-sweep` | Live — reached via the executable index | [F11](findings/11-executable-index.md); a fourth invocation path |
| Spec expression grammar | Rhai-emittable only, **plus arithmetic and string concat** | [Rec H](recommendations/H-spec-format-and-grammar.md); the line is parsing vs producing — compose a string, never decompose one |
| Spec authoring tooling | JSON Schema + taplo + `spec-gate.sh` + `harness workflow` subcommands | [Rec I](recommendations/I-authoring-tooling.md); one new dep (taplo); gate modeled on `js-syntax-gate.sh` |
| `invocation` derivation | Complete: 43 discovered · 17 explicit · 8 both · 3 out of scope | [Rec D](recommendations/D-command-split-and-collapse.md) |
| Spec runner location | **In-fork for now**, extraction left open | Revisit if the `swift-acp` boundary rule starts to bite; nothing in the sequence depends on it |
| `inductive-keypath`, `law-verify` | Out of initial scope — stay in `.claude/` | Still need the step-2 `harness exec` rewrite; exempt from extraction, not from relocatability |
| `xcode-build-expert` | Deferred — likely subsumed by Xcode's built-in MCP | `swift` drops to 13 skills; 2 prose cross-refs to rewrite |

## 5.2 Open

1. **Does the primitive set survive the corrected census?** *(demoted from Settled in review.)* The
   original was grep-derived and listed `complete`, which does not exist.
   [Rec A](recommendations/A-workflows-orchestrate.md)'s table is now AST-derived; it needs one
   read-through before the spec language is frozen. `fragment` resolves to *include* — 9 helpers
   exist, though 8 evict into scripts and only `stopWithTriage` survives.
2. **How does the executable index survive extraction?**
   [F11](findings/11-executable-index.md) — it must become a `harness sync` artifact generated from
   the installed pack set. Mechanism agreed; the emit format and the per-pack `whenToUse` merge order
   are not yet specified.

---

**See also:** [audit §5 — resolved in the follow-up interview](audit/05-interview-resolutions.md) ·
[audit §6 — still open](audit/06-still-open.md)
