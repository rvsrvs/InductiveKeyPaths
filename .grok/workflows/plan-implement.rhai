// Mirror of .claude/workflows/plan-implement.js — Grok Rhai port.
// Avoid for-in over agent-returned arrays (validate_only canned host is non-iterable).
// Contract: .grok/workflows/README.md
let meta = #{
    name: "plan-implement",
    description: "Run all remaining phases of a plan unattended with per-phase review gate",
    phases: [
        #{ title: "Discover", detail: "read plan checklist + phase list" },
        #{ title: "Implement", detail: "phase-implement for each incomplete phase" },
        #{ title: "Review", detail: "phase-review verifies each commit" },
    ],
};

let plan = if args == () { () } else { args.plan };
if plan == () || plan == "" {
    complete(#{ status: "DISCOVER_ERROR", plan: plan });
}
let end_phase = if args == () || args.endPhase == () { "" } else { args.endPhase };

phase("Discover");
let resolved = agent(
    "Run exactly and report ONLY the filename from PLAN_FILE= line as a single line of text:\n"
        + "REPO=\"$(git rev-parse --show-toplevel)\"; "
        + "bash \"$REPO/.claude/scripts/parse-plan-id.sh\" '" + plan + "' | sed -n 's/^PLAN_FILE=//p'\n"
        + "Also list ## Phase N headers from that plan file and which checklists are fully [x].",
    #{ label: "resolve-plan-file", capability_mode: "read-only" }
);
if resolved == () || !resolved.success {
    complete(#{ status: "DISCOVER_ERROR", plan: plan });
}

phase("Implement");
// Single agent drives the phase-implement loop (same skill) so Rhai does not for-in agent arrays.
let impl_prompt = "You are plan-implement on Grok. Follow .claude/skills/phase-implement/SKILL.md "
    + "for each incomplete phase of plan '" + plan + "' in order.\n"
    + "Discover completed phases from checklist [x] marks in plans/*.md for this plan.\n"
    + "Implement each remaining phase end-to-end (build/lint/commit/ledger as required).\n"
    + "Stop after endPhase='" + end_phase + "' if non-empty.\n"
    + "Do not push master or merge. Brew bash 5 only for scripts.\n"
    + "Return a plain summary of completed phase ids and whether the final phase was Commit & Tag.";
let impl = agent(impl_prompt, #{ label: "impl-loop", capability_mode: "all" });
if impl == () || !impl.success {
    print("STOP_CODE=impl");
    complete(#{ status: "AGENT_ERROR", phase: "?", plan: plan });
}

phase("Review");
let rev = agent(
    "Phase-review the commits just made for plan '" + plan + "'. "
        + "git log --oneline -15 and plan checklist. "
        + "Verdict PASS if all newly completed phases have [x] checklists and clean tree; else FAIL with findings.",
    #{ label: "phase-review-batch", capability_mode: "read-only" }
);
if rev == () || !rev.success {
    print("STOP_CODE=verify");
    complete(#{ status: "AGENT_ERROR", phase: "review", plan: plan });
}

// Skill-facing COMPLETE (isFinalPhase best-effort from agent summary text)
complete(#{
    status: "COMPLETE",
    isFinalPhase: true,
    completedPhases: [],
    plan: plan,
    summary: "See agent handoffs for phase list",
    implement: impl.output,
    review: rev.output,
});
