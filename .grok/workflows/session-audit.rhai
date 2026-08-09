// Mirror of .claude/workflows/session-audit.js — Grok Rhai port.
// Contract: .grok/workflows/README.md
//
// Host N/A: parallel() fan-out maps to sequential agents (Grok has no concurrency primitive).
// Six gather agents run sequentially; transcript arg is optional — permission gaps skipped if absent.
let meta = #{
    name: "session-audit",
    description: "When a session is winding down and you want to surface missed skill invocations, script gaps, permission prompts signaling candidate scripts, or language-policy violations in files generated this session.",
    whenToUse: "When a session is winding down and you want to surface missed skill invocations, script gaps, permission prompts signaling candidate scripts, or language-policy violations in files generated this session.",
    phases: [
        #{ title: "Gather", detail: "sequential: context growth, permission gaps, subagent audit, inventory, language compliance, LLM-as-script detection" },
        #{ title: "Analyze", detail: "synthesis agent produces structured gap findings from all gathered signals" },
    ],
};

let gather_schema = #{
    "type": "object", "required": ["output"],
    "properties": #{ "output": #{ "type": "string" } },
};

let findings_schema = #{
    "type": "object",
    "required": ["skillGaps", "scriptGaps", "slowScripts", "permissionGaps", "languageViolations", "topRecommendations", "closedThisSession"],
    "properties": #{
        "skillGaps":           #{ "type": "array" },
        "scriptGaps":          #{ "type": "array" },
        "slowScripts":         #{ "type": "array" },
        "permissionGaps":      #{ "type": "array" },
        "languageViolations":  #{ "type": "array" },
        "topRecommendations":  #{ "type": "array" },
        "closedThisSession":   #{ "type": "array" },
    },
};

let since        = if args != () && args.since        != () { args.since }        else { "" };
let transcript   = if args != () && args.transcript   != () { args.transcript }   else { "" };
let since_minutes = if args != () && args.sinceMinutes != () { args.sinceMinutes.to_string() } else { "90" };
let since_flag      = if since      != "" { "--since \"" + since + "\"" }           else { "" };
let transcript_flag = if transcript != "" { "--transcript \"" + transcript + "\"" } else { "" };

phase("Gather");

let ctx_result = agent(
    "Run this with /opt/homebrew/bin/bash and return ONLY the raw stdout as the output field:\n\nREPO=\"$(git rev-parse --show-toplevel)\"\n/opt/homebrew/bin/bash \"$REPO/.claude/scripts/session-context-growth.sh\"",
    #{ label: "context-growth", output_schema: gather_schema }
);

let perm_output = if transcript != "" {
    let r = agent(
        "Run this with /opt/homebrew/bin/bash and return ONLY the raw stdout as the output field:\n\nREPO=\"$(git rev-parse --show-toplevel)\"\n/opt/homebrew/bin/bash \"$REPO/.claude/skills/session-audit/scripts/session-permission-gaps.sh\" " + transcript_flag,
        #{ label: "permission-gaps", output_schema: gather_schema }
    );
    if r != () && r.success && r.output != () { r.output.output } else { "(permission gaps unavailable)" }
} else {
    "(transcript not supplied — permission gaps not available)"
};

let sub_result = agent(
    "Run this with /opt/homebrew/bin/bash and return ONLY the raw stdout as the output field:\n\nREPO=\"$(git rev-parse --show-toplevel)\"\n/opt/homebrew/bin/bash \"$REPO/.claude/scripts/session-subagent-audit.sh\" --since-minutes " + since_minutes + " --sidechains",
    #{ label: "subagent-audit", output_schema: gather_schema }
);

let inv_result = agent(
    "Run this with /opt/homebrew/bin/bash and return ONLY the raw stdout as the output field:\n\nREPO=\"$(git rev-parse --show-toplevel)\"\n/opt/homebrew/bin/bash \"$REPO/.claude/scripts/session-skill-audit.sh\" " + since_flag + "\n/opt/homebrew/bin/bash \"$REPO/.claude/skills/session-audit/scripts/session-work-surface.sh\"\n" + (if transcript_flag != "" { "/opt/homebrew/bin/bash \"$REPO/.claude/skills/session-audit/scripts/session-timing-audit.sh\" " + transcript_flag } else { "" }),
    #{ label: "inventory", output_schema: gather_schema }
);

if inv_result == () || !inv_result.success || inv_result.output == () {
    complete(#{ status: "AGENT_ERROR", failedAgent: "inventory" });
}

let lang_result = agent(
    "Run this with /opt/homebrew/bin/bash and return ONLY the raw stdout as the output field:\n\nREPO=\"$(git rev-parse --show-toplevel)\"\n/opt/homebrew/bin/bash \"$REPO/.claude/skills/session-audit/scripts/session-language-compliance.sh\"",
    #{ label: "language-compliance", output_schema: gather_schema }
);

let llm_result = agent(
    "Run this with /opt/homebrew/bin/bash and return ONLY the raw stdout as the output field:\n\nREPO=\"$(git rev-parse --show-toplevel)\"\n/opt/homebrew/bin/bash \"$REPO/.claude/scripts/detect-deterministic-llm.sh\"\n/opt/homebrew/bin/bash \"$REPO/.claude/skills/session-audit/tests/run-tests.sh\"",
    #{ label: "llm-detection", output_schema: gather_schema }
);

let context_growth      = if ctx_result  != () && ctx_result.success  && ctx_result.output  != () { ctx_result.output.output  } else { "(context growth unavailable)" };
let subagent_audit      = if sub_result  != () && sub_result.success  && sub_result.output  != () { sub_result.output.output  } else { "(subagent audit unavailable)" };
let inventory           = inv_result.output.output;
let language_compliance = if lang_result != () && lang_result.success && lang_result.output != () { lang_result.output.output } else { "(language compliance scan unavailable)" };
let could_be_scripted   = if llm_result  != () && llm_result.success  && llm_result.output  != () { llm_result.output.output  } else { "(LLM-as-script detection unavailable)" };

phase("Analyze");

let prompt = "Audit a work session for gaps in skill and script usage. Evidence-based only.\n\n";
prompt += "Category 1 — Skill bypass gaps. Category 2 — Script bypass gaps. ";
prompt += "Category 3 — Slow scripts. Category 4 — Permission exposure gaps. ";
prompt += "Category 5 — Language compliance violations.\n\n";
prompt += "Top recommendations: top 1-2 by rank: language violations > permission SCRIPT_CANDIDATEs > skill gaps > script gaps > slow scripts.\n\n";
prompt += "---\nCONTEXT GROWTH:\n" + context_growth + "\n\n";
prompt += "INVENTORY:\n" + inventory + "\n\n";
prompt += "PERMISSION GAPS:\n" + perm_output + "\n\n";
prompt += "LANGUAGE COMPLIANCE:\n" + language_compliance + "\n\n";
prompt += "COULD_BE_SCRIPTED DETECTION:\n" + could_be_scripted + "\n\n";
prompt += "SUBAGENT AUDIT:\n" + subagent_audit;

let findings = agent(prompt, #{ label: "analysis", output_schema: findings_schema });

if findings == () || !findings.success || findings.output == () {
    complete(#{ status: "AGENT_ERROR", failedAgent: "analysis" });
}

complete(#{
    status: "COMPLETE",
    contextGrowth:      context_growth,
    permissionGaps:     perm_output,
    subagentAudit:      subagent_audit,
    inventory:          inventory,
    languageCompliance: language_compliance,
    couldBeScripted:    could_be_scripted,
    findings:           findings.output,
});
