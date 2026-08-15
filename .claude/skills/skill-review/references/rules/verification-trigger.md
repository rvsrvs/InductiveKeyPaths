# Verification-trigger reliability

Scoped **only** to a skill that *contains* an embedded verification step (a check meant to run
as a fixed part of the skill's flow — see `coding-standards` →
`references/context/02-VerificationLoops.md` §19.4, the Embedded pattern). A skill with no embedded
check is out of this finding's scope entirely — do not flag its absence.

For an in-scope skill, check two conditions:

| Condition | What to confirm |
|---|---|
| Reachability | The skill's step-flow reaches the check on the normal path, not only on a branch that rarely or never runs. |
| Surfacing | The skill's `description:` and body make the check visible, so it is pulled in when the skill runs. |

The paper's headline anti-pattern is an embedded check present in the prose but unreachable — it
reads as coverage the workflow does not have. Flag a failure of either condition as **Should
fix**, naming the unreachable or unsurfaced step and the fix. This is advisory, mirroring the
other rule-family signals (graphy-ness → `workflow-promote`, scriptability → `script-extract`,
interface-over-examples) — reported in the verdict, never a **Must fix** or a new blocking gate.
