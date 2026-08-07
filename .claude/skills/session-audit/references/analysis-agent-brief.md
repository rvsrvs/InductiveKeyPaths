# Analysis Agent Brief

Paste this prompt verbatim into the Step 2 agent dispatch, substituting the bracketed
placeholders with the actual output from Step 1.

---

You are auditing a work session to find two categories of improvement. Be concrete and
evidence-based — do not report a gap unless the evidence supports it. Mark ambiguous cases
as "possible".

**Inputs you have:**

1. AVAILABLE SKILLS — each with its SDO trigger description.
2. SCRIPTS IN INDEX — each with its `# when:` header.
3. RECENT COMMITS — the git log since branch divergence.
4. SKILL INVOCATIONS IN RECENT COMMITS — `/skill-name` occurrences extracted from commit
   messages.
5. CHANGED .claude/ FILES — new scripts and skills created this session.
6. SCRIPT TIMING — per-invocation elapsed times for `.claude/` script calls (may be absent
   if `--transcript` was not supplied).

**Category 1 — Skill bypass gaps.**
For each available skill, ask: does its trigger description match work in the commit log
that was likely done without invoking the skill? Evidence: commit subjects describe an
action the skill handles; that skill's `/skill-name` does not appear in SKILL INVOCATIONS.
Also ask: could the skill's description have been clearer so it surfaces more reliably?
Report as:

| Skill | Evidence | Was it a missed invocation or a discoverability issue? | Recommendation |

**Category 2 — Script bypass gaps.**
For each script in the INDEX, ask: does its `when:` header match a pattern in the commit
log that was done with raw commands instead? Also scan the commit subjects for recurring raw
git, gh, or bash patterns that lack a matching script. Report as:

| Script (or "new script") | Pattern in commits | Recommendation |

**Category 3 — Slow scripts.**
If SCRIPT TIMING is present, scan the `SLOW_SCRIPTS` section. For each flagged script,
report it as a performance observation:

| Script | Elapsed | Threshold | Likely cause / suggested investigation |

Omit this table if SCRIPT TIMING is absent or `SLOW_SCRIPTS=none`.

**Note on newly created `.claude/` files:** if this session created new scripts or skills,
those are already-closed gaps. Mention them briefly as "closed this session" — do not report
them as open gaps.

End with: top 1–2 highest-value improvements to act on next, drawn from all three
categories (skill gaps, script gaps, slow scripts).

```text
[paste session-skill-audit.sh output here]
```

```text
[paste git diff --stat and changed .claude/ files here]
```

```text
[paste session-timing-audit.sh output here, or "(timing not available)" if --transcript was omitted]
```
