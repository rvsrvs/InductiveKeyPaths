// Mirror of .claude/workflows/session-audit.js — Grok Rhai port.
// Contract: .grok/workflows/README.md
//
// Host N/A: parallel() fan-out maps to sequential agents (Grok has no concurrency primitive).
// Seven gather agents run sequentially; permission gaps and interrupt audit use auto-detect.
let meta = #{
    name: "session-audit",
    description: "Parallel session-signal gather, then synthesis into prioritized gap findings.",
    when_to_use: "When a session is winding down and you want to surface missed skill invocations, script gaps, permission prompts signaling candidate scripts, or language-policy violations in files generated this session.",
    phases: [
        #{ title: "Gather", detail: "sequential: context growth, permission gaps, subagent audit, inventory, language compliance, LLM-as-script detection, interrupt audit" },
        #{ title: "Analyze", detail: "synthesis agent produces structured gap findings from all gathered signals" },
    ],
};

let gather_schema = #{
    "type": "object", "required": ["output"],
    "properties": #{ "output": #{ "type": "string" } },
};

let findings_schema = #{
    "type": "object",
    "required": ["skillGaps", "scriptGaps", "slowScripts", "permissionGaps", "languageViolations", "interruptedCalls", "topRecommendations", "closedThisSession"],
    "properties": #{
        "skillGaps":           #{ "type": "array" },
        "scriptGaps":          #{ "type": "array" },
        "slowScripts":         #{ "type": "array" },
        "permissionGaps":      #{ "type": "array" },
        "languageViolations":  #{ "type": "array" },
        "interruptedCalls":    #{ "type": "array" },
        "topRecommendations":  #{ "type": "array" },
        "closedThisSession":   #{ "type": "array" },
    },
};

let since        = if args != () && args.since        != () { args.since }        else { "" };
let transcript   = if args != () && args.transcript   != () { args.transcript }   else { "" };
let session_id   = if args != () && args.sessionId    != () { args.sessionId }    else { "" };
let most_recent  = if args != () && args.mostRecent   != () { args.mostRecent }   else { false };
let since_minutes = if args != () && args.sinceMinutes != () { args.sinceMinutes.to_string() } else { "90" };
let since_flag      = if since      != "" { "--since \"" + since + "\"" }              else { "" };
let transcript_flag = if transcript != "" { "--transcript \"" + transcript + "\"" }    else { "" };
let session_id_flag = if session_id != "" { "--session-id \"" + session_id + "\"" }    else { "" };
let most_recent_flag = if most_recent { "--most-recent" }                               else { "" };
// Priority: explicit transcript > session-id > most-recent > auto-detect (matches JS logic)
let context_growth_flag =
    if transcript != "" { transcript_flag }
    else if session_id != "" { session_id_flag }
    else if most_recent { most_recent_flag }
    else { "" };

phase("Gather");

let ctx_result = agent(
    "Run this with /opt/homebrew/bin/bash and return ONLY the raw stdout as the output field:\n\nREPO=\"$(git rev-parse --show-toplevel)\"\n/opt/homebrew/bin/bash \"$REPO/.claude/scripts/session-context-growth.sh\" " + context_growth_flag,
    #{ label: "context-growth", output_schema: gather_schema }
);

let perm_result = agent(
    "Run this with /opt/homebrew/bin/bash and return ONLY the raw stdout as the output field:\n\nREPO=\"$(git rev-parse --show-toplevel)\"\n/opt/homebrew/bin/bash \"$REPO/.claude/skills/session-audit/scripts/session-permission-gaps.sh\" " + context_growth_flag + " 2>&1 || true",
    #{ label: "permission-gaps", output_schema: gather_schema }
);
let perm_output = if perm_result != () && perm_result.success && perm_result.output != () { perm_result.output.output } else { "(permission gaps unavailable)" };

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

let int_result = agent(
    "Run this with /opt/homebrew/bin/bash and return ONLY the raw stdout as the output field:\n\nREPO=\"$(git rev-parse --show-toplevel)\"\n/opt/homebrew/bin/bash \"$REPO/.claude/skills/session-audit/scripts/session-interrupt-audit.sh\" " + context_growth_flag + " 2>&1 || true",
    #{ label: "interrupt-audit", output_schema: gather_schema }
);

let context_growth      = if ctx_result  != () && ctx_result.success  && ctx_result.output  != () { ctx_result.output.output  } else { "(context growth unavailable)" };
let subagent_audit      = if sub_result  != () && sub_result.success  && sub_result.output  != () { sub_result.output.output  } else { "(subagent audit unavailable)" };
let inventory           = inv_result.output.output;
let language_compliance = if lang_result != () && lang_result.success && lang_result.output != () { lang_result.output.output } else { "(language compliance scan unavailable)" };
let could_be_scripted   = if llm_result  != () && llm_result.success  && llm_result.output  != () { llm_result.output.output  } else { "(LLM-as-script detection unavailable)" };
let interrupt_audit     = if int_result  != () && int_result.success  && int_result.output  != () { int_result.output.output  } else { "(interrupt audit unavailable)" };

phase("Analyze");

let prompt = "Audit a work session for gaps in skill and script usage. Evidence-based only.\n\n";
prompt += "Category 1 — Skill bypass gaps. Category 2 — Script bypass gaps. ";
prompt += "Category 3 — Slow scripts. Category 4 — Interrupt exposure gaps (from INTERRUPT AUDIT: INTERRUPTED_APPROVED or UNLISTED_FAST with count >= 2; classify SCRIPT_CANDIDATE or ALLOWLIST_CANDIDATE; INTERRUPTED_DENIED = INVESTIGATE; use PERMISSION GAPS as complementary signal). ";
prompt += "Category 5 — Language compliance violations.\n\n";
prompt += "Top recommendations: top 1-2 by rank: language violations > permission SCRIPT_CANDIDATEs > skill gaps > script gaps > slow scripts.\n\n";
prompt += "---\nCONTEXT GROWTH:\n" + context_growth + "\n\n";
prompt += "INVENTORY:\n" + inventory + "\n\n";
prompt += "PERMISSION GAPS:\n" + perm_output + "\n\n";
prompt += "INTERRUPT AUDIT:\n" + interrupt_audit + "\n\n";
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
    interruptAudit:     interrupt_audit,
    subagentAudit:      subagent_audit,
    inventory:          inventory,
    languageCompliance: language_compliance,
    couldBeScripted:    could_be_scripted,
    findings:           findings.output,
});
