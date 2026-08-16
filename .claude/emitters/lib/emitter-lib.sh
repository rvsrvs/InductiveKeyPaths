#!/usr/bin/env bash
# when: you are writing or reading .claude/emitters/{claude,grok}.sh — this is the shared body
#   both wrappers source; it locates the WorkflowSpec binary, keeps it fresh, and runs it.
# usage: sourced only — `source "$SCRIPT_DIR/lib/emitter-lib.sh"` then `emitter_main <host> "$@"`.
# portability: any
# approved: yes
#
# Not executable on its own: it has no bash-5 guard because the sourcing wrapper has already
# re-exec'd under bash 5 before this file is read.

# Resolve the package, schema and binary relative to the *wrapper*, not the caller's cwd, so the
# same two files work in the working tree and inside an installed pack (Rec J).
emitter_paths() {
    EMITTER_PKG_DIR="$SCRIPT_DIR/../WorkflowSpec"
    EMITTER_SCHEMA="$SCRIPT_DIR/../schemas/workflow.json"
    EMITTER_BIN="$EMITTER_PKG_DIR/.build/release/workflow-emit"
}

# True when the release binary is missing or older than any manifest or source file. Rec J asks
# for "build it if absent"; staleness is the other half — a printer change that did not reach the
# binary would make a golden diff pass against yesterday's output.
emitter_binary_is_stale() {
    [[ -x "$EMITTER_BIN" ]] || return 0
    local newer
    newer="$(find "$EMITTER_PKG_DIR/Sources" "$EMITTER_PKG_DIR/Package.swift" \
        -type f -newer "$EMITTER_BIN" -print -quit 2>/dev/null || true)"
    [[ -n "$newer" ]]
}

# The command that runs the printer. A fresh release binary is used directly; otherwise the
# package is driven with `swift run -c release`, which builds it on demand. That is deliberately
# not the raw build command: this project routes `swift build` and `swift test` through the Xcode
# MCP tools (CLAUDE.md -> Tools), and `swift run` is the permitted form with the same effect.
emitter_command() {
    if emitter_binary_is_stale; then
        if ! command -v swift >/dev/null 2>&1; then
            echo "Error: swift not found — required to build the workflow emitter" >&2
            return 1
        fi
        EMITTER_CMD=(swift run --quiet -c release --package-path "$EMITTER_PKG_DIR" workflow-emit)
    else
        EMITTER_CMD=("$EMITTER_BIN")
    fi
}

emitter_usage() {
    cat >&2 <<USAGE
usage: ${EMITTER_WRAPPER:-emitter} <spec.workflow.yaml>

Prints the $1 dialect of one workflow spec on stdout. The generated file is a build output:
write it with a redirect, never by hand.
USAGE
}

emitter_main() {
    local host="$1"
    shift
    EMITTER_WRAPPER="$(basename "${BASH_SOURCE[1]:-emitter}")"
    local spec=""
    while [[ $# -gt 0 ]]; do
        case "$1" in
            -h | --help)
                emitter_usage "$host"
                return 0
                ;;
            -*)
                echo "Error: unknown option '$1'" >&2
                emitter_usage "$host"
                return 2
                ;;
            *)
                if [[ -n "$spec" ]]; then
                    echo "Error: only one spec at a time" >&2
                    return 2
                fi
                spec="$1"
                ;;
        esac
        shift
    done

    if [[ -z "$spec" ]]; then
        emitter_usage "$host"
        return 2
    fi

    emitter_paths
    if [[ ! -f "$spec" ]]; then
        echo "Error: spec not found: $spec" >&2
        return 2
    fi
    if [[ ! -f "$EMITTER_SCHEMA" ]]; then
        echo "Error: schema not found at $EMITTER_SCHEMA" >&2
        return 1
    fi
    emitter_command || return 1
    "${EMITTER_CMD[@]}" --host "$host" "$spec" --schema "$EMITTER_SCHEMA"
}
