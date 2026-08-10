// Mirror of .claude/workflows/issue-fix-sweep.js — Grok Rhai port.
// Not yet implemented: see .claude/workflows/issue-fix-sweep.js for the canonical implementation.
// Contract: .grok/workflows/README.md
let meta = #{
    name: "issue-fix-sweep",
    description: 'Parse and sort a pre-fetched bug list from args.bugsRaw (raw stdout of plan-bug-enumerate.sh --kind bug). Returns { bugs, totalCount } sorted P0→P3. The calling skill runs the enumeration script via Bash tool and passes stdout here so no agent is needed just to copy script output. Optional args.priority limits to one tier.',
    phases: [
        #{ title: "Parse", detail: "parse pre-fetched TSV from args.bugsRaw; split by priority; sort P0→P3; apply optional priority filter; return list" },
    ],
};

complete(#{ status: "DISCOVER_ERROR", message: "issue-fix-sweep Rhai mirror is not yet implemented; use the Claude JS harness." });
