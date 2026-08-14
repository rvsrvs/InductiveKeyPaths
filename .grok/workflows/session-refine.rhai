// Mirror of .claude/workflows/session-refine.js — Grok Rhai port.
// Contract: .grok/workflows/README.md
//
// Host N/A: Gather and Synthesize run sequentially (Grok has no concurrency primitive;
// Synthesize depends on Gather output anyway — pipeline ordering is preserved).
// validate_only: N/A — no validate_only path; dry-run residual is manual (invoke with a
// minimal sessionBrief and no memory/ directory to exercise the gather→synthesize chain
// without applying any changes).
let meta = #{
    name: "session-refine",
    description: "Gather persistent record and synthesize CRUD proposals for memory and skill layer improvements",
    when_to_use: "When the user asks to improve or tune the harness, after a plan phase completes and recurring friction was felt, or when learnings.md has grown and has not been pruned in a while.",
    phases: [
        #{ title: "Gather",    detail: "run session-refine-context.sh — learnings, recurrence table, memory index, skill descriptions" },
        #{ title: "Synthesize", detail: "synthesis agent proposes CRUD operations from persistent record and session brief" },
    ],
};

let context_schema = #{
    "type": "object", "required": ["output"],
    "properties": #{ "output": #{ "type": "string" } },
};

let proposals_schema = #{
    "type": "object",
    "required": ["proposals"],
    "properties": #{
        "proposals": #{
            "type": "array",
            "items": #{
                "type": "object",
                "required": ["op", "target", "content", "citation", "confidence"],
                "properties": #{
                    "op":         #{ "type": "string", "enum": ["CAPTURE", "NEW_MEMORY", "NEW_SKILL", "SDO_FIX", "LANG_GATE"] },
                    "target":     #{ "type": "string" },
                    "content":    #{ "type": "string" },
                    "citation":   #{ "type": "string" },
                    "confidence": #{ "type": "string", "enum": ["high", "med"] },
                },
            },
        },
    },
};

let session_brief = if args != () && args.sessionBrief != () { args.sessionBrief } else { "" };

phase("Gather");

let ctx_result = agent(
    "Run this with /opt/homebrew/bin/bash and return ONLY the raw stdout as the output field:\n\nREPO=\"$(git rev-parse --show-toplevel)\"\n/opt/homebrew/bin/bash \"$REPO/.claude/skills/session-refine/scripts/session-refine-context.sh\"",
    #{ label: "gather", output_schema: context_schema }
);

if ctx_result == () || !ctx_result.success || ctx_result.output == () {
    complete(#{ status: "AGENT_ERROR", failedAgent: "gather" });
}

let persistent_record = ctx_result.output.output;

phase("Synthesize");

let brief_section = if session_brief != "" {
    "SESSION BRIEF:\n" + session_brief
} else {
    "(No session brief provided — synthesize from persistent record only.)"
};

let prompt = "You are a harness synthesis agent. Propose CRUD operations to improve memory and skill layers.\n\n";
prompt += "op enum: CAPTURE | NEW_MEMORY | NEW_SKILL | SDO_FIX | LANG_GATE. ";
prompt += "Required fields: op, target, content, citation, confidence (high|med). ";
prompt += "Confidence: high requires a direct citation (RECURRING tag, user correction, session brief verbatim). ";
prompt += "med = inferred from patterns. Below med = drop silently.\n\n";
prompt += "CAPTURE vs NEW_MEMORY: one-liner ≤120 chars → CAPTURE; structured body with Why/How-to-apply → NEW_MEMORY.\n\n";
prompt += "Language compliance sweep: scan LEARNINGS and MEMORY INDEX for banned languages (Python, zsh, bash3, Perl, wrong workflow extension). ";
prompt += "Once → CAPTURE; 2+ sessions or recurs after CAPTURE → LANG_GATE with gate recommendation.\n\n";
prompt += "Include only high and med confidence proposals. Order by confidence descending, then by actionability. Be concrete and evidence-based — do not propose an operation unless the citation supports it.\n\n";
prompt += "---\nPERSISTENT RECORD:\n" + persistent_record + "\n\n" + brief_section;

let props_result = agent(prompt, #{ label: "synthesis", output_schema: proposals_schema });

if props_result == () || !props_result.success || props_result.output == () {
    complete(#{ status: "AGENT_ERROR", failedAgent: "synthesis" });
}

complete(#{
    status:          "PROPOSALS_READY",
    persistentRecord: persistent_record,
    proposals:       props_result.output.proposals,
});
