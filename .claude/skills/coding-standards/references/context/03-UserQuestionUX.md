# User-question UX (AskUserQuestion contract)

**When:** any skill, workflow-handler, or agent step pauses for a human decision —
including Claude Code `AskUserQuestion`, Grok/CLI chat, Xcode MCP, or other harnesses.

**Why:** free-form multi-question batches force typing, lose recommended defaults, and
block "go back." Structured single-question choice minimizes effort and keeps consent
explicit.

---

## HARD rules (every AskUserQuestion-class pause)

1. **One question at a time.** Never batch free-form multi-question interviews. Finish
   one decision, then the next.
2. **Always offer labelled options** — not an open prompt alone.
3. **Mark one or more options as recommended** (e.g. append `(Recommended)` to the label,
   or put recommended first and say so). Prefer a single clear recommendation when safe.
4. **Always include `Other`** — free-form answer; never trap the user in a closed set.
5. **Always include a way back** when the pause is part of a multi-step interview
   (e.g. `← Back to previous question` or `Cancel / stop interview`). For one-shot
   consent (yes/no gates), `Abort` / `Cancel` is enough if "back" is meaningless.
6. **Minimize typing** — short option labels; put detail in the description/body; default
   to the recommended option when the harness supports a default selection.

## Forbidden

- Asking several free-form questions in one message and waiting for a multi-paragraph reply
- Options without a recommended choice when the skill has a preferred path
- Closed option sets with no `Other`
- Skipping the structured form because the harness is CLI/chat ("just type free-form")

---

## Harness mapping

| Environment | How to present |
|---|---|
| **Claude Code** | Native `AskUserQuestion` tool with `options[]`; recommended first + `(Recommended)`; always include Other (the tool may auto-add Other — still list it if the skill specifies options); one call per question. |
| **Grok / CLI chat** | Same structure in chat: numbered options, mark Recommended, include **Other** and **← Back** (when multi-step). Wait for a short reply (`1`, `2`, or Other text). Do not re-open free-form multi-question batches. |
| **Xcode / GUI MCP** | Prefer the host's structured choice UI if available (picker / alert with buttons). Otherwise the same numbered-option chat contract. Never require multi-field free-form dialogs when choices are known. |
| **Workflow scripts** | Do **not** call AskUserQuestion inside the workflow; return `STOPPED` / a status code and let the **skill** present the structured question in the main session (existing plan-implement pattern). |

---

## Multi-step interviews (e.g. plan-create)

- Ask **one decision per turn**, even when the skill groups topics (Group A, B, …).
- After each answer, briefly confirm capture (one line), then the next question.
- Offer **← Back** to revise the previous answer; **Cancel interview** to stop without writing.
- At the end of the interview, present a **structured confirmation** of the whole summary
  (Accept / Edit one section / Cancel) — still option-based, not free-form rewrite-all.

## Skill-authoring requirement

Any skill that says "ask the user", "interview", or `AskUserQuestion` **must** cite this
file (or restate these HARD rules) and not invent a free-form batch interview.

Example citation:

```markdown
Present via **User-question UX** (`coding-standards` →
`references/context/03-UserQuestionUX.md`): one question, options + Recommended + Other + Back.
```
