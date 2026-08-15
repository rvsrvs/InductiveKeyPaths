#!/opt/homebrew/bin/bash
# when: creating a new project-local skill directory from /skill-creator
# usage: scaffold-skill.sh <name> [--root DIR] [--with-scripts]
# approved: no
set -euo pipefail
# Top-level: mkdir the skill tree; optionally write a fail-closed bats scaffold.

usage() {
    cat <<'EOF'
Usage: scaffold-skill.sh <name> [--root DIR] [--with-scripts]

Create .claude/skills/<name>/{references,scripts,assets,tests/lib} and SKILL.md
under --root (default: current working directory). --with-scripts writes
tests/run-tests.sh and tests/<name>.bats (false stub) when those files are absent.
EOF
}

NAME=""
ROOT=""
WITH_SCRIPTS=0

while [[ $# -gt 0 ]]; do
    case "$1" in
        --help | -h)
            usage
            exit 0
            ;;
        --root)
            ROOT="${2:?ERROR: --root requires a directory}"
            shift 2
            ;;
        --with-scripts)
            WITH_SCRIPTS=1
            shift
            ;;
        --*)
            echo "ERROR: unknown option $1" >&2
            usage >&2
            exit 2
            ;;
        *)
            if [[ -n "$NAME" ]]; then
                echo "ERROR: unexpected argument $1" >&2
                usage >&2
                exit 2
            fi
            NAME="$1"
            shift
            ;;
    esac
done

if [[ -z "$NAME" ]]; then
    echo "ERROR: skill name required" >&2
    usage >&2
    exit 2
fi

if [[ ! "$NAME" =~ ^[a-z0-9]+(-[a-z0-9]+)*$ ]]; then
    echo "ERROR: name must be lowercase-kebab (got '$NAME')" >&2
    exit 2
fi

if [[ -z "$ROOT" ]]; then
    ROOT="$PWD"
fi

SKILL_DIR="${ROOT}/.claude/skills/${NAME}"
mkdir -p "${SKILL_DIR}/"{references,scripts,assets,tests/lib}

if [[ ! -f "${SKILL_DIR}/SKILL.md" ]]; then
    : >"${SKILL_DIR}/SKILL.md"
fi

if [[ "$WITH_SCRIPTS" -eq 1 ]]; then
    RUNNER="${SKILL_DIR}/tests/run-tests.sh"
    BATS="${SKILL_DIR}/tests/${NAME}.bats"
    if [[ ! -f "$RUNNER" ]]; then
        cat >"$RUNNER" <<'EOF'
#!/opt/homebrew/bin/bash
set -euo pipefail
TESTS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
if ! command -v bats >/dev/null 2>&1; then
    echo "ERROR: bats not found. Install with: brew install bats-core" >&2
    exit 1
fi
exec bats "$@" "$TESTS_DIR"/*.bats
EOF
        chmod +x "$RUNNER"
    fi
    if [[ ! -f "$BATS" ]]; then
        cat >"$BATS" <<EOF
#!/usr/bin/env bats

@test "smoke: ${NAME} exits cleanly" {
    SCRIPT="\$(cd "\${BATS_TEST_DIRNAME}/.." && pwd)/scripts/${NAME}.sh"
    run /opt/homebrew/bin/bash "\$SCRIPT"
    [ "\$status" -eq 0 ]
}

@test "behavior: ${NAME} — replace stub before merge" {
    false
}
EOF
    fi
fi

echo "SKILL_DIR=${SKILL_DIR}"
