// Mirror of .claude/workflows/issue-fix-sweep.js — Grok Rhai port.
// Not yet implemented: see .claude/workflows/issue-fix-sweep.js for the canonical implementation.
// Contract: .grok/workflows/README.md
let meta = #{
    name: "issue-fix-sweep",
    description: 'Enumerate open kind:bug entries, sort P0→P3, and process each via the issue-fix sub-workflow — logging each result immediately. Already-closed bugs disappear from enumeration, so re-invoking naturally resumes from the first still-open bug. Optional args.priority limits to one tier.',
    phases: [
        #{ title: "Enumerate", detail: "run plan-bug-enumerate.sh; extract id+priority via awk; sort P0→P3; apply optional priority filter" },
        #{ title: "Fix",       detail: "for each bug call workflow(issue-fix); log result immediately; accumulate counts" },
    ],
};

complete(#{ status: "DISCOVER_ERROR", message: "issue-fix-sweep Rhai mirror is not yet implemented; use the Claude JS harness." });
