#!/opt/homebrew/bin/bash
# when: a skill-review-sweep turn needs the remaining first-party skill list
# usage: enumerate-skills.sh [--all] [--dir DIR] [--done FILE] [--changed] [--portable] [--skip NAME] [name ...]
# approved: no
set -euo pipefail
# Top-level: print TOTAL then name<TAB>path for first-party skills (--all XOR names).

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DEFAULT_DIR="$(cd "${SCRIPT_DIR}/../.." && pwd)"

usage() {
    cat <<'EOF'
Usage: enumerate-skills.sh [--all] [--dir DIR] [--done FILE] [--changed]
                           [--portable] [--skip NAME] [name ...]

Print a machine-readable first-party skill list for skill-review-sweep:

  TOTAL<TAB><n>
  <name><TAB><path>

Selection is XOR: pass --all, or one or more names, not both and not neither.
--changed, --portable, and --skip apply only with --all.
--all omits pfw-*, tests/fixtures paths, and skill-review-sweep itself.
Named pfw-*, fixtures, or missing skills fail closed.
EOF
}

die() {
    echo "ERROR: $*" >&2
    exit 1
}

die_usage() {
    echo "ERROR: $*" >&2
    usage >&2
    exit 2
}

ALL=0
DIR=""
DONE_FILE=""
CHANGED=0
PORTABLE=0
declare -a SKIP_NAMES=()
declare -a REQ_NAMES=()

while [[ $# -gt 0 ]]; do
    case "$1" in
        --help | -h)
            usage
            exit 0
            ;;
        --all)
            ALL=1
            shift
            ;;
        --dir)
            DIR="${2:?ERROR: --dir requires a path}"
            shift 2
            ;;
        --done)
            DONE_FILE="${2:?ERROR: --done requires a file}"
            shift 2
            ;;
        --changed)
            CHANGED=1
            shift
            ;;
        --portable)
            PORTABLE=1
            shift
            ;;
        --skip)
            SKIP_NAMES+=("${2:?ERROR: --skip requires a name}")
            shift 2
            ;;
        --*)
            die_usage "unknown option $1"
            ;;
        *)
            REQ_NAMES+=("$1")
            shift
            ;;
    esac
done

if [[ -z "$DIR" ]]; then
    DIR="$DEFAULT_DIR"
fi
if [[ ! -d "$DIR" ]]; then
    die "directory not found: $DIR"
fi
DIR="$(cd "$DIR" && pwd)"

if [[ "$ALL" -eq 1 && ${#REQ_NAMES[@]} -gt 0 ]]; then
    die_usage "XOR: pass --all or names, not both"
fi
if [[ "$ALL" -eq 0 && ${#REQ_NAMES[@]} -eq 0 ]]; then
    die_usage "XOR: pass --all or one or more names"
fi
if [[ "$ALL" -eq 0 && ("$CHANGED" -eq 1 || "$PORTABLE" -eq 1 || ${#SKIP_NAMES[@]} -gt 0) ]]; then
    die_usage "--changed / --portable / --skip apply only with --all"
fi

declare -A DONE_NAMES=()
declare -A SKIP_SET=()
declare -a OUT_NAMES=()
declare -A OUT_PATHS=()

load_done_names() {
    local file="$1" line name
    [[ -f "$file" ]] || return 0
    while IFS= read -r line || [[ -n "$line" ]]; do
        [[ -z "${line//[[:space:]]/}" ]] && continue
        [[ "$line" == \#* ]] && continue
        read -r name _ <<<"$line"
        [[ -n "${name:-}" ]] && DONE_NAMES["$name"]=1
    done <"$file"
}

is_fixture_path() {
    local path="$1"
    [[ "$path" == */tests/fixtures/* ]]
}

is_vendor_name() {
    local name="$1"
    [[ "$name" == pfw-* ]]
}

is_self_name() {
    local name="$1"
    [[ "$name" == skill-review-sweep ]]
}

is_portable_skill() {
    local skill_md="$1" line in_fm=0
    while IFS= read -r line || [[ -n "$line" ]]; do
        if [[ "$line" == "---" ]]; then
            if [[ "$in_fm" -eq 0 ]]; then
                in_fm=1
                continue
            fi
            return 1
        fi
        if [[ "$in_fm" -eq 1 && "$line" =~ ^portable:[[:space:]]*true[[:space:]]*$ ]]; then
            return 0
        fi
    done <"$skill_md"
    return 1
}

skill_is_changed() {
    local skill_path="$1" repo rel
    repo="$(git -C "$DIR" rev-parse --show-toplevel 2>/dev/null)" ||
        die "--changed requires a git repository"
    rel="${skill_path#"$repo"/}"
    [[ -n "$(git -C "$repo" status --porcelain -- "$rel")" ]]
}

should_keep() {
    local name="$1"
    [[ -z "${DONE_NAMES[$name]+x}" ]] || return 1
    [[ -z "${SKIP_SET[$name]+x}" ]] || return 1
    if [[ "$PORTABLE" -eq 1 ]]; then
        is_portable_skill "${OUT_PATHS[$name]}/SKILL.md" || return 1
    fi
    if [[ "$CHANGED" -eq 1 ]]; then
        skill_is_changed "${OUT_PATHS[$name]}" || return 1
    fi
    return 0
}

collect_all() {
    local skill_md name path
    for skill_md in "$DIR"/*/SKILL.md; do
        [[ -f "$skill_md" ]] || continue
        path="$(cd "$(dirname "$skill_md")" && pwd)"
        name="$(basename "$path")"
        is_vendor_name "$name" && continue
        is_self_name "$name" && continue
        is_fixture_path "$path" && continue
        OUT_NAMES+=("$name")
        OUT_PATHS["$name"]="$path"
    done
}

resolve_named() {
    local name path
    for name in "${REQ_NAMES[@]}"; do
        is_vendor_name "$name" && die "named skill is pfw-* vendor: $name"
        is_self_name "$name" && die "named skill is skill-review-sweep itself: $name"
        path="${DIR}/${name}"
        [[ -f "${path}/SKILL.md" ]] || die "skill not found: $name"
        path="$(cd "$path" && pwd)"
        is_fixture_path "$path" && die "named skill is a fixture: $name"
        OUT_NAMES+=("$name")
        OUT_PATHS["$name"]="$path"
    done
}

emit_rows() {
    local name
    local -a kept=()
    for name in "${OUT_NAMES[@]}"; do
        should_keep "$name" && kept+=("$name")
    done
    local -a sorted=()
    if [[ ${#kept[@]} -gt 0 ]]; then
        mapfile -t sorted < <(printf '%s\n' "${kept[@]}" | LC_ALL=C sort)
    fi
    printf 'TOTAL\t%d\n' "${#sorted[@]}"
    for name in "${sorted[@]+"${sorted[@]}"}"; do
        printf '%s\t%s\n' "$name" "${OUT_PATHS[$name]}"
    done
}

if [[ -n "$DONE_FILE" ]]; then
    load_done_names "$DONE_FILE"
fi
for name in "${SKIP_NAMES[@]+"${SKIP_NAMES[@]}"}"; do
    SKIP_SET["$name"]=1
done

if [[ "$ALL" -eq 1 ]]; then
    collect_all
else
    resolve_named
fi
emit_rows
