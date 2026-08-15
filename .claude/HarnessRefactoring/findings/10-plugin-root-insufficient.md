# F10 — `${CLAUDE_PLUGIN_ROOT}` does not solve cross-pack refs

*Plan §3.10. Found in review.* Up: [Findings index](README.md) · [Map](../README.md)

44 skills resolve resources through `$(git rev-parse --show-toplevel)/.claude/…`. Those refs are
three classes, not one, and [sequence step 1](../05-migration-sequence.md) silently assumed they
were all the first:

| Class | Fixed by `${CLAUDE_PLUGIN_ROOT}`? |
|---|---|
| own-resource (skill → its own `scripts/`) | yes — 9 skills already use `${CLAUDE_SKILL_DIR}` |
| cross-skill, same pack | yes |
| **cross-pack** ([§3.9](09-not-a-dag.md); plus 10 skills on `enforce-worktree-branch.sh` and the dual-dispatch template's `detect-agent-harness.sh`) | **no** |

`${CLAUDE_PLUGIN_ROOT}` expands to the *calling* pack's cache directory. There is no documented
variable for another plugin's root, and installed packs land in a versioned cache path that must not
be hardcoded.

**Decision: `core` installs a `harness` shim on PATH.** Every cross-pack call becomes
`harness exec <script> [args]`, which resolves the owning pack from the installed set and fails
loudly with the missing pack's name when it isn't there. Consequences:

- `harness exec` and `harness doctor` must exist **before** `core` is extracted — this reorders the
  [migration sequence](../05-migration-sequence.md).
- The dual-dispatch template in `.grok/workflows/README.md`, adopted by 10 skills, must be reissued:
  `HARNESS=$(harness exec detect-agent-harness --print)`.
- `harness doctor` gains a check that no artifact contains `rev-parse --show-toplevel`.

---

**Leads to:** [Rec E — `harness exec` is the load-bearing command](../recommendations/E-harness-cli.md) ·
[Rec B — cross-pack *workflow* dispatch, one layer up](../recommendations/B-pack-repos.md) ·
[Rec G — plugin-root is the fix for own-pack refs only](../recommendations/G-repo-and-marketplace-topology.md) ·
[Sequence steps 1, 2, 5](../05-migration-sequence.md)
**Audit:** [H1 — blocker, confirmed call list](../audit/02-design-holes.md#h1--cross-pack-resource-resolution-has-no-mechanism-blocker)
