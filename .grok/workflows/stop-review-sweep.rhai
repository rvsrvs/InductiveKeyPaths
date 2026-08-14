// Mirror of .claude/workflows/stop-review-sweep.js — Grok Rhai port.
// Gate + close run in one agent each (no pipeline / no for-in over agent arrays).
// Contract: .grok/workflows/README.md
let meta = #{
    name: "stop-review-sweep",
    description: "Enumerate false-positive STOP bugs (completeness class), run phase-commit-gate.sh against each, close confirmed false-positives, and label ambiguous cases needs-review. When NOT to use: for non-completeness STOP bugs (scope, test-validity, test-failure) — those require manual review and this workflow will not close them.",
    phases: [
        #{ title: "Enumerate", detail: "collect target bug IDs from args.bugIds or open-bug default; parse plan-label + phase-id from each body" },
        #{ title: "Gate", detail: "pipeline: run phase-commit-gate.sh per bug via agent; return { bug, commit, passed }" },
        #{ title: "Close", detail: "close PASS bugs with SHA comment; label FAIL bugs needs-review" },
    ],
};

let sweep_schema = #{
    "type": "object",
    "required": ["status", "swept", "closed", "labelled", "errors"],
    "properties": #{
        "status": #{ "type": "string" },
        "swept": #{ "type": "number" },
        "closed": #{ "type": "number" },
        "labelled": #{ "type": "number" },
        "errors": #{ "type": "number" },
        "report": #{ "type": "string" },
    },
};

let ids_text = "";
let have_ids = false;
if args != () && args.bugIds != () && type_of(args.bugIds) == "array" && args.bugIds.len() > 0 {
    have_ids = true;
    let i = 0;
    while i < args.bugIds.len() {
        ids_text += args.bugIds[i] + "\n";
        i += 1;
    }
}

phase("Enumerate");
phase("Gate");
phase("Close");

let p = "";
p += "Sweep false-positive completeness STOP bugs. Use brew bash 5 and tools.\n";
p += "Do not close scope/test-validity/test-failure STOP bugs.\n\n";
if have_ids {
    p += "Target these bug IDs only:\n" + ids_text + "\n";
    p += "For each, git bug bug show <id>. Parse stop-cause: plan=<planLabel> phase=<phaseId> class=completeness.\n";
    p += "Omit any bug whose body lacks that line.\n";
} else {
    p += "Enumerate: /opt/homebrew/bin/bash \"$(git rev-parse --show-toplevel)/.claude/scripts/plan-bug-enumerate.sh\" --kind bug\n";
    p += "Keep rows whose title contains both STOP and (completeness).\n";
    p += "For each match, git bug bug show <id> and parse stop-cause: plan=<planLabel> phase=<phaseId> class=completeness.\n";
}
p += "If none remain, return status=COMPLETE, swept=0, closed=0, labelled=0, errors=0.\n\n";
p += "For each remaining bug run:\n";
p += "  /opt/homebrew/bin/bash \"$(git rev-parse --show-toplevel)/.claude/scripts/phase-commit-gate.sh\" '<planLabel>' '<phaseId>'\n";
p += "passed=true iff exit 0. Capture COMMIT=<sha> when present.\n\n";
p += "Then, sourcing lib/gitbug-store-lock.sh:\n";
p += "- If passed: with_store_lock comment 'false-positive confirmed; commit at <sha> — phase-commit-gate.sh exits 0'\n";
p += "  then with_store_lock git bug bug status close <id>. Count closed.\n";
p += "- If failed: with_store_lock label needs-review and comment that COMMIT=MISSING.\n";
p += "  Count labelled. Do not close FAIL bugs.\n";
p += "Count errors on agent/command failure.\n";
p += "Return status=COMPLETE, swept, closed, labelled, errors, and a short report string.";

let r = agent(p, #{
    label: "sweep",
    capability_mode: "execute",
    output_schema: sweep_schema,
});

if r == () || !r.success || r.output == () {
    complete(#{ status: "COMPLETE", swept: 0, closed: 0, labelled: 0, errors: 1, results: [] });
}

complete(#{
    status: "COMPLETE",
    swept: r.output.swept,
    closed: r.output.closed,
    labelled: r.output.labelled,
    errors: r.output.errors,
    results: [],
    report: r.output.report,
});
