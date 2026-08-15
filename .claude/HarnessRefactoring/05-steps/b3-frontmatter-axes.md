# B3 · Declare the axes, and sweep the names

*Track B, step 3. Was sequence step 3, widened — see
[SR-B7](../audit/07-second-review.md#b7--extraction-renames-every-skill-and-command-and-nothing-accounts-for-it).*
Up: [Steps](README.md) · [Map](../README.md)

**Precondition** — [B2](b2-relocatability.md).

**Action**

1. Declare `tier`, `pack` and `invocation` under the existing `metadata:` block on all 71.
   Values and rationale: [Rec C](../03-recommendations/C-frontmatter-axes.md). The pack assignment is
   already derived in [Rec B](../03-recommendations/B-pack-repos.md); `invocation` is already derived
   in [Rec D](../03-recommendations/D-command-split-and-collapse.md) (43 discovered · 17 explicit ·
   8 both · 3 out of scope).
2. **The rename sweep.** Plugin components are addressed as `<plugin>:<name>` — after
   [B7](b7-extract-core.md), `skill-review` is `meta:skill-review` and `/plan-implement` is
   `/plan-lifecycle:plan-implement`. Extraction renames the entire invocation surface, six steps
   before [B13](b13-collapse-families.md) notices that names change. Since you are already editing
   all 71 frontmatters, do it here:
   - rewrite the 25 cross-skill **prose** references to the qualified form;
   - rewrite the `/name` signatures documented in 19 SKILL.md files;
   - note that the qualified form is only correct *after* extraction, so land this as a single commit
     you can revert if [B7](b7-extract-core.md) slips.

**Done when**

```bash
# every skill declares all three axes
cd .claude/skills
for d in */; do
  for k in tier pack invocation; do
    grep -qE "^  $k:" "$d/SKILL.md" || echo "MISSING $k  $d"
  done
done   # expect no output

# no unqualified cross-pack skill reference survives
grep -rohE '\.claude/skills/[a-z0-9-]+' */SKILL.md | sort -u   # review by eye against Rec B's table
```

**Back out by** — `git revert`. Cheap and reversible; that was true of the old step 3 and is still
true with the sweep folded in.

**Size** — 1–2 days. `invocation` needs judgment, not a script — but
[Rec D](../03-recommendations/D-command-split-and-collapse.md) already did that judgment.

---

**Reads:** [Rec C](../03-recommendations/C-frontmatter-axes.md) ·
[Rec D](../03-recommendations/D-command-split-and-collapse.md) ·
[§8 — `<plugin>:<name>` addressing](../08-native-mechanisms.md)
