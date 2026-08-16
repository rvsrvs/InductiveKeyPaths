// GENERATED FROM session-refine.workflow.yaml — DO NOT EDIT
// emitter: grok.sh 0.3.0   pack: meta   spec sha: 5d5870f
// degraded: parallel → sequential (Rhai has no parallel primitive)
let meta = #{
    name: "session-refine",
    description: "Gather persistent record and synthesize CRUD proposals for memory and skill layer improvements",
    whenToUse: "When the user asks to improve or tune the harness, after a plan phase completes and recurring friction was felt, or when learnings.md has grown and has not been pruned in a while.",
    phases: [
        #{ title: "Gather", detail: "run session-refine-context.sh (persistent record) and session-context-growth.sh (session stats) in parallel" },
        #{ title: "Synthesize", detail: "one agent proposes CRUD operations from the persistent record, the session stats and the session brief" },
    ],
};

let sessionBrief = if args == () || args.sessionBrief == () { "" } else { args.sessionBrief };

let transcript = if args == () || args.transcript == () { "" } else { args.transcript };

let sessionId = if args == () || args.sessionId == () { "" } else { args.sessionId };

let mostRecent = if args == () || args.mostRecent == () { false } else { args.mostRecent };

let synthesize_schema = #{
    "properties": #{
        "proposals": #{
            "items": #{
                "properties": #{
                    "citation": #{ "type": "string" },
                    "confidence": #{ "enum": ["high", "med"], "type": "string" },
                    "content": #{ "type": "string" },
                    "op": #{ "enum": ["CAPTURE", "NEW_MEMORY", "NEW_SKILL", "SDO_FIX", "LANG_GATE"], "type": "string" },
                    "target": #{ "type": "string" },
                },
                "required": ["op", "target", "content", "citation", "confidence"],
                "type": "object",
            },
            "type": "array",
        },
    },
    "required": ["proposals"],
    "type": "object",
};

phase("Gather");

let select_1 = if mostRecent { "--most-recent" } else { "" };
let select_2 = if sessionId != "" { "--session-id \"" + sessionId + "\"" } else { select_1 };
let select_3 = if transcript != "" { "--transcript \"" + transcript + "\"" } else { select_2 };
let record = agent("Run exactly this command:\n\n/opt/homebrew/bin/bash -c 'harness exec session-refine-context.sh'\n\nReturn its output unchanged. Do not decide anything yourself and do not reinterpret it.", #{
    label: "gather:persistent-record",
    phase: "Gather",
    capability_mode: "read",
});
let stats = agent("Run exactly this command:\n\n/opt/homebrew/bin/bash -c 'harness exec session-context-growth.sh " + select_3 + "'\n\nReturn its output unchanged. Do not decide anything yourself and do not reinterpret it.", #{
    label: "gather:session-stats",
    phase: "Gather",
    capability_mode: "read",
});
let gather = [record, stats];

phase("Synthesize");

let select_4 = if sessionBrief != "" { sessionBrief } else { "(No session brief provided — synthesize from persistent record only.)" };
let synthesize = agent("You are a harness synthesis agent. Your job is to propose CRUD operations that improve the\nproject's memory and skill layers based on recurring patterns, friction signals, and the\npersistent record below.\n\n**CRUD schema** — propose only operations from this table:\n\n| op | Target | When to propose |\n|---|---|---|\n| CAPTURE | learnings.md (one-liner lesson) | A non-obvious lesson or correction recurred |\n| NEW_MEMORY | memory/<slug>.md + MEMORY.md pointer | A structured observation with Why/How-to-apply; too long for a one-liner |\n| NEW_SKILL | New skill stub via skill-creator | A recurring judgment task has no skill covering it |\n| SDO_FIX | description: field in an existing skill | A skill description contains a workflow summary, capability list, or nuance clause |\n| LANG_GATE | Issue + gate recommendation | A banned language (Python, zsh, bash3, Perl) appeared in generated scripts or workflow files more than once across sessions |\n\n**Required output fields per proposal:** op, target, content, citation, confidence.\n\n**Confidence assignment rule:**\n- high — requires a direct citation: a RECURRING tag in the recurrence table, an explicit\n  user correction, or a verbatim lesson from the session brief. No citation = not high.\n- med — plausible from context but no direct citation; inference from patterns.\n- Below med — silently drop; do not include.\n\n**CAPTURE vs NEW_MEMORY decision rule:**\n- One-liner (single action-oriented sentence, no longer than 120 characters, no\n  Why/How-to-apply body needed) → CAPTURE (goes into learnings.md)\n- Structured body (needs a Why section, a How-to-apply section, or is longer than one\n  sentence) → NEW_MEMORY (goes into memory/<slug>.md with a MEMORY.md pointer)\n\n**Language compliance sweep** — scan the LEARNINGS and MEMORY INDEX for any mention of\nbanned language violations: Python scripts, zsh scripts, bash3 (#!/bin/bash) shebangs,\nPerl scripts, or workflow files with wrong extensions. For each violation pattern found:\n- If it appears once → CAPTURE (one-liner reminder in learnings.md).\n- If it appears in 2 or more sessions or recurs despite a prior CAPTURE → LANG_GATE: propose\n  filing an issue to tighten the matching pre-commit hook (block-zsh-hazards.sh for\n  zsh/bash3, the scripting-language-policy guard for Python/Perl, a new gate for workflow\n  extensions). Include the specific gate recommendation in content.\n- Assign confidence: high when the citation is a RECURRING tag; med when inferred from a\n  single learning entry.\n\nInclude only confidence: high and confidence: med proposals. Order by confidence descending,\nthen by actionability. Be concrete and evidence-based — do not propose an operation unless\nthe citation supports it.\n\n---\n\nPERSISTENT RECORD:\n" + record.output + "\n\nSESSION STATS (from session-context-growth.sh):\n" + stats.output + "\n\nSESSION BRIEF:\n" + select_4, #{
    label: "synthesis",
    phase: "Synthesize",
    capability_mode: "read",
    output_schema: synthesize_schema,
});
if synthesize == () || !synthesize.success || synthesize.output == () {
    complete(#{ failedAgent: "synthesis", status: "AGENT_ERROR" });
}

complete(#{
    persistentRecord: record.output,
    proposals: synthesize.output.proposals,
    status: "PROPOSALS_READY",
});
