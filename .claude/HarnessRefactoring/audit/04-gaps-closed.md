# Audit §4 — Gaps closed in the plan

*REVIEW-FINDINGS §4.* Up: [Audit index](README.md) · [Map](../README.md)

| Gap | Fix applied | Lands in |
|---|---|---|
| Hooks migration absent from §6 | New step; all 5 `settings.json` hooks (PreToolUse ×3, SessionStart, PostToolUse) move to `core/hooks/hooks.json`, `$CLAUDE_PROJECT_DIR` → `${CLAUDE_PLUGIN_ROOT}`, project declarations deleted in the same commit to avoid double-firing | [step B8](../05-steps/b8-migrate-hooks.md) · [§7.4](../06-reference-schemas.md#74-hookshooksjson) |
| `invocation:` axis unenforceable | Custom axes nest under the existing `metadata:` block; on command conversion they map to the real fields Claude Code reads — `disable-model-invocation`, `hide-from-slash-command-tool`, `argument-hint`, `allowed-tools` (all four observed in the shipped Anthropic marketplace) | [Rec C](../03-recommendations/C-frontmatter-axes.md) · [Rec D](../03-recommendations/D-command-split-and-collapse.md) |
| Eviction stranded at step 9 | `issue-compliance-check` promoted to a step-0 pilot, in place, before any repo surgery | [step A1](../05-steps/a1-pilot-eviction.md) |
| Step 4 proof too weak | Throwaway becomes **two** packs, B calling a script in A and registering a hook — exercises H1 and the hooks path | [step B5](../05-steps/b5-prove-the-loop.md) |
| §7.1 `git-subdir` lacked `sha` | Added; every real-world entry pins both `ref` and `sha` | [§7.1](../06-reference-schemas.md#71-marketplacejson--at-repoclaude-pluginmarketplacejson) |
