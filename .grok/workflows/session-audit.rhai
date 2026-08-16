// GENERATED FROM session-audit.workflow.yaml — DO NOT EDIT
// emitter: grok.sh 0.3.0   pack: meta   spec sha: 610447f
// degraded: parallel → sequential (Rhai has no parallel primitive)
let meta = #{
    name: "session-audit",
    description: "Parallel session-signal gather, then synthesis into prioritized gap findings.",
    whenToUse: "When a session is winding down and you want to surface missed skill invocations, script gaps, permission prompts signaling candidate scripts, or language-policy violations in files generated this session.",
    phases: [
        #{ title: "Gather", detail: "parallel: context growth, permission gaps, subagent audit, inventory, language compliance, LLM-as-script detection, interrupt audit" },
        #{ title: "Analyze", detail: "synthesis agent produces structured gap findings from all gathered signals" },
    ],
};

let since = if args == () || args.since == () { "" } else { args.since };

let transcript = if args == () || args.transcript == () { "" } else { args.transcript };

let sessionId = if args == () || args.sessionId == () { "" } else { args.sessionId };

let mostRecent = if args == () || args.mostRecent == () { false } else { args.mostRecent };

let analyze_schema = #{
    "properties": #{
        "closedThisSession": #{ "items": #{ "type": "string" }, "type": "array" },
        "interruptedCalls": #{
            "items": #{
                "properties": #{
                    "classification": #{
                        "enum": [
                            "INTERRUPTED_APPROVED",
                            "INTERRUPTED_DENIED",
                            "UNLISTED_FAST",
                            "ALLOWLISTED",
                            "BYPASS",
                            "UNKNOWN_TIMING",
                        ],
                        "type": "string",
                    },
                    "command": #{ "type": "string" },
                    "count": #{ "type": "number" },
                    "deltaMsAvg": #{ "type": "number" },
                    "recommendedFix": #{ "type": "string" },
                    "toolName": #{ "type": "string" },
                },
                "required": ["toolName", "command", "classification", "count", "recommendedFix"],
                "type": "object",
            },
            "type": "array",
        },
        "languageViolations": #{
            "items": #{
                "properties": #{
                    "file": #{ "type": "string" },
                    "gate": #{ "type": "string" },
                    "requiredForm": #{ "type": "string" },
                    "violationType": #{ "type": "string" },
                },
                "required": ["file", "violationType", "requiredForm", "gate"],
                "type": "object",
            },
            "type": "array",
        },
        "permissionGaps": #{
            "items": #{
                "properties": #{
                    "classification": #{ "enum": ["SCRIPT_CANDIDATE", "ALLOWLIST_CANDIDATE", "ALLOWED"], "type": "string" },
                    "command": #{ "type": "string" },
                    "count": #{ "type": "number" },
                    "recommendedFix": #{ "type": "string" },
                },
                "required": ["command", "count", "classification", "recommendedFix"],
                "type": "object",
            },
            "type": "array",
        },
        "scriptGaps": #{
            "items": #{
                "properties": #{
                    "pattern": #{ "type": "string" },
                    "recommendation": #{ "type": "string" },
                    "script": #{ "type": "string" },
                },
                "required": ["script", "pattern", "recommendation"],
                "type": "object",
            },
            "type": "array",
        },
        "skillGaps": #{
            "items": #{
                "properties": #{
                    "evidence": #{ "type": "string" },
                    "recommendation": #{ "type": "string" },
                    "skill": #{ "type": "string" },
                    "verdict": #{ "enum": ["missed-invocation", "discoverability-issue", "possible"], "type": "string" },
                },
                "required": ["skill", "evidence", "verdict", "recommendation"],
                "type": "object",
            },
            "type": "array",
        },
        "slowScripts": #{
            "items": #{
                "properties": #{
                    "cause": #{ "type": "string" },
                    "elapsed": #{ "type": "string" },
                    "script": #{ "type": "string" },
                    "threshold": #{ "type": "string" },
                },
                "required": ["script", "elapsed", "threshold", "cause"],
                "type": "object",
            },
            "type": "array",
        },
        "topRecommendations": #{ "items": #{ "type": "string" }, "maxItems": 2, "type": "array" },
    },
    "required": [
        "skillGaps",
        "scriptGaps",
        "slowScripts",
        "permissionGaps",
        "languageViolations",
        "interruptedCalls",
        "topRecommendations",
        "closedThisSession",
    ],
    "type": "object",
};

phase("Gather");

let select_1 = if mostRecent { "--most-recent" } else { "" };
let select_2 = if sessionId != "" { "--session-id \"" + sessionId + "\"" } else { select_1 };
let select_3 = if transcript != "" { "--transcript \"" + transcript + "\"" } else { select_2 };
let select_4 = if since != "" { "--since \"" + since + "\"" } else { "" };
let select_5 = if transcript != "" { "--transcript \"" + transcript + "\"" } else { "" };
let context_growth = agent("Run exactly this command:\n\n/opt/homebrew/bin/bash -c 'harness exec session-context-growth.sh " + select_3 + "'\n\nReturn its output unchanged. Do not decide anything yourself and do not reinterpret it.", #{
    label: "context-growth",
    phase: "Gather",
    capability_mode: "read",
});
let permission_gaps = agent("Run exactly this command:\n\n/opt/homebrew/bin/bash -c 'harness exec session-permission-gaps.sh " + select_3 + "'\n\nReturn its output unchanged. Do not decide anything yourself and do not reinterpret it.", #{
    label: "permission-gaps",
    phase: "Gather",
    capability_mode: "read",
});
let subagent_audit = agent("Run exactly this command:\n\n/opt/homebrew/bin/bash -c 'harness exec session-subagent-audit.sh --since-minutes 90 --sidechains'\n\nReturn its output unchanged. Do not decide anything yourself and do not reinterpret it.", #{
    label: "subagent-audit",
    phase: "Gather",
    capability_mode: "read",
});
let skill_audit = agent("Run exactly this command:\n\n/opt/homebrew/bin/bash -c 'harness exec session-skill-audit.sh " + select_4 + "'\n\nReturn its output unchanged. Do not decide anything yourself and do not reinterpret it.", #{
    label: "inventory:skills",
    phase: "Gather",
    capability_mode: "read",
});
let work_surface = agent("Run exactly this command:\n\n/opt/homebrew/bin/bash -c 'harness exec session-work-surface.sh'\n\nReturn its output unchanged. Do not decide anything yourself and do not reinterpret it.", #{
    label: "inventory:work-surface",
    phase: "Gather",
    capability_mode: "read",
});
let timing = agent("Run exactly this command:\n\n/opt/homebrew/bin/bash -c 'harness exec session-timing-audit.sh " + select_5 + "'\n\nReturn its output unchanged. Do not decide anything yourself and do not reinterpret it.", #{
    label: "inventory:timing",
    phase: "Gather",
    capability_mode: "read",
});
let language_compliance = agent("Run exactly this command:\n\n/opt/homebrew/bin/bash -c 'harness exec session-language-compliance.sh'\n\nReturn its output unchanged. Do not decide anything yourself and do not reinterpret it.", #{
    label: "language-compliance",
    phase: "Gather",
    capability_mode: "read",
});
let llm_detection = agent("Run exactly this command:\n\n/opt/homebrew/bin/bash -c 'harness exec detect-deterministic-llm.sh'\n\nReturn its output unchanged. Do not decide anything yourself and do not reinterpret it.", #{
    label: "llm-detection",
    phase: "Gather",
    capability_mode: "read",
});
let interrupt_audit = agent("Run exactly this command:\n\n/opt/homebrew/bin/bash -c 'harness exec session-interrupt-audit.sh " + select_3 + "'\n\nReturn its output unchanged. Do not decide anything yourself and do not reinterpret it.", #{
    label: "interrupt-audit",
    phase: "Gather",
    capability_mode: "read",
});
let gather = [context_growth, permission_gaps, subagent_audit, skill_audit, work_surface, timing, language_compliance, llm_detection, interrupt_audit];
if context_growth == () || !context_growth.success || context_growth.output == () {
    context_growth = #{ success: true, output: "(context growth unavailable)" };
}
if permission_gaps == () || !permission_gaps.success || permission_gaps.output == () {
    permission_gaps = #{ success: true, output: "(permission gaps unavailable)" };
}
if subagent_audit == () || !subagent_audit.success || subagent_audit.output == () {
    subagent_audit = #{ success: true, output: "(subagent audit unavailable)" };
}
if skill_audit == () || !skill_audit.success || skill_audit.output == () {
    skill_audit = #{ success: true, output: "(skill inventory unavailable)" };
}
if work_surface == () || !work_surface.success || work_surface.output == () {
    work_surface = #{ success: true, output: "(work surface unavailable)" };
}
if timing == () || !timing.success || timing.output == () {
    timing = #{ success: true, output: "(timing audit unavailable)" };
}
if language_compliance == () || !language_compliance.success || language_compliance.output == () {
    language_compliance = #{ success: true, output: "(language compliance scan unavailable)" };
}
if llm_detection == () || !llm_detection.success || llm_detection.output == () {
    llm_detection = #{ success: true, output: "(LLM-as-script detection unavailable)" };
}
if interrupt_audit == () || !interrupt_audit.success || interrupt_audit.output == () {
    interrupt_audit = #{ success: true, output: "(interrupt audit unavailable)" };
}

phase("Analyze");

let analyze = agent("You are auditing a work session to find gaps in skill and script usage. Be concrete and\nevidence-based — do not report a gap unless the evidence supports it. Mark ambiguous cases\nas \"possible\".\n\n**Category 1 — Skill bypass gaps.** For each available skill (from INVENTORY), ask: does its\ntrigger description match work in the commit log that was likely done without invoking the\nskill? Evidence: commit subjects describe an action the skill handles; that skill's\n/skill-name does not appear in SKILL INVOCATIONS. Verdict must be one of:\nmissed-invocation, discoverability-issue, possible.\n\n**Category 2 — Script bypass gaps.** For each script in the INDEX (from INVENTORY), ask:\ndoes its \"when:\" header match a pattern in the commit log that was done with raw commands\ninstead? Also scan for recurring raw git/gh/bash patterns lacking a matching script.\n\n**Category 3 — Slow scripts.** Scan the SLOW_SCRIPTS section of TIMING. Report each flagged\nscript with its elapsed time, threshold, and likely cause.\n\n**Category 4 — Interrupt exposure gaps.** From INTERRUPT AUDIT, identify calls classified\nas INTERRUPTED_APPROVED or UNLISTED_FAST with count >= 2. Classify each as\nSCRIPT_CANDIDATE (multi-line or deterministic/reusable) or ALLOWLIST_CANDIDATE\n(short, simple, safe to pre-approve). INTERRUPTED_DENIED entries are noted but classified\nas INVESTIGATE. Use PERMISSION GAPS as a complementary signal for calls that were unlisted\nregardless of interrupt status.\n\n**Category 5 — Language compliance violations.** From LANGUAGE COMPLIANCE, report every\nviolation with the gate that should have caught it (block-zsh-hazards.sh for zsh/env-bash;\nthe scripting-language-policy guard for Python/Perl; neither for workflow extension\nviolations).\n\n**Top recommendations:** exactly the top 1–2 highest-value improvements, ranked:\nlanguage violations > permission SCRIPT_CANDIDATEs > skill gaps > script gaps > slow scripts.\n\n**Closed this session:** list any new scripts or skills that appear in the work surface as\nalready-closed gaps. Do not report these as open gaps.\n\n---\n\nCONTEXT GROWTH:\n" + context_growth.output + "\n\nINVENTORY — SKILLS AND SCRIPTS:\n" + skill_audit.output + "\n\nINVENTORY — WORK SURFACE:\n" + work_surface.output + "\n\nTIMING:\n" + timing.output + "\n\nPERMISSION GAPS:\n" + permission_gaps.output + "\n\nINTERRUPT AUDIT:\n" + interrupt_audit.output + "\n\nLANGUAGE COMPLIANCE:\n" + language_compliance.output + "\n\nCOULD_BE_SCRIPTED DETECTION:\n" + llm_detection.output + "\n\nSUBAGENT AUDIT:\n" + subagent_audit.output, #{
    label: "analysis",
    phase: "Analyze",
    capability_mode: "read",
    output_schema: analyze_schema,
});
if analyze == () || !analyze.success || analyze.output == () {
    complete(#{ failedAgent: "analysis", status: "AGENT_ERROR" });
}

complete(#{
    contextGrowth: context_growth.output,
    couldBeScripted: llm_detection.output,
    findings: analyze.output,
    interruptAudit: interrupt_audit.output,
    languageCompliance: language_compliance.output,
    permissionGaps: permission_gaps.output,
    skillAudit: skill_audit.output,
    status: "COMPLETE",
    subagentAudit: subagent_audit.output,
    timing: timing.output,
    workSurface: work_surface.output,
});
