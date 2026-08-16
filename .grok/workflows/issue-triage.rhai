// GENERATED FROM issue-triage.workflow.yaml — DO NOT EDIT
// emitter: grok.sh 0.3.0   pack: plan-lifecycle   spec sha: da9703c
// degraded: parallel → sequential (Rhai has no parallel primitive)
let meta = #{
    name: "issue-triage",
    description: "Two-mode bug triage workflow. Mode 1 (default): classify untagged bugs (args.all=true re-evaluates all open bugs), write priority labels, synthesize a report. Compliance sweep is handled separately by the issue-triage skill after this workflow completes. Mode 2 (args.bugIds): targeted re-triage — filter to requested IDs, classify, overwrite labels, return old→new report.",
    whenToUse: "Mode 1: classify and label open kind:bug entries — e.g. before a bug-fix sweep, after a plan lands, or when the user asks what bugs are open. Pre-labeled bugs are skipped by default (near-instant second runs); pass args.all=true to re-evaluate all open bugs. Mode 2: pass args.bugIds (string[]) to re-triage specific bugs. Example: { bugIds: [\"abc1234\", \"def5678\"] }.",
    phases: [
        #{ title: "Enumerate", detail: "read the open kind:bug set, join it to the triage cache, and select what needs classifying" },
        #{ title: "Classify", detail: "group by component, then one classifying agent per group" },
        #{ title: "Write Labels", detail: "write each classified bug's priority label and cache entry" },
        #{ title: "Report", detail: "assemble the Markdown report and the totals" },
    ],
};

let bugIds = if args == () || args.bugIds == () { [] } else { args.bugIds };

let all = if args == () || args.all == () { false } else { args.all };

let date = if args == () || args.date == () { "" } else { args.date };

let enumerate_schema = #{
    "properties": #{
        "alreadyLabeled": #{ "type": "integer" },
        "bugs": #{
            "items": #{
                "properties": #{
                    "id": #{ "type": "string" },
                    "labels": #{ "type": "string" },
                    "priority": #{ "type": "string" },
                    "shortId": #{ "type": "string" },
                    "status": #{ "type": "string" },
                    "title": #{ "type": "string" },
                },
                "required": ["id", "shortId", "labels", "priority", "title"],
                "type": "object",
            },
            "type": "array",
        },
        "mode": #{ "type": "integer" },
        "notFound": #{ "items": #{ "type": "string" }, "type": "array" },
        "notFoundCount": #{ "type": "integer" },
        "selectedCount": #{ "type": "integer" },
        "totalCount": #{ "type": "integer" },
    },
    "required": ["mode", "bugs", "totalCount", "selectedCount", "alreadyLabeled", "notFound", "notFoundCount"],
    "type": "object",
};

let grouper_schema = #{
    "properties": #{
        "groups": #{
            "items": #{
                "properties": #{
                    "bugIds": #{ "items": #{ "type": "string" }, "type": "array" },
                    "component": #{ "type": "string" },
                },
                "required": ["component", "bugIds"],
                "type": "object",
            },
            "type": "array",
        },
    },
    "required": ["groups"],
    "type": "object",
};

let classify_group_schema = #{
    "properties": #{
        "classified": #{
            "items": #{
                "properties": #{
                    "id": #{ "type": "string" },
                    "notes": #{ "type": "string" },
                    "priority": #{ "enum": ["P0", "P1", "P2", "P3"], "type": "string" },
                    "title": #{ "type": "string" },
                },
                "required": ["id", "title", "priority", "notes"],
                "type": "object",
            },
            "type": "array",
        },
        "component": #{ "type": "string" },
    },
    "required": ["component", "classified"],
    "type": "object",
};

let write_schema = #{
    "properties": #{
        "errors": #{ "items": #{ "type": "object" }, "type": "array" },
        "writeCount": #{ "type": "integer" },
        "writeErrors": #{ "type": "integer" },
    },
    "required": ["writeCount", "writeErrors", "errors"],
    "type": "object",
};

let report_schema = #{
    "properties": #{
        "P0": #{ "type": "integer" },
        "P1": #{ "type": "integer" },
        "P2": #{ "type": "integer" },
        "P3": #{ "type": "integer" },
        "classifiedCount": #{ "type": "integer" },
        "report": #{ "type": "string" },
    },
    "required": ["report", "P0", "P1", "P2", "P3", "classifiedCount"],
    "type": "object",
};

phase("Enumerate");

let select_1 = if all { "--all" } else { "" };
let enumerate = agent("Run exactly this command, feeding it the here-document that follows on standard input:\n\n/opt/homebrew/bin/bash -c 'harness exec issue-triage-enumerate.sh " + select_1 + " --ids-stdin' <<'HARNESS_STDIN'\n" + json_encode(bugIds) + "\nHARNESS_STDIN\n\nIt prints one JSON object on stdout. Return that object unchanged. Do not decide anything yourself, do not re-read any source, and do not repair or reinterpret any field.", #{
    label: "enumerate",
    phase: "Enumerate",
    capability_mode: "read",
    output_schema: enumerate_schema,
});
if enumerate == () || !enumerate.success || enumerate.output == () {
    complete(#{ report: "## Bug Triage\n\nThe bug store could not be read.", totalCount: 0 });
}
if enumerate.output.totalCount == 0 {
    complete(#{ report: "## Bug Triage\n\nNo open `kind:bug` entries found.", totalCount: 0 });
}
if enumerate.output.selectedCount == 0 {
    complete(#{
        newlyLabeled: 0,
        report: "## Bug Triage\n\nAll " + enumerate.output.totalCount + " open bug(s) already carry a priority label. Nothing to classify — no model was called.",
        totalCount: enumerate.output.totalCount,
    });
}

log(enumerate.output.notFoundCount + " requested id(s) were not found in the open bug store: " + to_debug(enumerate.output.notFound));

log("Mode " + enumerate.output.mode + ": " + enumerate.output.selectedCount + " bug(s) to classify of " + enumerate.output.totalCount + " open (" + enumerate.output.alreadyLabeled + " already labeled).");

phase("Classify");

let grouper = agent("Group these " + enumerate.output.selectedCount + " bugs by component into AT MOST 10 groups. Use label\nprefixes and title keywords as heuristics. Assign each bug to exactly one group. Merge\nsmall or closely related components so the total does not exceed 10. Use \"Uncategorized\" as\nthe catch-all for anything that does not fit elsewhere.\n\nBugs (JSON):\n" + to_debug(enumerate.output.bugs) + "\n\nReturn groups with a \"component\" name and a \"bugIds\" array (ids only, exactly as given).\nTotal groups must be at most 10.", #{
    label: "group",
    phase: "Classify",
    capability_mode: "read",
    output_schema: grouper_schema,
});
if grouper == () || !grouper.success || grouper.output == () {
    complete(#{
        report: "## Bug Triage\n\nGrouping failed — the grouping agent returned nothing; no bug was classified or labeled.",
        totalCount: enumerate.output.totalCount,
    });
}

let classify_results = [];
for group in grouper.output.groups {
    let classify_group = agent("Classify these bugs for component \"" + group.component + "\" using P0–P3 severity.\n\nP0-P3 Severity:\n- P0: Blocking with no workaround; data-loss risk; CI/land path broken\n- P1: Performance regression with measured numbers; hard workflow stall\n- P2: Design-question bug; deferred with known resolution path; soft workflow degradation\n- P3: Out-of-scope; accepted residual; cosmetic or doc-only\n\nThe bugs in your group, by id:\n" + to_debug(group.bugIds) + "\n\nThe full record of every selected bug (JSON — use the entries whose id is in your\ngroup, and ignore the rest):\n" + to_debug(enumerate.output.bugs) + "\n\nReturn the component name and each bug with id (exactly as given), title, priority\n(P0/P1/P2/P3), and a brief one-line notes field.", #{
        label: "classify:" + group.component,
        phase: "Classify",
        capability_mode: "read",
        output_schema: classify_group_schema,
    });
    if !(classify_group == () || !classify_group.success || classify_group.output == ()) {
        classify_results.push(classify_group.output);
    }
}
let classify = #{ results: classify_results, count: classify_results.len() };
if classify.count == 0 {
    complete(#{
        report: "## Bug Triage\n\nClassification returned nothing for all " + to_debug(grouper.output.groups) + " group(s); no bug was labeled.",
        totalCount: enumerate.output.totalCount,
    });
}

phase("Write Labels");

let write = agent("Run exactly this command, feeding it the here-document that follows on standard input:\n\n/opt/homebrew/bin/bash -c 'harness exec issue-triage-write.sh' <<'HARNESS_STDIN'\n" + json_encode(classify.results) + "\nHARNESS_STDIN\n\nIt prints one JSON object on stdout. Return that object unchanged. Do not decide anything yourself, do not re-read any source, and do not repair or reinterpret any field.", #{
    label: "write",
    phase: "Write Labels",
    capability_mode: "write",
    output_schema: write_schema,
});
if write == () || !write.success || write.output == () {
    complete(#{
        newlyLabeled: 0,
        report: "## Bug Triage\n\nEvery bug was classified, but the label writer produced no result — no priority label was written. Re-run to write them.",
        totalCount: enumerate.output.totalCount,
    });
}

log("Write Labels: " + write.output.writeCount + " label(s) written, " + write.output.writeErrors + " error(s) skipped.");

phase("Report");

let select_2 = if date != "" { "--date " + date } else { "" };
let report = agent("Run exactly this command, feeding it the here-document that follows on standard input:\n\n/opt/homebrew/bin/bash -c 'harness exec issue-triage-report.sh --mode " + enumerate.output.mode + " --total " + enumerate.output.totalCount + " --newly " + enumerate.output.selectedCount + " --write-count " + write.output.writeCount + " --write-errors " + write.output.writeErrors + " " + select_2 + "' <<'HARNESS_STDIN'\n{ \"classified\": " + json_encode(classify.results) + ", \"bugs\": " + json_encode(enumerate.output.bugs) + ", \"notFound\": " + json_encode(enumerate.output.notFound) + " }\nHARNESS_STDIN\n\nIt prints one JSON object on stdout. Return that object unchanged. Do not decide anything yourself, do not re-read any source, and do not repair or reinterpret any field.", #{
    label: "report",
    phase: "Report",
    capability_mode: "read",
    output_schema: report_schema,
});
if report == () || !report.success || report.output == () {
    complete(#{
        newlyLabeled: write.output.writeCount,
        report: "## Bug Triage\n\nThe report could not be assembled, but " + write.output.writeCount + " label(s) were written.",
        totalCount: enumerate.output.totalCount,
    });
}

complete(#{
    P0: report.output.P0,
    P1: report.output.P1,
    P2: report.output.P2,
    P3: report.output.P3,
    mode: enumerate.output.mode,
    newlyLabeled: write.output.writeCount,
    notFound: enumerate.output.notFound,
    report: report.output.report,
    totalCount: enumerate.output.totalCount,
    writeErrors: write.output.writeErrors,
});
