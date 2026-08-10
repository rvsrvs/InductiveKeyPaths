// Mirror of .claude/workflows/issue-fix-sweep.js — Grok Rhai port.
// Not yet implemented: see .claude/workflows/issue-fix-sweep.js for the canonical implementation.
// Contract: .grok/workflows/README.md
let meta = #{
    name: "issue-fix-sweep",
    description: 'Enumerate open kind:bug entries, sort P0→P3, apply optional priority filter, and return the sorted list. The calling skill drives the per-bug loop — posting a text message before and after each issue-fix Workflow call — so results are visible in the conversation window. Optional args.priority limits to one tier.',
    phases: [
        #{ title: "Enumerate", detail: "run plan-bug-enumerate.sh; extract id+priority via awk; sort P0→P3; apply optional priority filter; return list to skill" },
    ],
};

complete(#{ status: "DISCOVER_ERROR", message: "issue-fix-sweep Rhai mirror is not yet implemented; use the Claude JS harness." });
