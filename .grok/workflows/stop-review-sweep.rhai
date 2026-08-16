// GENERATED FROM stop-review-sweep.workflow.yaml — DO NOT EDIT
// emitter: grok.sh 0.3.0   pack: meta   spec sha: 3196508
// degraded: pipeline → sequential (Rhai has no pipeline primitive)
// degraded: pipeline → sequential (Rhai has no pipeline primitive)
let meta = #{
    name: "stop-review-sweep",
    description: "Enumerate false-positive STOP bugs (completeness class), run phase-commit-gate.sh against each, close confirmed false-positives, and label ambiguous cases needs-review. When NOT to use: for non-completeness STOP bugs (scope, test-validity, test-failure) — those require manual review and this workflow will not close them.",
    whenToUse: "When open kind:bug entries whose titles contain \"STOP\" and \"(completeness)\" have accumulated and need triage. Pass args.bugIds (a space-separated id list) to target specific bugs, or omit to sweep all matching open bugs.",
    phases: [
        #{ title: "Enumerate", detail: "resolve the target bug set and read each one's stop-cause plan label and phase id" },
        #{ title: "Gate", detail: "run phase-commit-gate.sh per bug" },
        #{ title: "Close", detail: "close PASS bugs with the confirming SHA; label FAIL bugs needs-review" },
    ],
};

let bugIds = if args == () || args.bugIds == () { "" } else { args.bugIds };

let enumerate_schema = #{
    "properties": #{
        "bugCount": #{ "type": "integer" },
        "bugs": #{
            "items": #{
                "properties": #{
                    "id": #{ "type": "string" },
                    "phaseId": #{ "type": "string" },
                    "planLabel": #{ "type": "string" },
                    "title": #{ "type": "string" },
                },
                "required": ["id", "title", "planLabel", "phaseId"],
                "type": "object",
            },
            "type": "array",
        },
        "skipped": #{ "items": #{ "type": "string" }, "type": "array" },
    },
    "required": ["bugs", "bugCount", "skipped"],
    "type": "object",
};

let gate_bug_schema = #{
    "properties": #{
        "bugId": #{ "type": "string" },
        "commit": #{ "type": "string" },
        "output": #{ "type": "string" },
        "passed": #{ "type": "boolean" },
    },
    "required": ["bugId", "passed", "commit", "output"],
    "type": "object",
};

phase("Enumerate");

let enumerate = agent("Run exactly this command:\n\n/opt/homebrew/bin/bash -c 'harness exec stop-review-enumerate.sh " + bugIds + "'\n\nIt prints one JSON object on stdout. Return that object unchanged. Do not decide anything yourself, do not re-read any source, and do not repair or reinterpret any field.", #{
    label: "enumerate",
    phase: "Enumerate",
    capability_mode: "read",
    output_schema: enumerate_schema,
});
if enumerate == () || !enumerate.success || enumerate.output == () {
    complete(#{ status: "ENUMERATE_ERROR", swept: "0" });
}
if enumerate.output.bugCount == 0 {
    complete(#{ skipped: enumerate.output.skipped, status: "COMPLETE", swept: "0" });
}

log("Enumerate: " + enumerate.output.bugCount + " completeness STOP bug(s) to gate; " + enumerate.output.skipped + " skipped for want of a stop-cause line.");

phase("Gate");

let gate_results = [];
for bug in enumerate.output.bugs {
    let gate_bug = agent("Run exactly this command:\n\n/opt/homebrew/bin/bash -c 'harness exec stop-review-gate.sh --bug \"" + bug.id + "\" --plan \"" + bug.planLabel + "\" --phase \"" + bug.phaseId + "\"'\n\nIt prints one JSON object on stdout. Return that object unchanged. Do not decide anything yourself, do not re-read any source, and do not repair or reinterpret any field.", #{
        label: "gate:" + bug.id,
        phase: "Gate",
        capability_mode: "read",
        output_schema: gate_bug_schema,
    });
    if !(gate_bug == () || !gate_bug.success || gate_bug.output == ()) {
        gate_results.push(gate_bug.output);
    }
}
let gate = #{ results: gate_results, count: gate_results.len() };
if gate.count == 0 {
    complete(#{ status: "GATE_ERROR", swept: enumerate.output.bugCount });
}

phase("Close");

let record_results = [];
for verdict in gate.results {
    let record_bug = agent("Run exactly this command:\n\n/opt/homebrew/bin/bash -c 'harness exec stop-review-record.sh --bug \"" + verdict.bugId + "\" --passed " + verdict.passed + " --commit \"" + verdict.commit + "\"'\n\nIt prints one JSON object on stdout. Return that object unchanged. Do not decide anything yourself, do not re-read any source, and do not repair or reinterpret any field.", #{
        label: "record:" + verdict.bugId,
        phase: "Close",
        capability_mode: "write",
    });
    if !(record_bug == () || !record_bug.success || record_bug.output == ()) {
        record_results.push(record_bug.output);
    }
}
let record = #{ results: record_results, count: record_results.len() };

complete(#{
    recorded: record.count,
    results: record.results,
    skipped: enumerate.output.skipped,
    status: "COMPLETE",
    swept: enumerate.output.bugCount,
});
