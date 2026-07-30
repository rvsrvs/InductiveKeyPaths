# `workflow/` — workflow / JavaScript-harness standards

Standards for `.claude/workflows/*.js` harness code: workflow-route discipline (deterministic
branching in code, judgment in agents) and the JavaScript-is-harness-only hard rule.

Consult this subtree when editing a `.claude/workflows/*.js` workflow script.

## Contents

| # | File | Covers |
|---|---|---|
| 01 | [`01-WorkflowRouteDiscipline.md`](01-WorkflowRouteDiscipline.md) | Route-function discipline (deterministic branching in code, judgment in agents), decision signals, fail-closed termination, retry budgets, orchestration-vs-domain-logic separation, when-not-to-use, and the JavaScript-is-harness-only hard rule |

Files are numbered locally from `01` inside this subtree.

The JS-harness-only rule is enforced deterministically by
`.claude/scripts/check-scripting-language-policy.sh` (git-commit Step 6b) and the `PreToolUse`
hook `.claude/hooks/block-scripting-language-policy.sh`.
