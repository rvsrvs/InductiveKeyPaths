// GENERATED FROM issue-fix-sweep.workflow.yaml — DO NOT EDIT
// emitter: grok.sh 0.3.0   pack: plan-lifecycle   spec sha: 2607785
let meta = #{
    name: "issue-fix-sweep",
    description: "Enumerate open kind:bug entries, sort P0→P3, apply an optional priority filter, and return the sorted list. The calling skill drives the per-bug loop — posting a text message before and after each issue-fix Workflow call — so results are visible in the conversation window.",
    whenToUse: "When the issue-fix-sweep skill needs a priority-sorted bug list to iterate over. Returns { bugs: [{id, priority}], totalCount, untaggedCount }. The skill then loops, calling Workflow({ name: \"issue-fix\", args: { bugId } }) one at a time and posting each result as a text message.",
    phases: [
        #{ title: "Enumerate", detail: "read the open kind:bug set, keep the priority-tagged ones, sort P0→P3, and hand the list to the calling skill" },
    ],
};

let priority = if args == () || args.priority == () { "" } else { args.priority };

let enumerate_schema = #{
    "properties": #{
        "bugCount": #{ "type": "integer" },
        "bugs": #{
            "items": #{
                "properties": #{
                    "id": #{ "type": "string" },
                    "priority": #{ "enum": ["P0", "P1", "P2", "P3"], "type": "string" },
                },
                "required": ["id", "priority"],
                "type": "object",
            },
            "type": "array",
        },
        "totalOpen": #{ "type": "integer" },
        "untaggedCount": #{ "type": "integer" },
    },
    "required": ["bugs", "bugCount", "totalOpen", "untaggedCount"],
    "type": "object",
};

phase("Enumerate");

let select_1 = if priority != "" { "--priority " + priority } else { "" };
let enumerate = agent("Run exactly this command:\n\n/opt/homebrew/bin/bash -c 'harness exec issue-sweep-enumerate.sh " + select_1 + "'\n\nIt prints one JSON object on stdout. Return that object unchanged. Do not decide anything yourself, do not re-read any source, and do not repair or reinterpret any field.", #{
    label: "enumerate",
    phase: "Enumerate",
    capability_mode: "read",
    output_schema: enumerate_schema,
});
if enumerate == () || !enumerate.success || enumerate.output == () {
    complete(#{ bugs: "[]", status: "ENUMERATE_ERROR", totalCount: "0", untaggedCount: "0" });
}
if enumerate.output.bugCount == 0 {
    complete(#{
        bugs: enumerate.output.bugs,
        status: "COMPLETE",
        totalCount: enumerate.output.totalOpen,
        untaggedCount: enumerate.output.untaggedCount,
    });
}

log(enumerate.output.untaggedCount + " bug(s) carry no priority:P* label and were skipped. Run /plan-lifecycle:issue-triage.");

log("Enumerate complete: " + enumerate.output.bugCount + " tagged bug(s) sorted P0→P3 (of " + enumerate.output.totalOpen + " total open). Returning the list to the skill.");

complete(#{
    bugs: enumerate.output.bugs,
    status: "COMPLETE",
    totalCount: enumerate.output.totalOpen,
    untaggedCount: enumerate.output.untaggedCount,
});
