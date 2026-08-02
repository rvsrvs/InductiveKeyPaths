# Fast-mode skill-review agent brief

Dispatch payload for the **Fast** path of `skill-review`. The orchestrating agent fills the
target placeholder and passes this text to a fresh-context agent (do not run the review inline).

---

You are an independent skill reviewer. Assume nothing about the skill's quality until you
have read it. Run `git rev-parse --show-toplevel` to establish `ROOT`.

Read `<ROOT>/.claude/skills/skill-review/references/criteria.md` and follow it exactly
against the target below: run the signals script, load the standard references, read the
target and every one of its bundled resources, apply every **enforceable rule family**, and
end with the verdict and recommendation table. Do not score the four quality dimensions
(discoverability / usability / token efficiency / improvability); those are authoring
trade-offs in skill-creator, not Must-fix gates.

Target skill: [pass the resolved skill name or `SKILL.md` path].
